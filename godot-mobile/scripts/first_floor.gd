extends Control
## A non-modal field guide. It observes the real turn, equipment, map and
## inventory. No game input, travel, item use or save-file operations live here.
const Art:=preload("res://scripts/ember_art.gd")
const PATH:="user://first_floor.cfg"
const COUNT:=5
const MapKey=preload("res://scripts/atlas_key.gd")
const NONE:=-1
const MOVEMENT:=0
const EXPLORE:=1
const COMBAT:=2
const PACK:=3
const STAIRS:=4
var game:Node
var page:=NONE
var card:Control
var skip:Button
var onward:Button
var replay:Button
var _state:=ConfigFile.new()
var _uid:=""
var _ready_grid:=false
var _grid:=Vector2i.ZERO
var _turn:=0
var _request:=-1
var _saw_hit:=false
var _fought:=false
var _bag:=false
var _closed:=false
var _review:=false
var _view:=[]
var _anchor:Control
var _clock:=.0
var _pulse:=0.
var _stamp:=""
var _pressed:=""
var _error_noted:=false
var _reminder:=false
var _corner:=0
var _check:=0.

func mount(controller:Node,button:Button)->void:
	game=controller
	replay=button
	replay.hide()
	name="FirstFloor"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	if _state.load(PATH)!=OK:_state.clear()
	_closed=bool(_state.get_value("guide","closed",false))
	card=Art.fill(self,true)
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	card.draw.connect(_draw_card)
	skip=Art.action(card,"跳过教程",_skip,"",false,21,Art.MUTE)
	onward=Art.action(card,"下一步",_next,"",false,22,Art.JADE)
	for b in [skip,onward]:
		b.button_down.connect(_remember)
	reset()

func reset()->void:
	page=NONE
	_uid=""
	_pressed=""
	_view=[]
	_anchor=null
	_ready_grid=false
	_review=false
	_fought=false
	_bag=false
	_saw_hit=false
	_reminder=false
	_request=-1
	if is_instance_valid(replay):replay.hide()
	hide()
	set_process(false)

func in_dungeon()->bool:
	return str(game._p_state.branch_code)=="D" and int(game._p_state.depth)==1

func begin(fresh:bool,challenge:bool)->void:
	reset()
	_uid=str(game._journal.run.get("uid",""))
	if _uid.is_empty():return
	update_floor()
	if not in_dungeon():return
	if fresh and not challenge and not _closed and int(game._p_state.turn)==0:
		_change(MOVEMENT)
	elif not fresh and _state.get_value("session","uid","")==_uid:
		var last:=int(_state.get_value("session","page",NONE))
		if last>=MOVEMENT and last<COUNT:
			_fought=bool(_state.get_value("session","fought",false))
			_bag=bool(_state.get_value("session","bag",false))
			_review=bool(_state.get_value("session","review",false))
			_change(last)

func update_floor()->void:
	if not is_instance_valid(replay):return
	var here:=in_dungeon()
	replay.visible=here and not _uid.is_empty()
	if not here and page!=NONE:_finish()

func again()->void:
	if not in_dungeon() or not game._in_game or _uid.is_empty():return
	game._turns.release_all()
	_review=true
	_fought=false
	_bag=false
	_reminder=false
	game._world.play_ui_click()
	_change(MOVEMENT)

func _remember()->void:
	_pressed=_stamp

func _can_accept()->bool:
	return visible and page!=NONE and _pressed==_stamp and in_dungeon() and game._turns.open() and not game._sys_menu_panel.visible

func _skip()->void:
	if not _can_accept():return
	game._world.play_ui_click()
	_finish()

func _next()->void:
	if not _can_accept():return
	game._world.play_ui_click()
	if page==STAIRS:_finish()
	else:_change(page+1)

func _save()->void:
	# One small local preference, entirely separate from dcss_runtime/saves.
	_state.set_value("guide","closed",_closed)
	if page==NONE:
		if _state.has_section("session"):_state.erase_section("session")
	else:
		_state.set_value("session","uid",_uid)
		_state.set_value("session","page",page)
		_state.set_value("session","fought",_fought)
		_state.set_value("session","bag",_bag)
		_state.set_value("session","review",_review)
	if _state.save(PATH)!=OK and not _error_noted:
		_error_noted=true
		push_warning("Could not persist the first-floor lesson preference.")

func _finish()->void:
	_closed=true
	page=NONE
	_save()
	_pressed=""
	_anchor=null
	hide()
	set_process(false)

func _change(next:int)->void:
	_pressed=""
	page=next
	_turn=int(game._p_state.turn)
	_grid=game._world._dcss_grid
	_ready_grid=bool(game._in_game) and game._world.cells.has(_grid)
	_request=-1
	_saw_hit=false
	_reminder=false
	_stamp=""
	_save()
	set_process(true)
	hide()

func command(key:int)->void:
	if page==NONE or not in_dungeon():return
	if key==111:_request=int(game._p_state.turn)

func effect(fx:Dictionary)->void:
	if page==NONE or not in_dungeon():return
	if bool(fx.get("player",false)) and str(fx.get("kind","")) in ["melee_hit","ranged_hit","spell_hit","kill"]:
		_saw_hit=true

func _observe()->void:
	var t:Node=game._turns
	var w:Node=game._world
	var now:=int(game._p_state.turn)
	if not _ready_grid and w.cells.has(w._dcss_grid):
		_grid=w._dcss_grid
		_ready_grid=true
	if game._pack.visible and not _bag:
		_bag=true
		_save()
	if _saw_hit and not _fought:
		_fought=true
		_save()
	if not t.open() or t.mode!=1 or t.forced:return
	# Reviewing lessons near an enemy must still allow reading the first two pages.
	if _review and page<COMBAT:
		if now==_turn:return
		_review=false
	if page==STAIRS:_reminder=false
	if _fought and page<=COMBAT and not t.nearby:
		_change(STAIRS if _bag else PACK)
	elif page<COMBAT and t.nearby:
		_change(COMBAT)
	elif page<=EXPLORE and _request>=0 and now>_request:
		_change(COMBAT)
	elif page==MOVEMENT and _ready_grid and now>_turn and w._dcss_grid!=_grid:
		_change(EXPLORE)
	elif page==PACK and _bag:
		_change(STAIRS)
	elif page==STAIRS:
		_reminder=MapKey.feature(w.cells.get(w._dcss_grid,{}))=="stairs_down"

func _combat()->Array:
	var t:Node=game._turns
	var p:Dictionary=game._p_state
	var keys:Array=t.actions
	if not t.nearby:
		return ["准备交战","遇敌时自动探索会停下。","相邻时，向敌人移动就会攻击。","strike",keys[0]]
	if _fought and t.nearby:
		return ["留好退路","身边还有敌人。后退一步，","让它们挨个通过窄门。","shield",t.pad]
	if t.nearby and keys[0].text=="应对":
		return ["先保命","点「应对」看可用的脱险方法。","有敌人时不要原地休息。","shield",keys[0]]
	if t.mask!=0:
		return ["贴身迎战","朝相邻敌人走一步就是攻击。","点「"+str(keys[0].text)+"」可自动出手一次。","strike",keys[0]]
	if int(p.haoke_weapon_ranged)!=0:
		return ["远程射击","点「主手」瞄准，再确认射击。","取消瞄准不会消耗回合。","bow",keys[4]]
	if keys[7].visible:
		return ["试试魔杖","点「魔杖」选效果，再确认目标。","每次使用都会消耗充能。","wand",keys[7]]
	if keys[2].visible and keys[2].text=="施法":
		return ["远程施法","点「施法」选择法术和目标。","释放前看清魔力和射程。","fire",keys[2]]
	if int(p.haoke_weapon_reach)>1 and keys[4].visible:
		return ["长柄突刺","隔一格也能用「主手」刺击。","贴身时朝敌人移动就能攻击。","trident",keys[4]]
	return ["迎击敌人","朝相邻敌人移动就能攻击。","「迎战」会自动接近或攻击一次。","strike",keys[0]]

func _lesson()->Array:
	var t:Node=game._turns
	var keys:Array=t.actions
	if page==COMBAT:return _combat()
	match page:
		MOVEMENT:return ["迈出第一步","按住方向预览，松手走一格。","你停下来时，敌人也会等。","compass",t.pad]
		EXPLORE:return ["探索地牢","点「探索」自动走，遇敌会停。","想提前停下就点「停止」。","compass",t.left.get_child(0)]
		PACK:return ["整理背包","点「背包」查看物品和装备。","打开看看不会消耗回合。","bag",keys[5]]
		_:
			if keys[1].visible and keys[1].text=="下层":
				return ["通往下一层","脚下就是向下的楼梯。","准备好再点「下层」。","down",keys[1]]
			if _reminder and keys[1].visible and keys[1].text=="拾取":
				return ["楼梯上有物品","先拾取，或点「更多」里的下楼。","离开第一层后教程会结束。","down",keys[6]]
			var panel:Control=game._minimap_panel if game._minimap_visible else game._btn_map_chip
			if game._minimap_visible and game._world.chart.sites.get("stairs_down",[]).is_empty():
				return [MapKey.say("找到下行楼梯","Find the stairs"),MapKey.say("点「探索」找楼梯，点小地图定位。","Explore first, then tap the map."),MapKey.say("绿色双箭头向下，橙门是出口。","Green goes down. Orange exits."),"down",panel]
			var cue:=MapKey.say("点右上角小地图，找绿色下箭头。","Open the map. Look for green chevrons.")
			if not game._minimap_visible:cue=MapKey.say("先点「地图」，再点小图展开。","Tap Map, then tap the minimap.")
			return [MapKey.say("找到下行楼梯","Find the stairs"),cue,MapKey.say("前往楼梯，再点「下层」。","Walk there, then tap Down."),"down",panel]

func _placement(refresh:bool)->Vector2:
	# Stay below the fixed status row even on the first layout pass. A
	# newly seen monster must never be the very thing a lesson covers.
	var w:Node=game._world
	var sw:=clampf(size.x*.307,493.,572.)
	var top:=clampf(game._status_crest.get_parent().get_global_rect().end.y+13.,146.,178.)
	var choices:=[Vector2(24.,top),Vector2(size.x*.5-sw*.5,112.),Vector2(size.x-sw-31.,262.),Vector2(24.,top+144.)]
	if not game._turns.nearby:_corner=0
	elif refresh and is_instance_valid(w._cam) and not skip.button_pressed and not onward.button_pressed:
		var areas:Array[Rect2]=[]
		var cam:Camera3D=w._cam
		for mid in w._monsters:
			var md:Dictionary=w._monsters[mid]
			if cam.is_position_behind(md.pos):continue
			var p:=cam.unproject_position(md.pos)
			var q:=cam.unproject_position(md.pos+Vector3.UP*md.height)
			areas.append(Rect2(p,Vector2.ZERO).expand(q).grow(66.))
		var hero:Vector3=w.grid_to_world(w._dcss_grid.x,w._dcss_grid.y)
		var focus:=Rect2(cam.unproject_position(hero),Vector2.ZERO).expand(cam.unproject_position(hero+Vector3.UP*2.)).grow(58.)
		var best:=INF
		for i in choices.size():
			var box:=Rect2(choices[i],Vector2(sw,191.))
			var score:=.0 if i==_corner else 1.+i
			if box.intersects(focus):score+=5400.+box.intersection(focus).get_area()
			for r:Rect2 in areas:
				if box.intersects(r):score+=8000.+box.intersection(r).get_area()
			if score<best:
				best=score
				_corner=i
	return choices[_corner]

func _process(dt:float)->void:
	if page==NONE:return
	if not game._in_game or game._returning_to_lobby or game._is_dead or not game._play_hud.visible:
		hide()
		return
	if not in_dungeon():
		update_floor()
		return
	_observe()
	var t:Node=game._turns
	var trail:Node=game._trail
	var ready:bool=trail._hud_open() and t.open() and _ready_grid and not game._scenic.visible and not game._pack.visible
	if not ready:
		_pressed=""
		hide()
		return
	# Use the live button bounds, including large controls and expanded trays.
	var current:=_lesson()
	var target:Control=current[4]
	_check-=dt
	var corner:=_placement(_stamp=="" or _check<=0.)
	if _check<=.0:_check=.161
	var stamp:=str(corner)+"|"+str(page)+"|"+str(current[0])+"|"+str(size)+"|"+str(target.get_global_rect())+"|"+str(current[1])
	if _stamp!=stamp:
		_stamp=stamp
		_pressed=""
		_anchor=target
		_view=current
		onward.text="知道了" if page==STAIRS else "下一步"
		var sw:=clampf(size.x*.307,493.,572.)
		Art.pos(card,corner.x,corner.y,sw,191.)
		Art.pos(skip,sw-159.,15.,142.,53.)
		Art.pos(onward,sw-149.,116.,129.,58.)
		card.queue_redraw()
		queue_redraw()
	show()
	_clock+=dt
	if _clock>.065 and not game._world.reduced_motion:
		_pulse+=_clock
		_clock=.0
		queue_redraw()

func _draw_card()->void:
	if _view.is_empty():return
	var w:=card.size.x
	Art.panel(card,Rect2(Vector2.ZERO,card.size),Art.GOLD)
	Art.Icons.new(card).draw_symbol(str(_view[3]),Vector2(45.,43.),38.,Art.GOLD)
	Art.write(card,str(_view[0]),Vector2(78,53),29,Art.PALE,w-256.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(card,str(_view[1]),Vector2(24,96),23,Art.PALE,w-44.)
	Art.write(card,str(_view[2]),Vector2(24,130),20,Art.MUTE,w-176.)
	Art.write(card,"新手指引  %d/%d"%[page+1,COUNT],Vector2(24.,168.),19,Art.GOLD)
	for i in COUNT:
		var c:=Art.JADE if i<=page else Color("405369")
		var r:=Rect2(170.+i*28.,155.,22.,6.)
		card.draw_rect(r,c)
		if i==page:card.draw_rect(r.grow(2.),Color(Art.JADE,.56),1.)

func _draw()->void:
	if not is_instance_valid(_anchor) or not _anchor.is_visible_in_tree():return
	var r:=_anchor.get_global_rect().grow(5.)
	var a:=.81 if game._world.reduced_motion else .83+.14*sin(4.6*_pulse)
	var col:=Color(Art.JADE,a)
	var o:=r.get_center()
	# The minimap is a PanelContainer. Only test buttons against Array[Button].
	if _anchor==game._turns.pad or (_anchor is Button and _anchor in game._turns.actions):
		var radius:=minf(r.size.x,r.size.y)*.5
		draw_arc(o,radius+2.,.0,TAU,64,Color(Art.NIGHT,.9),6.,true)
		draw_arc(o,radius+2.,.0,TAU,64,col,3.,true)
		for i in 4:
			var angle:=i*PI*.5
			draw_arc(o,radius+7.,angle-.159,angle+.159,8,Art.GOLD,3.,true)
	else:
		Art.Frame._border(self,r,13.,Color(Art.NIGHT,.77),6.)
		Art.Frame._border(self,r,13.,col,3.)
