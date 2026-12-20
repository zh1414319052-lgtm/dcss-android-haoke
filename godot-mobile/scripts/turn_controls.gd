extends Node
## Touch adapter for the same input modes and commands as the terminal client.
## It never derives a default weapon, spell, hit, path or result from animation.
const Sigils=preload("res://scripts/ember_sigils.gd")
const Wands=preload("res://scripts/ember_wands.gd")
const Sight=preload("res://scripts/ember_reticle.gd")
const Risk=preload("res://scripts/ember_risk.gd")
const Pad := preload("res://scripts/turn_compass.gd")
const Menus := preload("res://scripts/vault_menus.gd")
const Art := preload("res://scripts/vault_gallery.gd")
const Options := preload("res://scripts/expedition_settings.gd")
const Plate := preload("res://scripts/realm_plate.gd")
const SLOTS := [Vector2(272,242),Vector2(301,106),Vector2(202,103),Vector2(129,159),Vector2(107,248),Vector2(164,327),Vector2(65,328),Vector2(85,64)]
const EMPTY := Vector2i(-9999,-9999)
const COMMAND := 1
const TARGET := [2,3,4]
const MORE := 5
const PROMPT := 7
const YESNO := 8
# The bridge leaves the interrupt key queued for command input. Ctrl-R is
# DCSS redraw (no turn), so interrupting a walk cannot spend an extra turn.
const STOP_KEY := 18
const MapKey=preload("res://scripts/atlas_key.gd")
const ESC := 27
const ENTER := 13
const TAB := 9
const TRAY := [
	["喝药","q","vial"],["读卷轴","r","scroll"],["使用能力","a","star"],["激发道具","V","wand"],
	["换武器","'","sword"],["持武器","w","axe"],["投掷物品","F","bow"],["原地攻击","SWING","reticle"],
	["设预备","Q","quill"],["用预备","p","fire"],["记忆法术","M","scroll"],["强制施法","Z","fire"],
	["拾取","g","grab"],["丢弃","d","bag"],["穿戴","e","armor"],["卸下","c","shield"],
	["上楼","<","up"],["下楼",">","down"],["开门","O","unlock"],["关门","C","locked"],
	["察看","x","reticle"],["查看脚下",";","compass"],["训练","m","sword"],["按键说明","GUIDE","scroll"]
]
var settings:Options
var plate:Plate
var nearby:=false
var _compact:=true
var game: Node
var pad: Pad
var right: Control
var left: HBoxContainer
var actions: Array[Button] = []
var strip: Label
var question: Label
var cursor := EMPTY
var preview := EMPTY
var forced := false
var issued := false
var busy_since := 0
var pending_list := false
var _spell_request:=false
var epoch := 0
var mode := 0
var root_key := 0
var mask := 0
var supplement: PanelContainer
var guide: PanelContainer
var round_label: Label
var _answer_mode := false
var _list_hint := false
var _want_cursor := EMPTY
var _aim_since := 0
var _skip_ack := false
var _walk_from:=EMPTY
var _walk_issued_at:=-1
var _walk_kind:=""
var _travelling := false:
	set(value):
		_travelling=value
		if not value:_walk_issued_at=-1
		if game and game._world:game._world.travel_active=value
var _stopping := false
var _trip_elapsed := .0
var _last_note := ""
var wand_hint:=""
# A unique live name in a native Aim message can help frame the camera.
# Never use it to send a key, draw the cursor, or alter target cycling.
var _sight_hint:=EMPTY
var _sight_id:=0
var _sight_name:=""
var _sight_turn:=-1
var _sight_at:=EMPTY
var _sight_floor:=""
var _blocked_on:=-1
var _blocked_actor:=0
var _blocked_grid:=EMPTY
var _blocked_from:=EMPTY
var _blocked_floor:=""
var _prompt_raw := ""
var _keyboard: PanelContainer
var orders:=preload("res://scripts/ember_orders.gd").new()
var _shift := false

func attach(g: Node) -> void:
	game = g
	_build_header()
	_build_pad()
	_build_arc()
	_build_tray()
	_build_guide()
	game._play_hud.add_child(orders)
	orders.install(game)

func _build_header() -> void:
	game._target_bar = PanelContainer.new()
	game._prompt_bar = PanelContainer.new()
	for panel: PanelContainer in [game._target_bar, game._prompt_bar]:
		panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
		panel.offset_left=572.
		panel.offset_right=-292.
		panel.offset_top=16.
		panel.offset_bottom=78.
		Menus.trim(panel,15.,10.)
		panel.visible=false
		game._play_hud.add_child(panel)
		var box:=HBoxContainer.new()
		box.alignment=BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation",12)
		panel.add_child(box)
		box.add_child(Menus.badge("reticle" if panel==game._target_bar else "scroll",38.,Color("77e8e7") if panel==game._target_bar else Menus.Dawn))
		var lbl:=Art.tag("",20,Color("feebc5"),true)
		lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		lbl.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		lbl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(lbl)
		if panel==game._target_bar:
			strip=lbl
			var cancel:=Button.new()
			cancel.text="取消"
			cancel.custom_minimum_size=Vector2(94,45)
			Art.keyface(cancel,Color("efb071"))
			cancel.pressed.connect(back_out)
			box.add_child(cancel)
		else:
			question=lbl
			game._prompt_lbl=lbl
	for panel: PanelContainer in [game._target_info_panel,game._target_bar,game._prompt_bar,game._danger_banner]:
		panel.visibility_changed.connect(game._position_alerts,CONNECT_DEFERRED)
		panel.minimum_size_changed.connect(game._position_alerts,CONNECT_DEFERRED)

func _build_pad() -> void:
	pad=Pad.new()
	pad.name="TurnCompass"
	pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	pad.offset_left=19.
	pad.offset_top=-255.
	pad.offset_bottom=-21.
	pad.offset_right=253.
	pad.pointed.connect(_peek)
	pad.cancelled.connect(_end_peek)
	pad.chosen.connect(_step)
	game._play_hud.add_child(pad)
	left=HBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left.offset_left=20.
	left.offset_right=252.
	left.offset_top=-315.
	left.offset_bottom=-264.
	left.alignment=BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation",11)
	game._play_hud.add_child(left)
	for row in [["探索","compass","o"],["休息","rest","5"]]:
		var pill:=Button.new()
		pill.text=row[0]
		pill.custom_minimum_size=Vector2(108,51)
		game._dress(pill,row[1])
		_bind(pill,row[2])
		left.add_child(pill)
	round_label=Art.tag("",17,Color("eec88e"),true)
	round_label.add_theme_color_override("font_outline_color",Color("040a16"))
	round_label.add_theme_constant_override("outline_size",5)
	round_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	round_label.offset_left=24.
	round_label.offset_right=246.
	round_label.offset_top=-352.
	round_label.offset_bottom=-320.
	round_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	game._play_hud.add_child(round_label)

func _bind(b: Button, cmd: String) -> void:
	b.focus_mode=Control.FOCUS_NONE
	b.button_down.connect(func():
		if cmd=="ARC":b.set_meta("held_cmd",b.get_meta("command",""))
		b.set_meta("armed_at",epoch if open() and pad.finger==Pad.NONE and game._cam_touches.is_empty() else -1))
	b.pressed.connect(func():
		if int(b.get_meta("armed_at",epoch))!=epoch: return
		if cmd=="ARC":
			if b.get_meta("command","")==b.get_meta("held_cmd",""):_act(int(b.get_meta("pos")))
		else: command(cmd))

func _build_arc() -> void:
	right=Control.new()
	right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right.offset_left=-384.
	right.offset_right=-12.
	right.offset_top=-386.
	right.offset_bottom=-12.
	right.mouse_filter=Control.MOUSE_FILTER_IGNORE
	game._play_hud.add_child(right)
	for i in SLOTS.size():
		var button:=Button.new()
		button.set_meta("pos",i)
		game._action_crest(button,"strike" if i==0 else "bag",SLOTS[i],136 if i==0 else (78 if i==6 else (91 if i==7 else 84)))
		right.add_child(button)
		_bind(button,"ARC")
		actions.append(button)
	game._btn_fight=actions[0]
	game._btn_context=actions[1]
	game._btn_more=actions[6]
	_show_normal()

func _build_tray() -> void:
	supplement=PanelContainer.new()
	supplement.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	supplement.offset_left=-1024.
	supplement.offset_right=-391.
	supplement.offset_top=-591.
	supplement.offset_bottom=-131.
	Menus.trim(supplement)
	supplement.hide()
	game._play_hud.add_child(supplement)
	game._more_bar=supplement
	supplement.visibility_changed.connect(context)
	var groups:=VBoxContainer.new()
	groups.add_theme_constant_override("separation",8)
	supplement.add_child(groups)
	orders.tray=orders.Art.blank(groups,"呼喊与号令",Callable())
	orders.tray.custom_minimum_size=Vector2(0.,60.)
	orders.tray.draw.connect(orders.paint_tab)
	_bind(orders.tray,"t")
	var grid:=GridContainer.new()
	grid.columns=4
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	groups.add_child(grid)
	for item in TRAY:
		var b:=Button.new()
		b.custom_minimum_size=Vector2(145,54)
		b.text=item[0]
		var tint:=Color("f5ca82")
		if item[1] in ["a","M","Z","p","Q","V"]:tint=Color("8be1e9")
		if item[1] in ["SWING","F","'","w"]:tint=Color("ffa483")
		Menus.decorate_row(b,item[2],tint)
		_bind(b,item[1])
		grid.add_child(b)

func _build_guide() -> void:
	guide=PanelContainer.new()
	guide.set_anchors_preset(Control.PRESET_CENTER)
	guide.offset_left=-407.
	guide.offset_right=407.
	guide.offset_top=-301.
	guide.offset_bottom=301.
	Menus.trim(guide,32.,26.,true)
	guide.hide()
	game._play_hud.add_child(guide)
	var vb:=VBoxContainer.new()
	vb.add_theme_constant_override("separation",12)
	guide.add_child(vb)
	vb.add_child(Art.tag("回合与战斗",29,Menus.Dawn,true))
	for r in [
		["compass","移动","松开方向走一格，撞上敌人就攻击。中心等一回合。"],
		["sword","迎战","自动攻击或靠近一步。半血及以下改为「应对」。"],
		["reticle","主手","用当前武器瞄准。点场景选格，确认后才出手。"],
		["fire","施法","固定常用法术，遇敌点按。没有法术时可换成随身物品。"],
		["bow","预备","在「更多」设预备。投网等弹药会显示在瞄准键上。"],
		["hour","探索","休息与探索会经过多回合。长按场景可查看详情。"],
		["down",MapKey.say("地图","Map"),MapKey.say("点小地图定位楼梯。前往会消耗回合，到达后自行换层。","Tap the minimap. Travel takes turns. Use stairs on arrival.")],
		["more","更多","探索时点开可展开战斗键。在「画面·声音·操作」中可设为常显。"]]:
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",18)
		vb.add_child(row)
		row.add_child(Menus.badge(r[0],39.,Menus.Dawn))
		row.add_child(Art.tag(r[1],21,Menus.Dawn,true))
		row.add_child(Art.tag(r[2],20,Color("f6f0df")))
	var close:=Button.new()
	close.text="返回地牢"
	close.custom_minimum_size=Vector2(175,52)
	close.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	Art.keyface(close,Menus.Dawn,true)
	close.pressed.connect(guide.hide)
	vb.add_child(close)

func _arc(i: int, title: String, glyph: String, command_id: String, lit:=false,display:=true) -> void:
	var b:=actions[i]
	b.visible=display and not title.is_empty()
	if b.get_meta("command","")!=command_id:b.set_meta("command",command_id)
	if b.text!=title: b.text=title
	var art: Control=b.get_meta("ornament")
	if art.kind!=glyph:
		art.kind=glyph
		art.primary=glyph=="strike"
		art.queue_redraw()
	art.set_lit(lit)

# The same physical slots keep their original aiming / menu behaviour.
# Never substitute an item letter for a command, or drink on a combat tap.
static func supply(inv:Dictionary)->Array:
	var potion:=false
	var scroll:=false
	for item:Dictionary in inv.values():
		if int(item.get("quantity",0))<=0 or str(item.get("name",""))=="":continue
		match int(item.get("base_type",-1)):
			1:return ["投掷","quill","F"]
			7:potion=true
			5:scroll=true
	if potion:return ["药水","vial","POCKET_Q"]
	if scroll:return ["卷轴","scroll","POCKET_R"]
	return ["施法","fire","z"]

static func prepared(p:Dictionary)->String:
	var index:=int(p.get("quiver_item",-1))
	if index<0 or int(p.get("quiver_available",0))<=0:return "预备"
	var item:Dictionary=p.get("inv",{}).get(str(index),{})
	if int(item.get("base_type",-1))==1 and int(item.get("quantity",0))>0:
		var label:=str(item.get("name",""))
		for s in ["投网","标枪","回旋镖","飞镖","石子","大石块"]:
			if s in label:return s
	return "预备"

func _show_normal(full:=true,pair:Array=["拾取","grab","g"]) -> void:
	var ranged:=int(game._p_state.get("haoke_weapon_ranged",0))!=0
	if Risk.low(game._p_state):_arc(0,"应对","strike","TACTICS",true)
	else:_arc(0,"射击" if ranged else "迎战","strike","TAB")
	var sp:=Sigils.chosen(game._p_state,game._journal.run) if nearby and pair[2]=="a" and game._journal.active() else {}
	if sp.is_empty():
		_arc(1,pair[0],pair[1],pair[2],pair[2]!="a",full or pair[2]!="a")
	else:
		var n:=Sigils.EN.find(str(sp.en))
		var affordable:=int(game._p_state.mp)>=int(sp.mp)
		var short:String=Sigils.SHORT[n] if n>=0 else str(sp.zh if sp.zh!="" else sp.en).left(3)
		_arc(1,short if affordable else "缺魔","sigil"+str(n),"CAST_"+str(sp.en) if affordable else "z",affordable)
	var state:Dictionary=game._p_state
	if not state.get("haoke_spells",[]).is_empty():
		_arc(2,"施法","fire","z")
	else:
		var pocket:=supply(state.get("inv",{}))
		_arc(2,pocket[0],pocket[1],pocket[2],false,full)
	var readied:=prepared(state)
	_arc(3,readied,"bow","f",false,full or ranged)
	_arc(4,"主手","reticle","v",false,full or ranged or int(game._p_state.get("haoke_weapon_reach",0))>1)
	_arc(5,"背包","bag","i")
	_arc(6,"更多","more","MORE")
	_arc(7,"魔杖","wand","V",true,Wands.held(state))

func install_preferences()->void:
	plate=Plate.new()
	game._play_hud.add_child(plate)
	plate.attach(game)
	settings=Options.new()
	game._play_hud.add_child(settings)
	settings.attach(game)


func adjusting()->bool:
	return is_instance_valid(settings) and settings.visible


func customize(zoom:int,spread:int,compact:bool)->void:
	_compact=compact
	var z:=zoom*.01
	var gap:=spread*.01
	var bottom:=21.
	pad.pivot_offset=Vector2(0.,234.)
	pad.scale=Vector2.ONE*z
	left.pivot_offset=Vector2(0.,51.)
	left.scale=Vector2.ONE*z
	left.add_theme_constant_override("separation",11+spread)
	left.offset_right=252.+spread
	left.offset_bottom=-bottom-(243.+float(spread))*z
	left.offset_top=left.offset_bottom-51.
	round_label.pivot_offset=Vector2(0,32)
	round_label.scale=Vector2.ONE*z
	round_label.offset_bottom=left.offset_bottom-56.*z
	round_label.offset_top=round_label.offset_bottom-32.
	right.pivot_offset=Vector2(372.,374.)
	right.scale=Vector2.ONE*z
	for j in actions.size():
		var point:Vector2=SLOTS[j]
		actions[j].position=point+(point-right.pivot_offset)*gap-actions[j].size*.5
	# Reserve the expanded thumb areas for the tray, text and log hit testing.
	var margin:=13.+(377.+309.*gap)*z
	game._log_panel.offset_left=22.+(252.+spread)*z
	game._log_panel.offset_right=-margin
	supplement.offset_left=-margin-634.
	supplement.offset_right=-margin-1.
	context()


func context() -> void:
	if not game._in_game or actions.is_empty():return
	if mode!=COMMAND or forced:return
	var w:Node=game._world
	var cell:Dictionary=w.cells.get(w._dcss_grid,{})
	var feature:=MapKey.feature(cell)
	var pair:=["能力","star","a"]
	if game._is_pickable_item(cell.get("hi")):
		pair=["拾取","grab","g"]
	else:
		match feature:
			"shop":pair=["商店","grab",">"]
			"temple":pair=["神庙","crystal",">"]
			"altar":pair=["祈祷","crystal",">"]
			"transporter","portal_down":pair=["传送","crystal",">"]
			"abyss":pair=["离渊","up","<"] if w.current_branch=="Abyss" else ["深渊","down",">"]
			"branch_down":pair=["分支","down",">"]
			"stairs_down":pair=["下层","down",">"]
			"hatch_down":pair=["单向下","down",">"]
			"hatch_up":pair=["单向上","up","<"]
			"branch_up":pair=["主线","up","<"]
			"stairs_up":pair=["上层","up","<"]
			"portal_up":pair=["离开","up","<"]
			"escape_up":pair=["逃离","up","<"]
	mask=0
	nearby=false
	for mid in w._monsters:
		var md:Dictionary=w._monsters[mid]
		if not Risk.Index.hostile_in_view(w,mid,md):continue
		var spot:Vector2i=md.grid
		nearby=true
		var slot:=Pad.DIRS.find(spot-Vector2i(w._dcss_grid))
		if slot>=0:mask |= (1<<slot)
	# Compute the final visibility before showing slots. Hidden controls should not
	# receive layout, draw or release events while a turn is being acknowledged.
	_show_normal(not _compact or nearby or supplement.visible or adjusting(),pair)
	_tick_pad()

func _update_ui() -> void:
	if not game._in_game or game._returning_to_lobby or game._is_dead: return
	orders.sync()
	if orders.visible:
		left.hide()
		right.hide()
		pad.hide()
		game._target_bar.hide()
		game._prompt_bar.hide()
		return
	var target:=mode in TARGET
	left.visible=mode==COMMAND and not forced
	pad.visible=(mode==COMMAND or target or (mode==PROMPT and not _answer_mode))
	right.visible=mode>0
	game._target_bar.visible=target or forced
	refresh_prompt_visibility()
	game._btn_sys_menu.disabled=mode!=COMMAND or forced
	if mode==COMMAND and not forced:
		context()
	else:
		for b in actions:b.hide()
		if forced:
			strip.text="原地攻击　·　指定一个方向挥击"
			_arc(0,"取消","reticle","CANCEL")
		elif target:
			var look:=root_key==120
			_arc(0,"前往" if look else "确认","strike","OK")
			_arc(1,"取消","down","CANCEL")
			_arc(2,"下一","reticle","+")
			_arc(3,"上一","reticle","-")
			_arc(4,"详情","scroll","v")
			if not look and mode!=3:
				_arc(5,"终点","reticle",".")
				_arc(6,"备选","bag","Q") if root_key==102 else _arc(6,"帮助","more","?")
			_update_target()
		elif mode==MORE:
			question.text="轻触「继续」阅读后续消息"
			_arc(0,"继续","strike","SPACE")
		elif mode==YESNO or (mode==PROMPT and _answer_mode):
			question.text=_prompt_raw if _prompt_raw!="" else "请阅读消息，决定是否继续。"
			_arc(0,"取消","strike","NO")
			_arc(2,"同意","crystal","YES",true)
		elif mode==PROMPT:
			question.text=_prompt_raw if _prompt_raw!="" else "等待选择　·　按提示选择或取消"
			_arc(0,"确认","strike","OK")
			_arc(1,"取消","down","CANCEL")
			_arc(2,"列表","scroll","?")
			_arc(4,"按键","more","KEYS")
			_arc(5,"空格","hour","SPACE")
		elif mode>0:
			_arc(0,"返回","reticle","CANCEL")
	_tick_pad()
	game._refresh_target_info_bar()

func _tick_pad() -> void:
	var w:Node=game._world
	var yaw:float=w._fp_yaw if w.is_first_person() else deg_to_rad(w._cam_yaw)
	var title:="等待"
	if mode in TARGET:title="自身"
	elif forced or mode==PROMPT:title="取消"
	var bound:bool=mode==COMMAND and not forced and w._grasp.state!=0
	pad.sync(yaw,mode,title,mask,bound)
	var count:=int(game._p_state.get("turn",0))
	var txt:=("探索中" if root_key==111 else "行进中") if _travelling and mode==0 else "第 %d 回合"%count
	if preview!=EMPTY:
		var enemy:int=w.get_live_monster_id_at_grid(preview)
		var v:Vector2i=preview-w._dcss_grid
		if forced:txt="原地挥击" if v!=Vector2i.ZERO else "取消"
		elif mode in TARGET:txt="移动光标" if v!=Vector2i.ZERO else "瞄准自身"
		elif mode==PROMPT:txt="选择方向" if v!=Vector2i.ZERO else "取消"
		elif v==Vector2i.ZERO:txt="等待仍有危险" if bound else "原地等待"
		else:txt=_describe_step(w,enemy)
	elif mode in TARGET: txt="选择目标"
	elif forced:txt="选择方向"
	elif mode==PROMPT:txt="等待输入"
	if round_label.text!=txt:round_label.text=txt

func _describe_step(w:Node,enemy:int)->String:
	var c:Dictionary=w.cells.get(preview,{})
	var feature:=str(c.get("hf","unseen"))
	if enemy!=0 and int(c.get("hv",0))==2:
		var md:Dictionary=w._monsters[enemy]
		var who:=str(md.get("zh","敌人")).left(7)
		return ("攻击　" if int(md.get("att",0))==0 else "移向　")+who
	if feature.begins_with("wall_") or feature in ["tree","sea_edge","lava_edge"]:return "前方有阻挡"
	if feature.begins_with("door_") and feature!="door_open":return "尝试开门"
	if int(c.get("hv",0))==2 and c.get("hm") is Dictionary:
		var m:Dictionary=c.hm
		return "移向　"+str(m.get("zh","生物")).left(7)
	if feature=="unseen":return "探向未知"
	if feature=="water_deep":return "前方是深水"
	if feature=="lava":return "前方是熔岩"
	if w._grasp.state!=0:return "尝试挣脱"
	if feature=="water_shallow":return "踏入浅水"
	return "走一格"

func _process(_dt:float) -> void:
	if game==null or not game._in_game or game._is_dead:return
	if not game._scenic.visible and not game._menu_overlay.visible:
		_tick_pad()
	if _travelling and mode==0 and not game._menu_overlay.visible:
		_trip_elapsed+=_dt
		if _trip_elapsed>.081 and not _stopping and actions[0].text!="停止":
			for b in actions:b.hide()
			left.visible=false
			pad.hide()
			_arc(0,"停止","strike","STOP")
			right.show()
			game._btn_sys_menu.disabled=true
	if _want_cursor!=EMPTY and Time.get_ticks_msec()-_aim_since>360:
		# No echo means the core rejected this cell. Never display a stale
		# crosshair or confirm a previous square after an invalid touch.
		_want_cursor=EMPTY
		_skip_ack=true
		strip.text="该格无法瞄准，请重新选格"
		game._world_overlay.queue_redraw()
	if issued and mode==COMMAND and Time.get_ticks_msec()-busy_since>1500:
		issued=false
		game._append_hud_note("没有收到回合响应，请查看消息。")

func open() -> bool:
	return game._in_game and not game._is_dead and not game._returning_to_lobby and not adjusting() and not game._scenic.visible and not game._menu_overlay.visible and not (is_instance_valid(game._risk) and game._risk.visible) and not (is_instance_valid(game._rise) and game._rise.visible) and not issued and game._client.is_core_connected() and not (is_instance_valid(game._atlas) and game._atlas.visible)

func _peek(d:Vector2i) -> void:
	if not open() or guide.visible or supplement.visible or game._sys_menu_panel.visible or not game._cam_touches.is_empty():
		pad.cancel()
		game._close_hud_popups()
		return
	var at:Vector2i=game._world._dcss_grid
	if mode in TARGET and cursor!=EMPTY and d!=Vector2i.ZERO: at=cursor
	preview=at+d
	game._world.preview_tile=preview
	game._world_overlay.queue_redraw()

func _end_peek() -> void:
	preview=EMPTY
	game._world.preview_tile=EMPTY
	game._world_overlay.queue_redraw()

func _step(d:Vector2i) -> void:
	if not open():return
	var direction:String=game._dir_key_for_delta(d.x,d.y)
	if d==Vector2i.ZERO:
		if forced or mode==PROMPT:back_out()
		elif mode==COMMAND: command(".")
		elif mode in TARGET:_aim(game._world._dcss_grid)
		return
	if direction.is_empty():return
	if forced:
		forced=false
		_update_ui()
		_issue(direction.unicode_at(0)-96,true)
	elif mode==COMMAND:
		var g:Vector2i=game._world._dcss_grid+d
		var mid:int=game._world.get_live_monster_id_at_grid(g)
		if mid!=0:game._world.notify_attack_intent(g,mid)
		command(direction)
	elif mode in [2,4]:
		var orig:Vector2i=game._world._dcss_grid if cursor==EMPTY else cursor
		_aim(orig+d)
	elif mode in [3,PROMPT]:
		answer(direction.unicode_at(0))

func _act(i:int) -> void:
	if not open() or not actions[i].visible or guide.visible:return
	var s:=str(actions[i].get_meta("command"))
	if s=="STOP" and _travelling and not _stopping and mode==0:
		_stopping=true
		game._client.send_key(STOP_KEY)
		_arc(0,"停步","strike","STOP")
	elif s=="CANCEL":
		back_out()
	elif mode==COMMAND:
		command(s)
	else:
		match s:
			"OK":answer(ENTER)
			"NO":answer(110)
			"YES":answer(89)
			"SPACE":answer(32)
			"KEYS":_toggle_keyboard()
			_:answer(s.unicode_at(0))

func command(s:String) -> void:
	if not open() or mode!=COMMAND or forced or s.is_empty() or guide.visible:return
	var tray_was_open:=supplement.visible
	game._close_hud_popups()
	if s.begins_with("CAST_"):
		if not game._grimoire.arm(s):return
		pending_list=true
		_issue(122)
		return
	game._grimoire.cancel()
	match s:
		"MORE":supplement.visible=not tray_was_open
		"GUIDE":guide.show()
		"SWING":
			forced=true
			epoch+=1
			_update_ui()
		"TACTICS":game._risk.open()
		"POCKET_Q","POCKET_R":game._pack.focus_family(1 if s=="POCKET_Q" else 2)
		"TAB":_issue(TAB)
		"CTRL_O":_issue(15)
		"CTRL_S":_issue(19)
		_:
			pending_list=s in ["z","Z"]
			_issue(s.unicode_at(0))

func _issue(k:int,force_attack:=false) -> void:
	if not open() or mode!=COMMAND:return
	issued=true
	busy_since=Time.get_ticks_msec()
	game._world._encounter.release_shot()
	game._grimoire.action_spell=""
	root_key=k
	wand_hint=""
	orders.start(k)
	_travelling=k in [111,71] or (k>=65 and k<=90 and String.chr(k) in "HJKLYUBN")
	_stopping=false
	_trip_elapsed=.0
	_last_note=""
	epoch+=1
	# A stride, swing or shot supplies its own feedback. Avoid playing a
	# second, unrelated UI transient before the moving foot has landed.
	if k>=32 and String.chr(k) not in "hjklyubn":
		game._world.play_ui_click()
	game._journal.note_request(k,int(game._p_state.turn),force_attack,game._world)
	game._lessons.command(k)
	game._client.send_key(k)

func answer(k:int) -> void:
	if not open() or mode==COMMAND or mode==0:return
	game._grimoire.cancel()
	if orders.visible:
		if not orders.accept(k):return
		issued=true
		busy_since=Time.get_ticks_msec()
		epoch+=1
		game._client.send_key(k)
		return
	if mode==YESNO and not k in [89,121,78,110,ESC]:return
	if mode==MORE and not k in [ENTER,32,ESC]:return
	if mode in [2,4]:
		var vi:="lnjbhyku".find(String.chr(k)) if k>=32 else -1
		if vi>=0:
			_step(Pad.DIRS[vi])
			return
		if k in [43,45,61]:
			_cycle(1 if k!=45 else -1)
			return
		if k==114:
			_aim(game._world._dcss_grid)
			return
	if mode in TARGET and k in [ENTER,46,33,64,102]:
		if _skip_ack or _want_cursor!=EMPTY:return
		if cursor!=EMPTY and root_key!=116: game._world.notify_attack_intent(cursor,game._world.get_live_monster_id_at_grid(cursor))
	if _keyboard and k in [ESC,ENTER]:_keyboard.hide()
	epoch+=1
	game._client.send_key(k)

func mode_changed(next:int) -> void:
	epoch+=1
	issued=false
	pad.cancel()
	_clear_camera()
	mode=next
	if mode!=4:game._world._relic.sight("")
	if mode!=PROMPT and orders.visible:
		orders.unarm()
		orders.hide()
	if mode==0:
		game._world.begin_action_frame()
		_prompt_raw=""
		_answer_mode=false
		_list_hint=false
		_spell_request=false
	if mode not in TARGET:
		_sight_hint=EMPTY
		_sight_id=0
		cursor=EMPTY
		_want_cursor=EMPTY
		_skip_ack=false
	if mode==PROMPT and pending_list and _list_hint:
		_open_spell_list()
	forced=false
	if mode!=PROMPT and _keyboard: _keyboard.hide()
	if mode!=0:
		_travelling=false
		_stopping=false
	if mode==COMMAND:
		pending_list=false
		wand_hint=""
		root_key=0
	if not game._in_game or game._is_dead or game._returning_to_lobby:
		game._target_bar.hide()
		game._prompt_bar.hide()
		return
	if mode!=COMMAND:game._close_hud_popups()
	if mode!=0:_update_ui()

func _open_spell_list()->void:
	pending_list=false
	_list_hint=false
	game._grimoire.asked(_spell_request)
	# Listing is informational and sent only on the real spell prompt.
	game._client.send_key(63)

func refresh_prompt_visibility() -> void:
	game._prompt_bar.visible=mode in [PROMPT,MORE,YESNO] and not game._menu_overlay.visible and not orders.visible

func is_spell_list_hint(body:String, channel:int) -> bool:
	if channel!=2 or not "?" in body:return false
	if body=="要施放哪个法术？（按 ? 或 * 列出）" or body=="Cast which spell? (? or * to list)":return true
	return (body.begins_with("按 ") or body.begins_with("Press ") or body.begins_with("Confirm with ")) and ("列出全部法术" in body or "list all spells" in body.to_lower())

func on_text(body:String, channel:int) -> void:
	if body.is_empty():return
	if mode in [0,YESNO,PROMPT] and (channel in [2,6,24] or body.contains("?") or body.contains("？")):
		if "y/n" in body.to_lower() or "是否" in body or "y or n" in body.to_lower():
			_answer_mode=true
		_prompt_raw="选择「列表」查看法术，或确认上一次的选择。" if is_spell_list_hint(body,channel) else body.left(104)
		if mode!=0:_update_ui()
	if pending_list and channel==2 and ("?" in body or "？" in body) and ("法术" in body or "spell" in body.to_lower()):
		_list_hint=true
		_spell_request=is_spell_list_hint(body,channel)
		if mode==PROMPT:_open_spell_list()
	if channel==0 and "挡在你和" in body and body.ends_with("之间。"):
		_blocked_on=int(game._p_state.turn)
		_blocked_from=game._world._dcss_grid
		_blocked_floor=_floor_key()
		_blocked_actor=_visible_enemy(body.get_slice("挡在你和",1).trim_suffix("之间。").strip_edges())
		_blocked_grid=game._world._monsters[_blocked_actor].grid if _blocked_actor>0 else EMPTY
	if mode in TARGET and (body.begins_with("瞄准") or body.begins_with("Aim:")):
		_last_note=body
		_frame_sighting(body)
		_update_target()

func _frame_sighting(body:String)->void:
	_sight_hint=EMPTY
	_sight_id=0
	if mode!=4 or root_key in [116,120] or not body.begins_with("瞄准：") or cursor!=EMPTY or _want_cursor!=EMPTY or _skip_ack:return
	var who:=body.trim_prefix("瞄准：").get_slice("（",0).strip_edges()
	var found:=_visible_enemy(who)
	if found>0:
		_sight_hint=game._world._monsters[found].grid
		_sight_id=found
		_sight_name=who
		_sight_turn=int(game._p_state.turn)
		_sight_at=game._world._dcss_grid
		_sight_floor=_floor_key()

func _visible_enemy(who:String)->int:
	if who.is_empty() or who=="目标":return 0
	var w:Node=game._world
	var found:=0
	for k in w._monsters:
		var md:Dictionary=w._monsters[k]
		if md.get("zh","")!=who or int(w.cells.get(md.grid,{}).get("hv",0))!=2:continue
		if w._dying_monsters.has(k) or w._missing_monsters.has(k):continue
		# Two identical names, including allies, make a default ambiguous.
		if found!=0 or md.get("is_plant",false) or int(md.get("att",0))!=0:return 0
		found=int(k)
	return found

func _floor_key()->String:
	var p:Dictionary=game._p_state
	return str(p.get("branch_code",""))+"."+str(p.get("depth",0))

func recent_obstacle()->bool:
	return _blocked_on>=0 and _blocked_on==int(game._p_state.turn) and _blocked_from==game._world._dcss_grid and _blocked_floor==_floor_key()

# A rejection is a report about a past attempt, never a prediction of the
# current ray. The actor can be annotated without selecting it or aiming.
func blocked_actor()->int:
	if _blocked_actor<=0 or not recent_obstacle() or game._is_dead or game._returning_to_lobby:return 0
	if mode==COMMAND:
		if not game._trail.button.visible or not game._trail._gear.get("blocked",false):return 0
	elif mode!=4 or root_key==120 or frame_grid()!=_blocked_grid:return 0
	var w:Node=game._world
	if int(w.cells.get(_blocked_grid,{}).get("hv",0))!=2 or w._monsters.get(_blocked_actor,{}).get("grid",EMPTY)!=_blocked_grid:return 0
	if w._missing_monsters.has(_blocked_actor) or w._dying_monsters.has(_blocked_actor):return 0
	return _blocked_actor

func frame_grid()->Vector2i:
	if cursor!=EMPTY or _sight_hint==EMPTY:return shot_grid()
	if mode!=4 or root_key==120 or _skip_ack or _want_cursor!=EMPTY or preview!=EMPTY or game._is_dead or game._returning_to_lobby:return EMPTY
	var w:Node=game._world
	if root_key==116 or int(game._p_state.turn)!=_sight_turn or _sight_at!=w._dcss_grid or _floor_key()!=_sight_floor:return EMPTY
	if int(w.cells.get(_sight_hint,{}).get("hv",0))!=2 or w.get_live_monster_id_at_grid(_sight_hint)!=_sight_id:return EMPTY
	if _visible_enemy(_sight_name)!=_sight_id:return EMPTY
	return _sight_hint

func _update_target() -> void:
	if not mode in TARGET:return
	if mode==4:game._world._relic.sight(wand_hint,frame_grid())
	var caption:="察看" if root_key==120 else ("主手瞄准" if root_key==118 else "选择目标")
	if mode==3:caption="选择方向"
	if root_key==116:caption="同伴撤向" if orders.choice==114 else "指挥围攻"
	if _skip_ack:
		strip.text="该格无法瞄准，请重新选格"
		return
	if _want_cursor!=EMPTY:
		strip.text="正在选择目标…"
		return
	if cursor!=EMPTY:
		var g:Vector2i=game._world._dcss_grid
		var id:int=game._world.get_live_monster_id_at_grid(cursor)
		var name0:="自己" if cursor==g else "地面"
		var spot:Dictionary=game._world.cells.get(cursor,{})
		if int(spot.get("hv",0))==2:
			if spot.get("hm") is Dictionary:name0=str(spot.hm.get("zh",name0))
			if id!=0:name0=str(game._world._monsters[id].get("zh","目标"))
		else:
			name0="视野外"
		caption+="　·　%s　%d 格"%[name0,maxi(absi(cursor.x-g.x),absi(cursor.y-g.y))]
		if id>0 and blocked_actor()==id:caption+="　·　上次射线受阻"
	elif not _last_note.is_empty() and root_key!=116:
		caption=_last_note.left(35)
		if mode==4 and root_key!=120:
			if recent_obstacle():caption+="　·　上次射线受阻"
			elif frame_grid()!=EMPTY:caption+="　·　%d 格"%maxi(absi(_sight_hint.x-game._world._dcss_grid.x),absi(_sight_hint.y-game._world._dcss_grid.y))
			else:caption+="　·　按「下一」选格"
	elif mode!=3:
		caption+="　·　轻触选格，按右下键确认"
	if mode==4 and wand_hint in Wands.SPEC:
		var shown:=Wands.title(wand_hint)
		caption=shown+"　·　"+caption.trim_prefix("瞄准：").strip_edges()
	strip.text=caption

func _aim(p:Vector2i) -> void:
	if not mode in TARGET:return
	if p==_want_cursor:return
	var repeated:=p==cursor and _want_cursor==EMPTY
	if repeated and not _skip_ack:return
	_sight_hint=EMPTY
	_want_cursor=p
	_skip_ack=false
	_aim_since=Time.get_ticks_msec()
	if repeated:
		_want_cursor=EMPTY
		_update_target()
		game._world_overlay.queue_redraw()
		return
	game._world_overlay.queue_redraw()
	game._client.send_target_cursor_abs(p.x,p.y)

func _cycle(step:int) -> void:
	# The mobile bridge only reports explicit mouse cursors. Cycle through
	# visible actors and request the exact square, leaving range to the core.
	var w:Node=game._world
	var here:Vector2i=w._dcss_grid
	var choices:Array[Vector2i]=[]
	var max_range:=8
	if root_key==118 and int(game._p_state.get("haoke_weapon_ranged",0))==0:
		max_range=maxi(1,int(game._p_state.get("haoke_weapon_reach",1)))
	for md in w._monsters.values():
		var g:Vector2i=md.grid
		if md.get("is_plant",false) or (root_key!=120 and int(md.get("att",0))!=0):continue
		if w.get_live_monster_id_at_grid(g)==0 or int(w.cells.get(g,{}).get("hv",0))!=2:continue
		if maxi(absi(g.x-here.x),absi(g.y-here.y))<=max_range:choices.append(g)
	if choices.is_empty():
		strip.text="此范围内没有可切换的目标"
		return
	choices.sort_custom(func(a:Vector2i,b:Vector2i):
		var diff:=a.distance_squared_to(here)-b.distance_squared_to(here)
		return diff<0 or (diff==0 and (a.y<b.y or (a.y==b.y and a.x<b.x)))
	)
	var at:=choices.find(cursor if _want_cursor==EMPTY else _want_cursor)
	if at<0:at=-1 if step>0 else 0
	_aim(choices[posmod(at+step,choices.size())])

func set_cursor(p:Vector2i) -> void:
	_sight_hint=EMPTY
	cursor=p
	if p!=EMPTY and (_want_cursor==p or mode==3):
		_want_cursor=EMPTY
		_skip_ack=false
	_update_target()
	game._world_overlay.queue_redraw()

func tap(pos:Vector2) -> void:
	if not open():return
	if guide.visible or supplement.visible or game._sys_menu_panel.visible or (_keyboard and _keyboard.visible):
		game._close_hud_popups()
		return
	if mode==MORE:
		answer(32)
		return
	if not (mode==COMMAND or mode in TARGET):return
	var w:Node=game._world
	var mid:int=w.select_monster_at_screen(pos)
	var g:Vector2i=w._monsters[mid].grid if mid!=0 else w.screen_to_grid(pos)
	if mode==COMMAND and mid==0:g=game._trail.resolve_touch(pos,g)
	if g.x<0 or g.y<0 or not w.cells.has(g):return
	if mode in TARGET:
		_aim(g)
		return
	# Off-screen labels indicate a bearing. Do not turn a tap on one into
	# a walk on the unrelated tile below, or a forced attack behind the hero.
	if mid!=0:
		var mark:Dictionary=w.label_bounds.get(mid,{})
		if mark.get("edge",false) and mark.box.has_point(pos):
			if not forced:game._read_actor(mid,false)
			return
	var delta:Vector2i=g-w._dcss_grid
	if delta==Vector2i.ZERO:return
	if maxi(absi(delta.x),absi(delta.y))==1:
		_step(delta)
		return
	if forced:return
	if mid==0:mid=w.get_live_monster_id_at_grid(g)
	if mid!=0:
		w.selected_monster_id=mid
		w.target_changed.emit(mid)
		game._append_hud_note("近身用方向攻击，远程用「主手」或「预备」瞄准。")
		return
	if w.is_first_person():return
	if str(w.cells[g].get("hf","unseen"))=="unseen":return
	_travel_to(g)

# The overlay cannot issue a move, and cannot use stale coordinates from
# the previous floor. Only a separate, confirmed stair choice gets here.
func stair_block(g:Vector2i,kind:String)->String:
	var w:Node=game._world
	var cell:Dictionary=w.cells.get(g,{})
	if g==w._dcss_grid or kind not in ["stairs_up","stairs_down"] or not w._explored_cells.has(g) or int(cell.get("hv",0))<1 or MapKey.feature(cell)!=kind:
		return MapKey.say("请选择本层已发现的楼梯。","Choose known stairs on this floor.")
	if nearby:
		return MapKey.say("视野里有敌人，先脱离战斗。","Enemies in sight. Break away first.")
	if int(cell.hv)>=2 and (cell.get("hm") is Dictionary or (cell.get("hc") is Dictionary and cell.hc.get("dmg",false))):
		return MapKey.say("楼梯被占用或有危险。","The stairs are blocked or unsafe.")
	return ""

func travel_stair(g:Vector2i,kind:String)->void:
	if not open() or mode!=COMMAND or forced or _travelling or game._input_mode!=COMMAND or not stair_block(g,kind).is_empty():return
	_travel_to(g,kind)

func _travel_to(g:Vector2i,kind:="")->void:
	var w:Node=game._world
	_walk_from=w._dcss_grid
	_walk_issued_at=int(game._p_state.turn)
	_walk_kind=kind
	_travelling=true
	_stopping=false
	_trip_elapsed=.0
	issued=true
	busy_since=Time.get_ticks_msec()
	w.show_tap_marker(g.x,g.y)
	game._journal.note_request(-1,int(game._p_state.turn))
	game._client.send_click_abs(g.x,g.y,1)

# The bridge can echo the synthetic mouse token as MSGCH_EXAMINE_FILTER.
# Require an acknowledged step in this exact request; never swallow a refusal.
func walk_message(body:String,channel:int,turn:int)->String:
	if channel!=24 or turn<0 or _walk_issued_at!=turn or not _travelling or game._world._dcss_grid==_walk_from:return body
	if body not in ["未知指令。","Unknown command."]:return body
	_walk_issued_at=-1
	if _walk_kind=="stairs_down":return MapKey.say("正在前往下行楼梯。","Walking to the stairs down.")
	if _walk_kind=="stairs_up":return MapKey.say("正在前往上行楼梯。","Walking to the stairs up.")
	return MapKey.say("正在前往选定的位置。","Walking to the selected tile.")

func _clear_camera() -> void:
	game._cam_touches.clear()
	game._pinch_prev_dist=0.
	game._rmb_dragging=false
	game._lmb_down_time=-1.

func release_all() -> void:
	epoch+=1
	orders.unarm()
	pad.cancel()
	_clear_camera()
	_end_peek()
	forced=false
	close_aux()
	if mode==COMMAND and game._in_game and not game._is_dead:_update_ui()

func close_aux() -> void:
	if adjusting():settings.dismiss()
	if guide:guide.hide()
	if _keyboard:_keyboard.hide()

func reset() -> void:
	orders.clear()
	if plate:plate.reset()
	nearby=false
	mode=0
	_travelling=false
	_stopping=false
	issued=false
	pending_list=false
	root_key=0
	_sight_hint=EMPTY
	_sight_id=0
	_blocked_on=-1
	_blocked_actor=0
	_blocked_grid=EMPTY
	_blocked_from=EMPTY
	_blocked_floor=""
	cursor=EMPTY
	_want_cursor=EMPTY
	_skip_ack=false
	_spell_request=false
	_list_hint=false
	_last_note=""
	wand_hint=""
	mask=0
	release_all()

func back_out() -> void:
	game._grimoire.cancel()
	if adjusting():
		settings.dismiss()
	elif supplement.visible or guide.visible or game._sys_menu_panel.visible or (_keyboard and _keyboard.visible):
		game._close_hud_popups()
	elif forced:
		forced=false
		_update_ui()
	elif mode==0 and _travelling and not _stopping:
		_stopping=true
		game._client.send_key(STOP_KEY)
	elif mode!=COMMAND:
		answer(ESC)
	elif game._log_expanded:
		game._toggle_log_expand()
	elif open():
		game._sys_menu_panel.show()

func _toggle_keyboard() -> void:
	if not _keyboard:
		_keyboard=PanelContainer.new()
		_keyboard.set_anchors_preset(Control.PRESET_CENTER)
		_keyboard.offset_left=-342.
		_keyboard.offset_right=342.
		_keyboard.offset_top=-158.
		_keyboard.offset_bottom=158.
		Menus.trim(_keyboard)
		var rows:=VBoxContainer.new()
		rows.add_theme_constant_override("separation",8)
		_keyboard.add_child(rows)
		for row in ["1234567890","qwertyuiop","asdfghjkl","zxcvbnm-.*","⇧ ⌫✓"]:
			var hb:=HBoxContainer.new()
			hb.alignment=BoxContainer.ALIGNMENT_CENTER
			hb.add_theme_constant_override("separation",6)
			rows.add_child(hb)
			for letter in row:
				var k:=Button.new()
				k.custom_minimum_size=Vector2(60,51)
				k.text={"⇧":"大小写"," ":"空格","⌫":"退格","✓":"完成"}.get(letter,letter)
				if row=="⇧ ⌫✓":k.custom_minimum_size.x=142.
				Art.keyface(k,Menus.Dawn)
				hb.add_child(k)
				k.pressed.connect(func():
					match letter:
						"⇧":
							_shift=not _shift
							for b in rows.find_children("*","Button",true,false):
								if b.text.length()==1:b.text=b.text.to_upper() if _shift else b.text.to_lower()
						"⌫":answer(8)
						"✓":answer(ENTER)
						" ":answer(32)
						_:answer(k.text.unicode_at(0))
				)
		game._play_hud.add_child(_keyboard)
		_keyboard.hide()
	_keyboard.visible=not _keyboard.visible


func marked_grid()->Vector2i:
	if not mode in TARGET or _skip_ack or _want_cursor!=EMPTY or preview!=EMPTY:return EMPTY
	return cursor

func shot_grid()->Vector2i:
	if mode!=4 or root_key==120 or game._is_dead or game._returning_to_lobby:return EMPTY
	var g:=marked_grid()
	if g==EMPTY or int(game._world.cells.get(g,{}).get("hv",0))!=2:return EMPTY
	return g

func has_cursor()->bool:
	return preview!=EMPTY or marked_grid()!=EMPTY

func draw_grid(canvas:Control)->void:
	var hint:=not has_cursor()
	var grid:=frame_grid() if hint else (preview if preview!=EMPTY else cursor)
	if grid==EMPTY:return
	var w:Node=game._world
	var cam:Camera3D=w._cam
	if not cam:return
	# Text alone is not a selected square. Draw only the bearing to a
	# uniquely identified, visible opponent. It cannot commit a shot.
	if hint:
		if w.is_first_person() or grid==w._dcss_grid or blocked_actor()!=0:return
		var point:Vector3=w.grid_to_world(grid.x,grid.y)
		point.y=w._get_actor_stair_y(grid,point)+.18
		var launch:Vector3=w._hero_world_pos+Vector3.UP*.45
		if cam.is_position_behind(launch) or cam.is_position_behind(point):return
		var marker:=cam.unproject_position(point)
		var origin:=cam.unproject_position(launch)
		var region:=Rect2(Vector2(20,20),canvas.size-Vector2(40,40))
		if region.has_point(marker) and region.has_point(origin):
			Sight.bearing(canvas,origin,marker,Color("ffcc7c"),false,w.reduced_motion)
		return
	var tile:float=w.TILE
	var center:Vector3=w.grid_to_world(grid.x,grid.y)
	center.y=w._get_actor_stair_y(grid,center)+.07
	var explicit:=mode in TARGET and preview==EMPTY
	var c:=Color("89f3f1") if mode in TARGET else Color("ffdd89")
	if int(w.cells.get(grid,{}).get("hv",0))==2 and w.get_live_monster_id_at_grid(grid)!=0:
		c=Color("ffcb72") if explicit else Color("ff975a")
	if explicit and grid!=w._dcss_grid and Sight.offscreen(canvas,cam,center,grid-w._dcss_grid,c):return
	var pts:=PackedVector2Array()
	for v in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]:
		var world:Vector3=center+v*tile*.47
		if cam.is_position_behind(world):return
		pts.append(cam.unproject_position(world))
	canvas.draw_colored_polygon(pts,Color(c,.14))
	for i in 4:
		var a:=pts[i]
		var b:=pts[(i+1)%4]
		var e:=pts[(i+3)%4]
		canvas.draw_line(a,b,Color(c,.65),1.7,true)
		var cap:=PackedVector2Array([e.lerp(a,.78),a,b.lerp(a,.78)])
		canvas.draw_polyline(cap,Color("1b0f0c"),6.,true)
		canvas.draw_polyline(cap,c,4.4 if explicit else 3.3,true)
	if explicit:
		Sight.brackets(canvas,cam.unproject_position(center),pts,c,w.reduced_motion)
	if mode in TARGET and grid!=w._dcss_grid and not w.is_first_person():
		var p:Vector3=w._hero_world_pos+Vector3.UP*.08
		if not cam.is_position_behind(p):
			var from:=cam.unproject_position(p)
			var dest:=cam.unproject_position(center)
			if from.distance_to(dest)<canvas.size.length()*1.5:
				Sight.bearing(canvas,from,dest,c,explicit,w.reduced_motion)
