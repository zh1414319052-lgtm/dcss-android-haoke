extends Node
class_name DcssClient

## 浩科《地牢爬行石汤 0.34.1》跨平台无头核心 TCP NDJSON 客户端
## - 安卓端自动通过 GDExtension (HaokeDcssServer) 在后台线程启动 libdcss_core.so
## - 电脑端自动寻找 res://bin/dcss_core.exe 启动独立进程，使用完全一致的 127.0.0.1 协议

signal core_ready(port: int)
signal unpack_progress(done: int, total: int)
signal connected_to_core()
signal core_disconnected()
signal exit_reason_received(reason: String, message: String)
signal checkpoint_committed(id: String, turn: int)
signal map_updated(msg: Dictionary)
signal player_updated(msg: Dictionary)
signal messages_received(lines: Array)
signal vfx_event(fx: Dictionary)
signal ui_pushed(msg: Dictionary)
signal ui_state_changed(msg: Dictionary)
signal ui_popped()
signal menu_opened(msg: Dictionary)
signal menu_updated(msg: Dictionary)
signal menu_closed()
signal input_mode_changed(mode: int)
signal target_cursor_changed(grid: Vector2i)
signal prompt_text_received(text: String)
signal line_input_started(msg: Dictionary)
signal line_input_closed()
signal text_cursor_changed(enabled: bool)
signal crt_lines_updated(lines: PackedStringArray)
signal core_error(reason: String)

var _peer: StreamPeerTCP = null
var _connected := false
var _connecting := false
var _port := 0
var _retry_timer := 0.0
var _connect_elapsed := 0.0
var _recv_buf := PackedByteArray()

var _desktop_pid := -1
var _android_server: Node = null
const Payload := preload("res://scripts/dcss_payload.gd")
var _unpack_thread: Thread = null
var _launch_id := 0
var _crt_lines: PackedStringArray = PackedStringArray()
# Retain the parallel style tags for the currently highlighted skill toggles
# and the active native number field. Do not interpret markup as UI code.
var _crt_markup:=PackedStringArray()

var data_dir := ""
var save_dir := ""
var last_map_origin := Vector2i.ZERO

# WebTiles sends scalar deltas against its most recent player, even when
# that player is the empty lobby. Only carry native values through an
# explicit blank-name boundary. No equipment, statuses or positions.
const IDENTITY_KEYS:=["name","species","haoke_species_en","title","place","depth","branch_code","str","int","dex","xl","progress","gold","mp","mp_max","ev","ac","sh","turn"]
var _wire:Dictionary={}


func _ready() -> void:
	# 优先于 Dungeon3DWorld._process 消费本地 TCP 地牢消息，确保 0 帧延迟实时加载
	process_priority = -10


func _exit_tree() -> void:
	stop_core()


func start_core() -> void:
	if _unpack_thread or _connecting or _connected:
		return
	_launch_id += 1
	var base_user := ProjectSettings.globalize_path("user://dcss_runtime")
	if Payload.ready_at(base_user):
		_finish_start_core(_ensure_dcss_data_dir(_launch_id))
		return
	_unpack_thread = Thread.new()
	if _unpack_thread.start(_thread_unpack_runtime.bind(_launch_id)) != OK:
		_unpack_thread = null
		core_error.emit("无法开始准备地牢，请重新启动。")


func _thread_unpack_runtime(id: int) -> void:
	var dirs := _ensure_dcss_data_dir(id)
	call_deferred("_on_unpack_thread_done", dirs, id)


func _on_unpack_thread_done(dirs: Dictionary, id: int) -> void:
	if id != _launch_id:
		return
	if _unpack_thread and _unpack_thread.is_started():
		_unpack_thread.wait_to_finish()
	_unpack_thread = null
	_finish_start_core(dirs)


func _finish_start_core(dirs: Dictionary) -> void:
	data_dir = dirs.get("data_dir", "")
	save_dir = dirs.get("save_dir", "")
	if data_dir.is_empty():
		core_error.emit(dirs.get("error", Payload.BAD_SOURCE))
		return

	# 1. Android / GDExtension 路径：零子进程 SELinux 风险
	if ClassDB.class_exists("HaokeDcssServer"):
		_android_server = ClassDB.instantiate("HaokeDcssServer") as Node
		add_child(_android_server)
		_port = int(_android_server.call("start_server", data_dir, save_dir))
		if _port <= 0:
			core_error.emit("安卓石汤核心线程启动失败（端口为 0）")
			return
		core_ready.emit(_port)
		_begin_connect()
		return

	# 2. Windows 桌面联调路径：挑选空闲端口并启动 dcss_core.exe
	var exe_path := ProjectSettings.globalize_path("res://bin/dcss_core.exe")
	if not FileAccess.file_exists(exe_path):
		core_error.emit("未找到桌面石汤核心：" + exe_path)
		return

	_port = _pick_free_local_port()
	if _port <= 0:
		core_error.emit("无法分配本地监听端口")
		return

	var init_path := data_dir.path_join("init.txt")
	var args := PackedStringArray([
		"-dir", data_dir,
		"-morgue", save_dir,
		"-rc", init_path,
		"-webtiles-socket", "tcp:127.0.0.1:%d" % _port,
		"-await-connection",
		"-extra-opt-last", "language=zh",
	])
	_desktop_pid = OS.create_process(exe_path, args, false)
	if _desktop_pid <= 0:
		core_error.emit("启动 dcss_core.exe 失败")
		return
	core_ready.emit(_port)
	_begin_connect()


func stop_core() -> void:
	# Deferred progress and worker results from a stopped run are stale.
	_launch_id += 1
	_wire.clear()
	_recv_buf.clear()
	if _unpack_thread and _unpack_thread.is_started():
		_unpack_thread.wait_to_finish()
		_unpack_thread = null
	if _peer:
		_peer.disconnect_from_host()
		_peer = null
	_connected = false
	_connecting = false
	if _android_server and is_instance_valid(_android_server):
		_android_server.call("stop_server")
		_android_server.queue_free()
		_android_server = null
	if _desktop_pid > 0:
		OS.kill(_desktop_pid)
		_desktop_pid = -1


func _pick_free_local_port() -> int:
	var srv := TCPServer.new()
	if srv.listen(0, "127.0.0.1") != OK:
		return 19840
	var p := srv.get_local_port()
	srv.stop()
	return p


func _ensure_dcss_data_dir(id: int) -> Dictionary:
	var base_user := ProjectSettings.globalize_path("user://dcss_runtime")
	var saves := base_user.path_join("saves")
	if DirAccess.make_dir_recursive_absolute(saves) != OK:
		return {"error": Payload.WRITE_ERROR}
	var failure := Payload.prepare(base_user, func(done: int, total: int):
		call_deferred("_emit_unpack_progress", done, total, id))
	if not failure.is_empty():
		return {"error": failure}

	# 每次启动确保 init.txt 包含简体中文 + 手机端流畅探索配置
	var init_path := base_user.path_join("init.txt")
	var cfg := ""
	cfg += "language = zh\n"
	cfg += "show_more = false\n"
	# libhaoke.cc caps all visible native delays at 120 ms.
	cfg += "travel_delay = 120\n"
	cfg += "explore_delay = 120\n"
	cfg += "rest_delay = -1\n"
	# Use the engine's own autofight_stop, including the normal low-HP cutoff.
	cfg += "default_manual_training = false\n"
	var inf := FileAccess.open(init_path, FileAccess.WRITE)
	if inf == null:
		return {"error": Payload.WRITE_ERROR}
	inf.store_string(cfg)
	inf.flush()
	var configured := inf.get_error() == OK and inf.get_length() == cfg.to_utf8_buffer().size()
	inf.close()
	if not configured:
		return {"error": Payload.WRITE_ERROR}

	return {"data_dir": base_user, "save_dir": saves}


func _emit_unpack_progress(done: int, total: int, id: int) -> void:
	if id == _launch_id:
		unpack_progress.emit(done, total)


func _begin_connect() -> void:
	_peer = StreamPeerTCP.new()
	_peer.connect_to_host("127.0.0.1", _port)
	_recv_buf.clear()
	_connecting = true
	_connected = false
	_connect_elapsed = 0.0
	_retry_timer = 0.0


func _process(delta: float) -> void:
	if _peer == null:
		return

	_peer.poll()
	var st := _peer.get_status()

	if _connecting:
		_connect_elapsed += delta
		if st == StreamPeerTCP.STATUS_CONNECTED:
			_connecting = false
			_connected = true
			_peer.set_no_delay(true)
			send_raw({"msg": "attach", "primary": true})
			connected_to_core.emit()
		elif st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			_retry_timer += delta
			if _retry_timer >= 0.12:
				_retry_timer = 0.0
				if _connect_elapsed > 10.0:
					_connecting = false
					core_error.emit("连接本地石汤核心超时（端口 %d）" % _port)
				else:
					_peer = StreamPeerTCP.new()
					_peer.connect_to_host("127.0.0.1", _port)
		return

	if not _connected:
		return

	if st != StreamPeerTCP.STATUS_CONNECTED:
		_connected = false
		_recv_buf.clear()
		core_disconnected.emit()
		return

	var avail := _peer.get_available_bytes()
	if avail > 0:
		var res := _peer.get_data(avail)
		if res[0] == OK:
			var bytes: PackedByteArray = res[1]
			_recv_buf.append_array(bytes)
			_drain_lines()


func _drain_lines() -> void:
	# A single map packet often ends in the middle of a multibyte name.
	# Decode whole newline-delimited records, and retain only the unfinished one.
	var batch:=_recv_buf
	var start:=0
	var cut:=batch.find(10,start)
	if cut==-1:return
	_recv_buf=batch.slice(batch.rfind(10)+1)
	while cut>=0:
		if cut>start:
			var line:=batch.slice(start,cut).get_string_from_utf8().strip_edges()
			if not line.is_empty():
				var parsed=JSON.parse_string(line)
				if parsed is Dictionary:_dispatch_msg(parsed)
		start=cut+1
		cut=batch.find(10,start)


func _with_identity(m:Dictionary)->Dictionary:
	# A cold connection with no initial player has no trustworthy baseline.
	var handoff:bool=m.has("name") and m.name!="" and _wire.get("name",null)==""
	for k in IDENTITY_KEYS:
		if m.has(k):_wire[k]=m[k]
	if not handoff:return m
	var entry:=m.duplicate()
	entry.merge(_wire,false)
	return entry


func _dispatch_msg(m: Dictionary) -> void:
	var mt := str(m.get("msg", ""))
	match mt:
		"map":
			var ho = m.get("haoke_origin", null)
			if typeof(ho) == TYPE_ARRAY and ho.size() >= 2:
				last_map_origin = Vector2i(int(ho[0]), int(ho[1]))
			map_updated.emit(m)
		"player":
			player_updated.emit(_with_identity(m))
		"msgs":
			var arr: Array = m.get("messages", [])
			if not arr.is_empty():
				messages_received.emit(arr)
			if m.get("more", false):
				prompt_text_received.emit("-- 点击屏幕继续 --")
		"haoke_checkpoint":
			checkpoint_committed.emit(str(m.get("name", "")), int(m.get("turn", -1)))
		"haoke_fx":
			vfx_event.emit(m)
		"ui-push":
			ui_pushed.emit(m)
		"ui-state", "ui-state-sync":
			ui_state_changed.emit(m)
		"ui-pop":
			ui_popped.emit()
		"menu":
			menu_opened.emit(m)
		"update_menu", "update_menu_items":
			menu_updated.emit(m)
		"close_menu", "close_all_menus":
			menu_closed.emit()
		"cursor":
			if int(m.get("id", -1)) == 0:
				var loc = m.get("loc")
				if loc is Dictionary:
					target_cursor_changed.emit(last_map_origin + Vector2i(int(loc["x"]), int(loc["y"])))
				else:
					target_cursor_changed.emit(Vector2i(-9999, -9999))
		"input_mode":
			input_mode_changed.emit(int(m.get("mode", 0)))
		"init_input":
			line_input_started.emit(m)
		"close_input":
			line_input_closed.emit()
		"text_cursor":
			text_cursor_changed.emit(bool(m.get("enabled", false)))
		"txt":
			_handle_txt_screen(m)
		"exit_reason":
			exit_reason_received.emit(str(m.get("type", "")), str(m.get("message", "")))
		_:
			pass


func _handle_txt_screen(m: Dictionary) -> void:
	if _crt_markup.size()<34:_crt_markup.resize(34)
	if _crt_lines.size() < 34:
		_crt_lines.resize(34)
	if bool(m.get("clear", false)):
		for i in range(_crt_lines.size()):
			_crt_lines[i] = ""
			_crt_markup[i]=""
	var lines_dict = m.get("lines", {})
	if typeof(lines_dict) == TYPE_DICTIONARY:
		for k in lines_dict.keys():
			var idx := int(k)
			if idx >= 0 and idx < _crt_lines.size():
				_crt_markup[idx]=str(lines_dict[k])
				var s := _strip_dcss_tags(_crt_markup[idx])
				s = s.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&amp;", "&")
				_crt_lines[idx] = s
		crt_lines_updated.emit(_crt_lines)


static func _strip_dcss_tags(s: String) -> String:
	var out := ""
	var in_tag := false
	for i in range(s.length()):
		var ch := s.substr(i, 1)
		if ch == "<":
			in_tag = true
		elif ch == ">":
			in_tag = false
		elif not in_tag:
			out += ch
	return out


func is_core_connected() -> bool:
	return _connected


func send_raw(obj: Dictionary) -> void:
	if not _connected or _peer == null:
		return
	var payload := (JSON.stringify(obj) + "\n").to_utf8_buffer()
	_peer.put_data(payload)


func send_key(keycode: int) -> void:
	send_raw({"msg": "key", "keycode": keycode})


func send_char(ch: String) -> void:
	if ch.length() > 0:
		send_key(ch.unicode_at(0))


func send_text(text: String) -> void:
	send_raw({"msg": "text_input", "text": text})


func send_click_abs(gx: int, gy: int, button: int = 1) -> void:
	send_raw({"msg": "haoke_click_abs", "x": gx, "y": gy, "button": button})


func send_target_cursor_abs(gx: int, gy: int) -> void:
	send_raw({"msg": "target_cursor", "x": gx - last_map_origin.x, "y": gy - last_map_origin.y})


func send_inv_action(slot: int) -> void:
	send_raw({"msg": "inv_item_action", "slot": slot})


func send_inv_describe(slot: int) -> void:
	send_raw({"msg": "inv_item_describe", "slot": slot})


func send_sync() -> void:
	send_raw({"msg": "haoke_sync"})
