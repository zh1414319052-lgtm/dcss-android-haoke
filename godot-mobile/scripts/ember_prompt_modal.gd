extends Control
## Unified mobile touch modal for DCSS keyboard prompts, altar/faded-altar
## prayer choices, yes/no confirmations, literal-word confirmations, and
## native soft-keyboard free-form text input (init_input).
const Art = preload("res://scripts/ember_art.gd")
const Frame = preload("res://scripts/vault_gallery.gd")
const MapKey = preload("res://scripts/atlas_key.gd")

enum Kind { NONE, YESNO, CONFIRM_WORD, ECU_ALTAR, CHOICES, LINE_INPUT, SOFT_KEY }

var game: Node
var _kind: int = Kind.NONE
var _title: String = ""
var _body: String = ""
var _danger: bool = false
var _required_word: String = ""
var _allow_always: bool = false
var _options: Array = [] # Array of {"key": int, "label": String, "icon": String, "primary": bool}
var _line_active: bool = false
var _line_prefill: String = ""
var _line_select: bool = false
var _line_maxlen: int = 80
var _line_numeric: bool = false
var _last_prompt_lines: Array[String] = []
var _ecu_cached_prompt: String = ""
var _ecu_waiting_return: bool = false
var _sent_token: int = -1
var _token: int = 0
var _card_rect: Rect2 = Rect2()

var _shell: PanelContainer
var _vbox: VBoxContainer
var _hdr_lbl: Label
var _body_lbl: Label
var _content_box: VBoxContainer
var _line_edit: LineEdit
var _footer_box: HBoxContainer
var _quick_box: HBoxContainer

var _rx_ecu_god := RegEx.create_from_string("\\(([a-z])\\)\\s*([^,，。\\n]+?)(?=,|，|\\s+or\\s+|\\s+或\\s+|\\s+but\\s+|。|$)")
var _rx_confirm_word := RegEx.create_from_string('(?i)(?:Confirm with|Enter|请输入)\\s*["“]([A-Za-z0-9_-]+)["”]')
var _rx_paren_opt := RegEx.create_from_string("\\(([A-Za-z0-9*?\\-])\\)\\s*([^,，;；\\n/(（]{1,28})")
var _rx_dash_opt := RegEx.create_from_string("(?m)(?:^|[\\s,，;；])([A-Za-z0-9*?\\-])\\s*-\\s*([^,，;；\\n]{1,28})")


func install(host: Node) -> void:
	game = host
	name = "EmberPromptModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()

	_shell = PanelContainer.new()
	_shell.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxEmpty.new()
	style.content_margin_left = 34.0
	style.content_margin_right = 34.0
	style.content_margin_top = 26.0
	style.content_margin_bottom = 26.0
	_shell.add_theme_stylebox_override("panel", style)
	_shell.draw.connect(_draw_shell)
	add_child(_shell)

	_vbox = VBoxContainer.new()
	_vbox.add_theme_constant_override("separation", 14)
	_shell.add_child(_vbox)

	_hdr_lbl = Label.new()
	_hdr_lbl.add_theme_font_override("font", Art.Bold)
	_hdr_lbl.add_theme_font_size_override("font_size", 28)
	_hdr_lbl.add_theme_color_override("font_color", Art.GOLD)
	_hdr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hdr_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vbox.add_child(_hdr_lbl)

	_body_lbl = Label.new()
	_body_lbl.add_theme_font_override("font", Art.Semi)
	_body_lbl.add_theme_font_size_override("font_size", 22)
	_body_lbl.add_theme_color_override("font_color", Art.PALE)
	_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vbox.add_child(_body_lbl)

	_content_box = VBoxContainer.new()
	_content_box.add_theme_constant_override("separation", 10)
	_vbox.add_child(_content_box)

	_quick_box = HBoxContainer.new()
	_quick_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_quick_box.add_theme_constant_override("separation", 10)
	_quick_box.hide()
	_vbox.add_child(_quick_box)

	_footer_box = HBoxContainer.new()
	_footer_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_footer_box.add_theme_constant_override("separation", 18)
	_vbox.add_child(_footer_box)

	resized.connect(_layout)


func is_editing_text() -> bool:
	return visible and is_instance_valid(_line_edit) and _line_edit.visible


func reset() -> void:
	_hide_vk()
	_kind = Kind.NONE
	_line_active = false
	_ecu_cached_prompt = ""
	_ecu_waiting_return = false
	_last_prompt_lines.clear()
	_options.clear()
	_sent_token = -1
	_token += 1
	_clear_dynamic()
	hide()


func _hide_vk() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	if is_instance_valid(_line_edit):
		_line_edit.release_focus()


func _clear_dynamic() -> void:
	_line_edit = null
	for box: Control in [_content_box, _quick_box, _footer_box]:
		if not is_instance_valid(box):
			continue
		for ch in box.get_children():
			ch.hide()
			ch.queue_free()
	if is_instance_valid(_quick_box):
		_quick_box.hide()


func _can_send() -> bool:
	if not visible or _sent_token == _token:
		return false
	if game == null or not game._in_game or game._is_dead or game._returning_to_lobby:
		return false
	return game._client != null and game._client.is_core_connected()


func _lock_send() -> void:
	_sent_token = _token
	for box: Control in [_content_box, _quick_box, _footer_box]:
		for ch in box.get_children():
			if ch is BaseButton:
				ch.disabled = true
			else:
				for sub in ch.find_children("*", "BaseButton", true, false):
					sub.disabled = true


func _send_key_choice(code: int, keep_ecu: bool = false) -> void:
	if not _can_send():
		return
	_lock_send()
	_hide_vk()
	if keep_ecu and _kind == Kind.ECU_ALTAR:
		_ecu_waiting_return = true
	else:
		_ecu_waiting_return = false
		_ecu_cached_prompt = ""
	game._world.play_ui_click()
	hide()
	game._turns.refresh_prompt_visibility()
	game._client.send_key(code)


func _send_line_submit(text: String) -> void:
	if not _can_send():
		return
	_lock_send()
	_hide_vk()
	game._world.play_ui_click()
	if _line_active:
		# Clear any core prefill on both sides of the cursor before inserting text.
		game._client.send_key(21)
		game._client.send_key(11)
		if not text.is_empty():
			game._client.send_text(text)
		game._client.send_key(13)
	else:
		# Fallback single-key/text injection when DCSS is waiting in MOUSE_MODE_PROMPT.
		if text.is_empty():
			game._client.send_key(13)
		elif text.length() == 1:
			game._client.send_key(text.unicode_at(0))
		else:
			game._client.send_text(text)
			game._client.send_key(13)
	hide()
	game._turns.refresh_prompt_visibility()


func cancel() -> void:
	if not visible:
		return
	_ecu_waiting_return = false
	_ecu_cached_prompt = ""
	_hide_vk()
	if _kind == Kind.YESNO:
		_send_key_choice(78) # 'N'
	else:
		_send_key_choice(27) # ESC


func _is_blocked_by_other_modal() -> bool:
	if game == null or not game._in_game or game._is_dead or game._returning_to_lobby:
		return true
	if game._route.active():
		return true
	if is_instance_valid(game._rise) and game._rise.visible:
		return true
	if is_instance_valid(game._turns) and game._turns.orders.visible:
		return true
	if game._training.current():
		return true
	return false


func on_message(body: String, channel: int) -> void:
	if body.is_empty():
		return
	var is_ecu := _is_ecu_prompt(body)
	if channel in [2, 6, 24] or is_ecu or "?" in body or "？" in body or "altar" in body.to_lower() or "祭坛" in body:
		_last_prompt_lines.append(body)
		while _last_prompt_lines.size() > 6:
			_last_prompt_lines.pop_front()
		if is_ecu:
			_ecu_cached_prompt = body
	if _line_active or _is_blocked_by_other_modal():
		return
	if game._menu_overlay.visible:
		return
	var m: int = game._turns.mode
	if is_ecu:
		_show_ecumenical_altar(body)
		return
	if m in [game._turns.YESNO, game._turns.PROMPT] or (m == 0 and channel == 2):
		_evaluate_prompt_state(m)


func on_menu_visibility_changed(menu_vis: bool) -> void:
	if menu_vis:
		if visible and not _line_active:
			_hide_vk()
			hide()
		return
	# When describe-god closes after inspecting a faded-altar candidate, restore the altar modal!
	if _ecu_waiting_return and not _ecu_cached_prompt.is_empty() and game._input_mode in [0, game._turns.PROMPT]:
		_ecu_waiting_return = false
		_show_ecumenical_altar(_ecu_cached_prompt)
		return
	if not _line_active and not _is_blocked_by_other_modal() and game._input_mode in [game._turns.YESNO, game._turns.PROMPT]:
		_evaluate_prompt_state(game._input_mode)


func on_mode_changed(mode: int) -> void:
	if mode == game._turns.COMMAND:
		_ecu_cached_prompt = ""
		_ecu_waiting_return = false
		_last_prompt_lines.clear()
		if visible and not _line_active:
			_hide_vk()
			hide()
		return
	if mode == 0:
		# DCSS getch_ck() loops like _prompt_ecu_worship stay in MOUSE_MODE_NORMAL (0).
		# Keep an active touch prompt modal open until the user acts or COMMAND resumes.
		return
	if mode in [2, 3, 4, 5]:
		if visible and not _line_active:
			_hide_vk()
			hide()
		return
	if _line_active or _is_blocked_by_other_modal():
		return
	if game._menu_overlay.visible:
		return
	if mode in [game._turns.YESNO, game._turns.PROMPT]:
		_evaluate_prompt_state(mode)


func on_line_input_started(msg: Dictionary) -> void:
	if _is_blocked_by_other_modal():
		return
	_line_active = true
	_line_prefill = str(msg.get("prefill", ""))
	_line_select = bool(msg.get("select_prefill", false))
	_line_maxlen = clampi(int(msg.get("maxlen", 80)), 1, 200)
	var raw_prompt := str(msg.get("prompt", "")).strip_edges()
	var recent := _latest_prompt_text()
	var combined := raw_prompt if not raw_prompt.is_empty() else recent
	var loc_prompt: String = str(game._localize_hero_ids(DcssClient._strip_dcss_tags(combined))).strip_edges()
	var req := _extract_confirm_word(combined)
	if req.is_empty():
		req = _extract_confirm_word(recent)
	if not req.is_empty():
		_show_confirm_word(loc_prompt, req)
		return
	var low := (combined + " " + recent).to_lower()
	_line_numeric = ("how many" in low or "quantity" in low or "数量" in loc_prompt or "多少" in loc_prompt
		or "次数" in loc_prompt or "repeat" in low or "target" in low or "目标" in loc_prompt)
	_show_line_input(loc_prompt, true)


func on_line_input_closed() -> void:
	_line_active = false
	if visible and _kind in [Kind.LINE_INPUT, Kind.CONFIRM_WORD]:
		_hide_vk()
		_kind = Kind.NONE
		hide()
		if is_instance_valid(game._turns):
			game._turns.refresh_prompt_visibility()


func open_soft_keyboard_fallback(prompt_text: String = "") -> void:
	if _is_blocked_by_other_modal():
		return
	var txt := prompt_text.strip_edges()
	if txt.is_empty():
		txt = _latest_prompt_text()
	_line_prefill = ""
	_line_select = false
	_line_maxlen = 64
	_line_numeric = false
	_show_line_input(str(game._localize_hero_ids(txt)), false)


func _latest_prompt_text() -> String:
	for i in range(_last_prompt_lines.size() - 1, -1, -1):
		var s := _last_prompt_lines[i].strip_edges()
		if not s.is_empty():
			return s
	return str(game._turns._prompt_raw).strip_edges() if is_instance_valid(game._turns) else ""


func _is_ecu_prompt(text: String) -> bool:
	var low := text.to_lower()
	if ("this altar belongs to" in low or "这座祭坛属于" in text or "该祭坛属于" in text or "祭坛属于" in text):
		return _rx_ecu_god.search(text) != null
	if ("can't tell which" in low or "无法分辨" in text or "不知是哪一位" in text) and _rx_ecu_god.search(text) != null:
		return true
	return false


func _extract_confirm_word(text: String) -> String:
	var m := _rx_confirm_word.search(text)
	return m.get_string(1) if m != null else ""


func _is_direction_prompt(text: String) -> bool:
	var low := text.to_lower()
	for kw in ["which direction", "in which direction", "open which door", "close which door", "朝哪个方向", "哪个方向", "选择方向", "开哪扇门", "关哪扇门", "打开哪扇门", "关闭哪扇门"]:
		if kw in low or kw in text:
			return true
	return false


func _is_spell_or_item_picker_waiting_menu(text: String) -> bool:
	var low := text.to_lower()
	if is_instance_valid(game._turns) and game._turns.pending_list:
		return true
	return "cast which spell" in low or "要施放哪个法术" in text


func _evaluate_prompt_state(mode: int) -> void:
	if _line_active or game._menu_overlay.visible:
		return
	var joined := "\n".join(_last_prompt_lines)
	var latest := _latest_prompt_text()
	if _is_ecu_prompt(joined) or not _ecu_cached_prompt.is_empty():
		var src := _ecu_cached_prompt if not _ecu_cached_prompt.is_empty() else joined
		_show_ecumenical_altar(src)
		return
	if mode == game._turns.YESNO or _looks_like_yesno(latest):
		var allow_a := "[a]" in latest.to_lower() or "always" in latest.to_lower() or "总是" in latest
		_show_yesno(latest, allow_a)
		return
	if mode in [0, game._turns.PROMPT]:
		if _is_direction_prompt(latest) or _is_spell_or_item_picker_waiting_menu(latest):
			if visible:
				_hide_vk()
				hide()
			return
		var req := _extract_confirm_word(latest)
		if not req.is_empty():
			_show_confirm_word(latest, req)
			return
		var parsed := _parse_inline_choices(joined if _last_prompt_lines.size() <= 3 else latest)
		if parsed.size() >= 2:
			_show_choices(latest, parsed)


func _looks_like_yesno(text: String) -> bool:
	var low := text.to_lower()
	return "(y/n)" in low or "[y/n]" in low or "y or n" in low or "[y]es" in low or "[y]是" in text


func _parse_inline_choices(text: String) -> Array:
	var opts: Array = []
	var seen: Dictionary = {}
	for rx: RegEx in [_rx_paren_opt, _rx_dash_opt]:
		for m: RegExMatch in rx.search_all(text):
			var ch := m.get_string(1)
			var desc := m.get_string(2).strip_edges().trim_suffix(".").trim_suffix("。")
			if ch.length() != 1 or desc.is_empty() or seen.has(ch):
				continue
			if ch.to_lower() in ["y", "n"] and desc.to_lower() in ["es", "o", "是", "否"]:
				continue
			seen[ch] = true
			opts.append({"key": ch.unicode_at(0), "label": "%s · %s" % [ch, str(game._localize_hero_ids(desc))], "icon": "star", "primary": false})
	return opts


func _show_ecumenical_altar(prompt_text: String) -> void:
	_token += 1
	_sent_token = -1
	_kind = Kind.ECU_ALTAR
	_danger = false
	_clear_dynamic()
	_hdr_lbl.text = MapKey.say("褪色祭坛 · 未知神明祈祷", "Faded Altar")
	_hdr_lbl.add_theme_color_override("font_color", Art.GOLD)
	_body_lbl.text = MapKey.say(
		"这座祭坛属于以下神明之一，祈祷后会随机归入其中一位。\n轻点下方神名可先阅读神赐与教义：",
		"This faded altar belongs to one of these gods.\nTap any god below to inspect, or convert now:"
	)
	var gods: Array = []
	var seen: Dictionary = {}
	for m: RegExMatch in _rx_ecu_god.search_all(prompt_text):
		var letter := m.get_string(1)
		var gname: String = str(game._localize_hero_ids(m.get_string(2).strip_edges())).strip_edges()
		if letter.length() == 1 and not gname.is_empty() and not seen.has(letter):
			seen[letter] = true
			gods.append([letter, gname])
	var grid := GridContainer.new()
	grid.columns = mini(3, maxi(1, gods.size()))
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_child(grid)
	for g in gods:
		var code: int = str(g[0]).unicode_at(0)
		var label_txt := MapKey.say("查看 · %s", "Inspect · %s") % str(g[1])
		var b := Art.action(grid, label_txt, _send_key_choice.bind(code, true), "scroll", false, 21, Art.JADE)
		b.custom_minimum_size = Vector2(220.0, 62.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cancel_b := Art.action(_footer_box, MapKey.say("暂不祈祷", "Cancel"), _send_key_choice.bind(27, false), "close", false, 23, Art.MUTE)
	cancel_b.custom_minimum_size = Vector2(220.0, 66.0)
	var join_b := Art.action(_footer_box, MapKey.say("祈祷并皈依", "Pray & Convert"), _send_key_choice.bind(13, false), "crystal", true, 24, Art.GOLD)
	join_b.custom_minimum_size = Vector2(280.0, 66.0)
	_present(false)


func _show_yesno(prompt_text: String, allow_always: bool) -> void:
	_token += 1
	_sent_token = -1
	_kind = Kind.YESNO
	var clean: String = str(game._localize_hero_ids(prompt_text)).strip_edges()
	if clean.is_empty():
		clean = MapKey.say("请确认是否继续执行该操作？", "Confirm this action?")
	var low := clean.to_lower()
	_danger = ("背弃" in clean or "放弃" in clean or "神罚" in clean or "死亡" in clean or "失败" in clean
		or "删除" in clean or "摧毁" in clean or "陷阱" in clean or "伤害" in clean
		or "abandon" in low or "renounce" in low or "penance" in low or "delete" in low or "destroy" in low or "lose the game" in low)
	_clear_dynamic()
	_hdr_lbl.text = MapKey.say("危险确认" if _danger else "确认操作", "Confirm Warning" if _danger else "Confirmation")
	_hdr_lbl.add_theme_color_override("font_color", Art.ROSE if _danger else Art.GOLD)
	_body_lbl.text = clean
	var no_b := Art.action(_footer_box, MapKey.say("取消", "No"), _send_key_choice.bind(78), "close", false, 23, Art.MUTE)
	no_b.custom_minimum_size = Vector2(210.0, 66.0)
	if allow_always:
		var all_b := Art.action(_footer_box, MapKey.say("总是如此", "Always"), _send_key_choice.bind(65), "star", false, 22, Art.GOLD)
		all_b.custom_minimum_size = Vector2(190.0, 66.0)
	var yes_b := Art.action(_footer_box, MapKey.say("确认", "Yes"), _send_key_choice.bind(89), "check", not _danger, 23, Art.ROSE if _danger else Art.GOLD)
	yes_b.custom_minimum_size = Vector2(220.0, 66.0)
	_present(false)


func _show_confirm_word(prompt_text: String, word: String) -> void:
	_token += 1
	_sent_token = -1
	_kind = Kind.CONFIRM_WORD
	_danger = true
	_required_word = word
	_clear_dynamic()
	_hdr_lbl.text = MapKey.say("二次确认", "Confirm Action")
	_hdr_lbl.add_theme_color_override("font_color", Art.ROSE)
	_body_lbl.text = prompt_text if not prompt_text.is_empty() else (MapKey.say("该操作不可撤销，请确认是否继续？", "This action requires confirmation."))
	var no_b := Art.action(_footer_box, MapKey.say("取消", "Cancel"), _send_key_choice.bind(27), "close", false, 23, Art.MUTE)
	no_b.custom_minimum_size = Vector2(220.0, 66.0)
	var low_w := word.to_lower()
	var ok_lbl := MapKey.say("确认放弃", "Confirm Quit") if low_w == "quit" else (MapKey.say("确认执行", "Confirm") if low_w == "yes" else (MapKey.say("确认（%s）", "Confirm (%s)") % word))
	var ok_b := Art.action(_footer_box, ok_lbl, _send_line_submit.bind(word), "check", false, 23, Art.ROSE)
	ok_b.custom_minimum_size = Vector2(290.0, 66.0)
	_present(false)


func _show_choices(prompt_text: String, opts: Array) -> void:
	_token += 1
	_sent_token = -1
	_kind = Kind.CHOICES
	_danger = false
	_options = opts
	_clear_dynamic()
	_hdr_lbl.text = MapKey.say("请选择", "Choose an Option")
	_hdr_lbl.add_theme_color_override("font_color", Art.GOLD)
	_body_lbl.text = str(game._localize_hero_ids(prompt_text)).strip_edges()
	var grid := GridContainer.new()
	grid.columns = 2 if opts.size() <= 6 else 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_child(grid)
	for opt: Dictionary in opts:
		var b := Art.action(grid, str(opt.label), _send_key_choice.bind(int(opt.key)), str(opt.icon), bool(opt.primary), 20, Art.GOLD)
		b.custom_minimum_size = Vector2(220.0, 58.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cancel_b := Art.action(_footer_box, MapKey.say("取消", "Cancel"), _send_key_choice.bind(27), "close", false, 22, Art.MUTE)
	cancel_b.custom_minimum_size = Vector2(180.0, 60.0)
	var kb_b := Art.action(_footer_box, MapKey.say("输入法", "Keyboard"), func(): open_soft_keyboard_fallback(prompt_text), "quill", false, 22, Art.JADE)
	kb_b.custom_minimum_size = Vector2(180.0, 60.0)
	_present(false)


func _show_line_input(prompt_text: String, is_core_line: bool) -> void:
	_token += 1
	_sent_token = -1
	_kind = Kind.LINE_INPUT if is_core_line else Kind.SOFT_KEY
	_danger = false
	_clear_dynamic()
	_hdr_lbl.text = MapKey.say("输入内容" if is_core_line else "系统输入法输入", "Text Input" if is_core_line else "Soft Keyboard Input")
	_hdr_lbl.add_theme_color_override("font_color", Art.GOLD)
	_body_lbl.text = prompt_text if not prompt_text.is_empty() else MapKey.say("请使用手机输入法输入，完成后点确认。", "Enter text using your keyboard, then tap Confirm.")

	var le := LineEdit.new()
	_line_edit = le
	le.text = _line_prefill
	le.max_length = _line_maxlen
	le.placeholder_text = MapKey.say("点此唤起手机输入法…", "Tap to open keyboard…")
	le.custom_minimum_size = Vector2(640.0, 62.0)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.virtual_keyboard_enabled = true
	le.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER if _line_numeric else LineEdit.KEYBOARD_TYPE_DEFAULT
	le.add_theme_font_override("font", Art.Semi)
	le.add_theme_font_size_override("font_size", 25)
	le.add_theme_color_override("font_color", Art.PALE)
	le.add_theme_color_override("font_placeholder_color", Color(Art.MUTE, 0.58))
	le.add_theme_color_override("caret_color", Art.GOLD)
	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color("081322")
	sb_norm.border_color = Color(Art.GOLD, 0.72)
	sb_norm.set_border_width_all(2)
	sb_norm.set_corner_radius_all(10)
	sb_norm.content_margin_left = 16.0
	sb_norm.content_margin_right = 16.0
	var sb_focus := sb_norm.duplicate() as StyleBoxFlat
	sb_focus.border_color = Art.JADE
	le.add_theme_stylebox_override("normal", sb_norm)
	le.add_theme_stylebox_override("focus", sb_focus)
	le.text_submitted.connect(func(submitted: String): _send_line_submit(submitted))
	_content_box.add_child(le)

	if _line_numeric:
		_quick_box.show()
		for pair in [[MapKey.say("全部", "All"), ""], ["1", "1"], ["2", "2"], ["5", "5"], ["10", "10"]]:
			var qb := Art.action(_quick_box, str(pair[0]), _send_line_submit.bind(str(pair[1])), "", false, 20, Art.JADE)
			qb.custom_minimum_size = Vector2(96.0, 48.0)
	elif not is_core_line:
		_quick_box.show()
		for pair in [[MapKey.say("列表 ?", "List ?"), 63], [MapKey.say("空格", "Space"), 32], [MapKey.say("确认 ↵", "Enter"), 13], ["-", 45]]:
			var qb := Art.action(_quick_box, str(pair[0]), _send_key_choice.bind(int(pair[1])), "", false, 20, Art.JADE)
			qb.custom_minimum_size = Vector2(124.0, 48.0)

	var cancel_b := Art.action(_footer_box, MapKey.say("取消", "Cancel"), _send_key_choice.bind(27), "close", false, 23, Art.MUTE)
	cancel_b.custom_minimum_size = Vector2(200.0, 62.0)
	var ok_b := Art.action(_footer_box, MapKey.say("确认", "Confirm"), func(): _send_line_submit(le.text if is_instance_valid(le) else ""), "check", true, 24, Art.GOLD)
	ok_b.custom_minimum_size = Vector2(240.0, 62.0)

	_present(true)
	call_deferred("_focus_line_edit", _token)


func _focus_line_edit(tok: int) -> void:
	if tok != _token or not visible or not is_instance_valid(_line_edit):
		return
	_line_edit.grab_focus()
	if _line_select and not _line_edit.text.is_empty():
		_line_edit.select_all()
	else:
		_line_edit.caret_column = _line_edit.text.length()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var vk_type := DisplayServer.KEYBOARD_TYPE_NUMBER if _line_numeric else DisplayServer.KEYBOARD_TYPE_DEFAULT
		DisplayServer.virtual_keyboard_show(_line_edit.text, _line_edit.get_global_rect(), vk_type, _line_maxlen)


func _present(upper_band: bool) -> void:
	if is_instance_valid(game._turns):
		game._turns.pad.cancel()
		game._turns._clear_camera()
		game._turns.close_aux()
	show()
	move_to_front()
	if is_instance_valid(game._turns):
		game._turns.refresh_prompt_visibility()
	_layout(upper_band)
	call_deferred("_layout", upper_band)


func _layout(upper_band: bool = false) -> void:
	if not is_instance_valid(_shell) or size.x < 100.0 or size.y < 100.0:
		return
	var use_upper := upper_band or _kind in [Kind.LINE_INPUT, Kind.SOFT_KEY]
	var target_w := clampf(size.x * 0.58, 720.0, 960.0)
	_shell.custom_minimum_size = Vector2(target_w, 0.0)
	_shell.reset_size()
	var min_sz := _shell.get_combined_minimum_size()
	var w := maxf(target_w, min_sz.x)
	var h := clampf(min_sz.y, 240.0, size.y * (0.48 if use_upper else 0.78))
	var x := roundf((size.x - w) * 0.5)
	var y := roundf(clampf(size.y * 0.075, 32.0, 92.0)) if use_upper else roundf((size.y - h) * 0.5)
	_shell.position = Vector2(x, y)
	_shell.size = Vector2(w, h)
	_card_rect = Rect2(_shell.position, _shell.size)
	_shell.queue_redraw()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(Art.INK, 0.72))


func _draw_shell() -> void:
	var r := Rect2(Vector2.ZERO, _shell.size)
	if r.size.x < 40.0 or r.size.y < 40.0:
		return
	Art.panel(_shell, r, Art.ROSE if _danger else Art.GOLD)
