extends Control
## The last seven public positions. Scrubbing and playback operate on plain
## dictionaries only. The sole exit into the core is the explicit launch row.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Origins=preload("res://scripts/ember_origins.gd")
const Journal=preload("res://scripts/ember_journal.gd")
const CAPTIONS:={"won":"携宝凯旋","bailed out":"平安撤离","quit":"旅程止步","dead":"余烬未熄","disconnect":"连接中断"}
const Board=preload("res://scripts/ember_board.gd")
const Replay=preload("res://scripts/ember_replay.gd")
var replay:Replay
const BOARD:=340.
const STAGE_H:=644.
const EDGE:=39.
var game:Node
var page:Dictionary={}
var history:=false
var catalog:Button
const ReturnCard=preload("res://scripts/ember_return.gd")
var reenter:Button
var choose_map:ReturnCard
# The Android core accepts CK_DOWN. The Win32 preview core has 16-bit
# menu key events and cannot select another mode this way.
var seed_menu:=OS.has_feature("android")
var _ticket:Dictionary={}
var pinpoint:Button
var _pivot:={}
var _new_count:=0
var current:=0
var moment:=0
var _scene:Control
var _plate:Control
var _board:Control
var _pressed_foe:=-1
var _pressed_step:=-1
var _fable:Texture2D
var _stage:Control
var _scroll:ScrollContainer
var _report:Label
var _detail:=false
var _locked:=false
var _playing:=false
var _delay:=0.
var _left:=640.
var _width:=1480.
var _cue:Label
var close:Button
var reveal:Button
var again:Button
var different:Button
var earlier:Button
var later:Button
var playback:Button
var steps:Array[Button]=[]
var _flames:Control
var _age:=0.
var _tick:=.0
var _intro:Tween

func install(g:Node)->void:
	game=g
	name="EmberJournal"
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	_scene=Art.fill(self)
	_scene.draw.connect(_paint_backdrop)
	Board.warm()
	_flames=Art.fill(self)
	_flames.draw.connect(_spark)
	_stage=Control.new()
	_stage.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(_stage)
	_stage.draw.connect(_paint_summary)
	_plate=Control.new()
	_stage.add_child(_plate)
	_plate.mouse_filter=MOUSE_FILTER_IGNORE
	_plate.draw.connect(_paint_plate)
	_board=Control.new()
	_plate.add_child(_board)
	_board.mouse_filter=Control.MOUSE_FILTER_STOP
	_board.gui_input.connect(_board_input)
	Art.pos(_board,EDGE+4.,134.,BOARD,BOARD)
	_scroll=ScrollContainer.new()
	_plate.add_child(_scroll)
	_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	_report=Label.new()
	_report.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_report.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_report.add_theme_font_override("font",Art.Semi)
	_report.add_theme_font_size_override("font_size",22)
	_report.add_theme_constant_override("line_spacing",6)
	_report.add_theme_color_override("font_color",Art.PALE)
	_report.mouse_filter=MOUSE_FILTER_IGNORE
	_scroll.add_child(_report)
	close=Art.action(_stage,"返回大厅",leave,"compass",false,24)
	reveal=Art.action(_stage,"完整战报",_toggle_report,"scroll",false,24)
	different=Art.blank(_stage,"换个出身",_launch_alt)
	different.draw.connect(_other_hero)
	again=Art.action(_stage,"再来一局",_launch_same,"",true,29)
	earlier=Art.action(_plate,"上一局",_flip.bind(1),"",false,21)
	later=Art.action(_plate,"下一局",_flip.bind(-1),"",false,21)
	catalog=Art.action(_plate,"图鉴",_show_codex,"crystal",false,21,Art.JADE)
	pinpoint=Art.action(_stage,"回看转折",_jump,"",false,19,Art.JADE)
	playback=Art.action(_plate,"放大回看",_expand,"",false,22,Art.JADE)
	_cue=Frame.tag("",27,Art.GOLD,true)
	_stage.add_child(_cue)
	for i in Journal.WINDOWS:
		var b:=Art.blank(_plate,"",_select.bind(i))
		b.draw.connect(_step_face.bind(b,i))
		steps.append(b)
	_steps_visible(false)
	replay=Replay.new()
	add_child(replay)
	replay.setup(self)
	reenter=Art.action(_stage,"同图再战",_same_map,"compass",false,23,Art.JADE)
	choose_map=ReturnCard.new()
	add_child(choose_map)
	choose_map.install(self)
	resized.connect(_layout)
	_layout()
	set_process(false)

func _layout()->void:
	if not _stage:return
	_width=clampf(size.x-128.,1410.,1660.)
	_left=clampf(_width*.425,570.,705.)
	var w:=_width-_left
	Art.pos(_stage,(size.x-_width)*.5,(size.y-782.)*.5,_width,782.)
	Art.pos(_plate,_left,0,w,STAGE_H)
	Art.pos(catalog,w-214.,400.,172.,72.)
	Art.pos(pinpoint,_left-289.,508.,226.,58.)
	Art.pos(reenter,_left-257.,211.,207.,73.)
	Art.pos(playback,w-167.,28.,131.,63.)
	Art.pos(earlier,w-425.,28.,118.,63.)
	Art.pos(later,w-296.,28.,118.,63.)
	Art.pos(_scroll,43.,124.,w-90.,483.)
	var diff:=clampf(_width*.245,343.,442.)
	var same:=clampf(_width*.247,350.,466.)
	var half:=(_width-diff-same-72.)*.5
	Art.pos(close,0.,686.,half,94.)
	Art.pos(reveal,half+24.,686.,half,94.)
	Art.pos(different,_width-diff-same-24.,686.,diff,94.)
	Art.pos(again,_width-same,686.,same,94.)
	Art.pos(_cue,0.,684.,_width,94.)
	var width:=(w-2.*EDGE-6.*10.)/7.
	for i in steps.size():
		Art.pos(steps[i],EDGE+(width+10.)*i,508.,width,103.)
	for n in [_scene,_stage,_plate,_flames]:n.queue_redraw()

func open_saved()->void:
	if game._journal.pages.is_empty() or not game._in_startup_menu:return
	current=0
	show_page(game._journal.pages.front(),true)

func show_page(row:Dictionary,archived:=false)->void:
	if row.is_empty():return
	var fresh:bool=not visible or page.get("uid","")!=str(row.uid)
	page=row
	_ticket={}
	if seed_menu and row.exit=="dead" and game._journal.map_code(page,game._client.save_dir)!="":
		_ticket=Journal.challenge(page)
	_pivot=Journal.turning_point(page)
	_new_count=game._journal.new_entries(str(page.uid)).size()
	history=archived
	_locked=false
	if fresh:
		choose_map.dismiss()
		replay.reset()
		_detail=false
		_playing=false
		_age=0.
		moment=maxi(0,page.tape.size()-1)
		_scroll.scroll_vertical=0
	_report.text=str(page.report)
	if not _ticket.is_empty():_report.text+="\n地图种子    "+str(_ticket.code)
	if page.original!="":_report.text+="\n\n原版记录\n\n"+str(page.original)
	if not page.lines.is_empty():
		_report.text+="\n\n最后的消息\n"
		for row0 in page.lines:
			_report.text+="\n第 %d 回合    %s" % [int(row0[0]),str(row0[1])]
	_fable=Art.paint(int(page.role)) if page.exit=="won" and int(page.role)>=0 else load("res://assets/ember/cinder.png")
	again.text="自选新角色" if int(page.role)<0 else "同职业新图"
	close.text="回到大厅" if not history else "返回选角"
	reveal.text="完整战报"
	show()
	set_process(true)
	_refresh()
	if fresh and not history:
		game._trail.play("won" if page.exit=="won" else "farewell")
		if not game._world.reduced_motion:
			modulate.a=.0
			if is_instance_valid(_intro):_intro.kill()
			_intro=create_tween()
			_intro.tween_property(self,"modulate:a",1.,.43).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func reset()->void:
	_ticket={}
	choose_map.dismiss()
	replay.reset()
	if is_instance_valid(_intro):_intro.kill()
	modulate.a=1.
	hide()
	set_process(false)
	_playing=false
	_locked=false
	history=false
	page={}
	_fable=null
	_report.text=""
	_scene.queue_redraw()

func _refresh()->void:
	reenter.visible=not _locked and not _ticket.is_empty()
	catalog.visible=not _locked and not _detail and not game._journal.book.is_empty()
	catalog.text="图鉴 +%d"%_new_count if _new_count>0 else "图鉴"
	catalog.queue_redraw()
	pinpoint.visible=not _locked and not _pivot.is_empty() and not _detail
	if pinpoint.visible:
		pinpoint.text="回看第 %d 回合"%int(page.tape[int(_pivot.i)].turn)
		pinpoint.queue_redraw()
	_cue.visible=_locked
	close.visible=not _locked
	reveal.visible=not _locked and page.exit!="disconnect"
	different.visible=not _locked and page.exit!="disconnect"
	again.visible=different.visible
	_scroll.visible=_detail
	_board.visible=not _detail and not _locked and not page.tape.is_empty()
	_pressed_foe=-1
	reveal.text="战局回看" if _detail else "完整战报"
	earlier.visible=history
	later.visible=history
	earlier.disabled=current+1>=game._journal.pages.size()
	later.disabled=current<=0
	playback.visible=not _locked and not _detail and not page.tape.is_empty()
	if replay.visible:replay.redraw()
	_steps_visible(not _locked and not _detail)
	_layout()
	different.queue_redraw()

func _steps_visible(on:bool)->void:
	for i in steps.size():
		steps[i].visible=on and i<page.tape.size()
		steps[i].queue_redraw()

func _select(i:int)->void:
	if _locked or _detail or i<0 or i>=page.tape.size():return
	_playing=false
	moment=i
	_refresh()

# Both views open the same visible enemy, even when a newer run discovered gear.
func current_foe()->int:
	if page.is_empty() or moment<0 or moment>=page.tape.size():return -1
	var killer:=Journal.opponent(page) if _last_blow(moment) else -1
	var nearest:=99.
	var selected:=-1
	for foe in page.tape[moment].foes:
		var d:=Vector2(foe[0],foe[1])
		if maxf(absf(d.x),absf(d.y))>4.:continue
		var i:=Journal.Index.foe_id(foe[2])
		if i<0 or not game._journal.book.has(str(i)):continue
		if i==killer:return i
		if d.length_squared()<nearest:
			nearest=d.length_squared()
			selected=i
	return selected

func _show_codex()->void:
	if _locked or page.is_empty() or _detail:return
	_playing=false
	_refresh()
	game._open_codex(str(page.uid),current_foe())

func _foe_here(pos:Vector2)->int:
	if page.is_empty() or moment<0 or moment>=page.tape.size():return -1
	var at:=pos-Vector2.ONE*BOARD*.5
	var chosen:=-1
	var best:=BOARD/9.*.82
	for foe in page.tape[moment].foes:
		if absf(foe[0])>4 or absf(foe[1])>4:continue
		var n:=Journal.Index.foe_id(foe[2])
		var distance:=at.distance_to(Vector2(float(foe[0]),float(foe[1]))*BOARD/9.)
		if distance<best:
			best=distance
			chosen=n
	if chosen<0 or not game._journal.book.has(str(chosen)):return -1
	return chosen

func _board_input(e:InputEvent)->void:
	if _locked or _detail or not visible or game._codex.visible or not _board.visible:return
	if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
	if not (e is InputEventMouseButton or e is InputEventScreenTouch):return
	var n:=_foe_here(e.position)
	if e.pressed:
		_pressed_foe=n
		_pressed_step=moment
	elif not e.canceled and n==_pressed_foe and moment==_pressed_step and Rect2(Vector2.ZERO,_board.size).has_point(e.position):
		_playing=false
		_pressed_step=-1
		if n>=0:
			_refresh()
			game._open_codex(str(page.uid),n)
		else:replay.open()
		_pressed_foe=-1
	else:
		_pressed_foe=-1
		_pressed_step=-1

func _jump()->void:
	if _pivot.is_empty() or _locked:return
	_select(int(_pivot.i))
	replay.open()

func _expand()->void:
	if not replay.visible:replay.open(true)

func suspend()->void:
	if not visible:return
	_playing=false
	_pressed_foe=-1
	_pressed_step=-1
	replay.suspend()

func _toggle_play()->void:
	if _locked or _detail:return
	_playing=not _playing
	if _playing and moment>=page.tape.size()-1:moment=0
	_delay=.79
	_refresh()

func _process(dt:float)->void:
	if _locked or page.is_empty() or choose_map.visible or (game._codex and game._codex.visible):return
	_age+=dt
	if not replay.visible and not game._world.reduced_motion:
		_tick+=dt
		if _tick>.048:
			_tick=0.
			_flames.queue_redraw()
	if not _playing:return
	_delay-=dt
	if _delay<=0.:
		_delay=.94
		moment=mini(page.tape.size()-1,moment+1)
		if moment==page.tape.size()-1:_playing=false
		_refresh()

func _flip(dir:int)->void:
	if _locked or not history:return
	var pos:=current+dir
	if pos<0 or pos>=game._journal.pages.size():return
	current=pos
	show_page(game._journal.pages[pos],true)

func _toggle_report()->void:
	if _locked:return
	_detail=not _detail
	_playing=false
	_scroll.scroll_vertical=0
	_refresh()

func android_back()->void:
	if _locked:return
	if choose_map.visible:choose_map.dismiss()
	elif replay.visible:replay.dismiss()
	elif _detail:_toggle_report()
	elif history:leave()
	elif _playing:_toggle_play()

func leave()->void:
	if _locked:return
	if history:reset()
	else:game._begin_return_to_lobby(false)

func _launch_alt()->void:
	if _locked or page.is_empty():return
	_send_to(int(page.alt))

func _launch_same()->void:
	if _locked or page.is_empty():return
	_send_to(int(page.role))

func _same_map()->void:
	if _locked or page.is_empty() or _ticket.is_empty() or replay.visible:return
	suspend()
	game._world.play_ui_click()
	choose_map.open(_ticket)

func _send_to(id:int,challenge:Dictionary={})->void:
	if _locked or choose_map.visible or page.is_empty():return
	if history:
		if not game._startup_available():return
		reset()
		if id<0:game._on_custom_newgame_pressed()
		else:game._start_quick_role(Origins.ROLES[id],challenge)
	elif game._is_dead and not game._returning_to_lobby:
		game._begin_return_to_lobby(true,id,challenge)

func lock(again0:bool,same_map:=false)->void:
	choose_map.dismiss()
	replay.reset()
	_locked=true
	_playing=false
	_cue.text="准备新角色与新地图…" if again0 else "正在返回大厅…"
	if same_map:_cue.text="正在重返这座地牢…"
	_refresh()

func _other_hero()->void:
	if page.is_empty():return
	var idx:=int(page.alt)
	var b:=different
	var r:=Rect2(Vector2.ZERO,b.size).grow(-2.)
	if r.size.x<220.:return
	Frame._metal(b,r,12.,Color("35526a") if b.button_pressed else Color("1c334a"),Art.NIGHT)
	Frame._border(b,r,12.,Color(Art.COLORS[idx],.81),1.9)
	Art.face(b,idx,Rect2(13.,12.,70.,70.))
	b.draw_rect(Rect2(13.,12.,70.,70.),Art.COLORS[idx],false,1.5)
	Art.write(b,"换"+str(Origins.ROLES[idx]["class"])+"开局",Vector2(104.,43.),25,Art.PALE,r.size.x-109.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(b,Origins.ROLES[idx].tag,Vector2(105.,75.),19,Art.COLORS[idx])

func _paint_backdrop()->void:
	var o:=_scene
	o.draw_rect(Rect2(Vector2.ZERO,size),Color("050b15"))
	if not _fable:return
	var edge:=_stage.position
	var w:=maxf(_left*1.18,_left+edge.x)
	var h:=w/1.5
	var x:=edge.x+_left*.45-w*.5
	var y:=edge.y+31.-h*.11
	o.draw_texture_rect(_fable,Rect2(x,y,w,h),false)
	var ink:=Color("050b15")
	Art.gradient(o,Rect2(x,y,w,95.),ink,Color(ink,.0))
	Art.gradient(o,Rect2(x,y,minf(w*.24,210.),h),ink,Color(ink,.0),true)
	Art.gradient(o,Rect2(x+w*.76,y,w*.24,h),Color(ink,.0),ink,true)
	var start:=edge.y+144.
	Art.gradient(o,Rect2(x,start,w,maxf(30.,y+h-start)),Color(ink,.0),ink)
	Art.gradient(o,Rect2(x,edge.y+137.,w,207.),Color(ink,.0),Color(ink,.91))
	o.draw_rect(Rect2(x,edge.y+344.,w,maxf(1.,y+h-edge.y-343.)),Color(ink,.91))
	Art.gradient(o,Rect2(0.,size.y-126.,size.x,126.),Color(Art.INK,.0),Art.INK)

func _spark()->void:
	if game._world.reduced_motion or page.is_empty():return
	for i in 37:
		var u:=float(i)
		var k:=fposmod(_age*(.13+.038*sin(u*5.))+u*.618,1.)
		var x:=fposmod(u*.82,1.)*(_left-100.)+39.+sin(k*PI+u)*33.
		var p:=_stage.position+Vector2(x,324.-k*372.)
		var alpha:=sin(k*PI)*(.62+.37*sin(_age*3.+u))
		var rad:=1.+1.2*absf(cos(u*4.37))
		Art.Brush.spark(_flames,p,rad,Color(Art.GOLD,alpha),1.55)

func _paint_summary()->void:
	if page.is_empty():return
	var o:=_stage
	var w:=_left-49.
	var tint:=Art.GOLD if page.exit!="dead" else Color("ffbc7c")
	var px:=62
	var caption:=str(CAPTIONS.get(page.exit,"远征手记"))
	o.draw_string_outline(Art.Bold,Vector2(0,274),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,8,Art.INK)
	Art.write(o,caption,Vector2(0,274),px,Art.PALE,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var idx:=int(page.role)
	Art.portrait(o,idx,Rect2(2.,306.,81.,81.),str(page.get("look","")))
	o.draw_rect(Rect2(2.,306.,81.,81.),tint,false,1.7)
	Art.write(o,Origins.caption(page.name)+"   ·   "+str(int(page.xl))+" 级",Vector2(108,337),28,tint,w-112.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(o,game._localize_hero_ids(page.cause),Vector2(108,379),23,Art.PALE,w-100.)
	Art.thread(o,Vector2(6.,413.),w-14.,Color(tint,.75))
	for i in 4:
		var x:float=(w*.25)*i
		var n:=int(page[["turn","gold","runes","score"][i]])
		Art.middle(o,["回合","金币","符文","得分"][i],Rect2(x,426.,w*.25,38.),21,Art.MUTE,false)
		Art.middle(o,str(n),Rect2(x,466.,w*.25,45.),29,Art.GOLD)
		if i>0:o.draw_line(Vector2(x,437.),Vector2(x,495.),Color(Art.BRASS,.48),1.2,true)
	var lower:=Rect2(0.,514.,w,131.)
	Frame._metal(o,lower,9.,Color("182536"),Color("0c1623"))
	Frame._border(o,lower,9.,Color(Art.BRASS,.58),1.2)
	var heading:="下一局"
	if page.exit=="won":heading="凯旋"
	elif page.exit=="disconnect":heading="连接状态"
	elif page.exit=="bailed out":heading="下次探索"
	if not game._journal.writable:heading+="   ·   手记未能写入"
	Art.write(o,heading,Vector2(17.,551.),22,tint,w-264. if pinpoint.visible else w-36.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var body:=str(page.tip)
	var length:=maxi(12,floori((w-52.)/23.))
	var first:=body.left(length)
	var second:=body.substr(first.length())
	if second!="" and second[0] in ["，","。","？","。","！","、"]:
		first+=second.left(1)
		second=second.substr(1)
	Art.write(o,first,Vector2(17.,595.),23,Art.PALE,w-24.)
	if second!="":Art.write(o,second,Vector2(17.,628.),23,Art.PALE,w-24.)

func _paint_plate()->void:
	if page.is_empty():return
	var o:=_plate
	var w:=o.size.x
	Art.panel(o,Rect2(Vector2.ZERO,o.size))
	var name0:="战局回看" if not _detail else "本局战报"
	if history:name0="远征手记    %d / %d" % [current+1,game._journal.pages.size()]
	Art.write(o,name0,Vector2(EDGE,73.),32,Art.GOLD,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	if not history and not _detail:
		var text0:=str(page.record)
		if text0=="":text0=Journal.place_string(page)
		Art.write(o,text0,Vector2(215.,72.),22,Art.JADE if page.record!="" else Art.STRAW,w-413.)
	Art.thread(o,Vector2(EDGE+5.,104.),w-2.*EDGE)
	if _detail:return
	if page.tape.is_empty():
		Art.middle(o,"本次没有可回看的局面",Rect2(54.,258.,w-108.,89.),25,Art.MUTE)
		return
	var snapshot:Dictionary=page.tape[clampi(moment,0,page.tape.size()-1)]
	var read:=Board.paint(o,page,moment,Vector2(EDGE+4.,134.),BOARD,game._journal.book)
	if read and not _locked:Art.middle(o,"轻触敌人查看图鉴",Rect2(EDGE,480.,BOARD+8.,25.),18,Art.JADE,false)
	var x:=EDGE+BOARD+39.
	var free:=w-x-EDGE
	var heading:="第 %d 回合" % int(snapshot.turn)
	if _last_blow(moment):heading+="   ·   致命一击"
	elif moment==int(_pivot.get("i",-1)):heading+="   ·   "+str(_pivot.label)
	Art.write(o,heading,Vector2(x,157.),26,Art.PALE,free,HORIZONTAL_ALIGNMENT_LEFT,true)
	var health:=clampf(float(snapshot.hp)/maxf(float(snapshot.max),1.),0.,1.)
	var hp_tint:=Art.ROSE if health<=.4 else Art.JADE
	var damage:=""
	if moment>0:
		var diff:=int(snapshot.hp)-int(page.tape[moment-1].hp)
		if diff!=0:damage="   "+Gear.signed_number(diff)
	Art.write(o,"生命  %d / %d%s" % [int(snapshot.hp),int(snapshot.max),damage],Vector2(x,205.),24,hp_tint,free-96.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(o,"魔力 %d"%int(snapshot.mp),Vector2(x+free-110.,204.),20,Color("a3d6ff"),110.,HORIZONTAL_ALIGNMENT_RIGHT)
	o.draw_rect(Rect2(x,221.,free,8.),Color("354354"))
	if health>0.:o.draw_rect(Rect2(x,221.,free*health,8.),hp_tint)
	var foes:=PackedStringArray()
	var counts:={}
	for enemy in snapshot.foes:
		if absf(enemy[0])<=4. and absf(enemy[1])<=4.:
			var enemy_name:=str(enemy[2])
			counts[enemy_name]=int(counts.get(enemy_name,0))+1
	for enemy_name in counts:
		foes.append(str(enemy_name)+(" ×%d"%int(counts[enemy_name]) if counts[enemy_name]>1 else ""))
	var line:="、".join(foes)+"   ·   %d 个贴身" % int(snapshot.near)
	if foes.is_empty():line="图内没有可见敌人"
	if snapshot.has("grip") and not _last_blow(moment):
		line=Journal.Hold.LABELS[int(snapshot.grip)]+"   ·   "+line
	Art.write(o,line,Vector2(x,274.),22,Art.ROSE if snapshot.near>0 else Art.MUTE,free)
	var log:=_messages(snapshot)
	var decision:=Journal.decision(page,moment)
	if not decision.is_empty():
		var choice:=("最后选择" if _last_blow(moment) else "当时选择")+"　"+decision
		var note_size:=21
		while note_size>17 and Art.Bold.get_string_size(choice,HORIZONTAL_ALIGNMENT_LEFT,-1,note_size).x>free:note_size-=1
		Art.write(o,choice,Vector2(x,323.),note_size,Art.STRAW,free,HORIZONTAL_ALIGNMENT_LEFT,true)
		Art.write(o,log[1] if log[1]!="" else log[0],Vector2(x,357.),21,Art.PALE,free)
	else:
		Art.write(o,log[0],Vector2(x,323.),21,Art.PALE,free)
		Art.write(o,log[1],Vector2(x,357.),21,Art.PALE,free)
	Art.thread(o,Vector2(x+6.,382.),free-10.,Color(Art.BRASS,.68))
	var note_width:=free-(188. if catalog.visible else 0.)
	var won_again:=int(page.get("rematch_turn",-1))
	var enemy:=int(page.get("rival",-1))
	if won_again>=0 and enemy>=0 and enemy<Journal.Index.KIND_COUNT and note_width>=194.:
		var r:=Rect2(x,405.,60.,60.)
		Journal.Index.paint(o,enemy,r,1.05)
		o.draw_rect(r,Art.GOLD,false,1.4)
		Art.write(o,"第 %d 回合"%won_again,Vector2(x+76.,426.),19,Art.MUTE,note_width-76.)
		Art.write(o,"再战得胜 · "+Journal.Index.NAMES[enemy],Vector2(x+76.,462.),21,Art.GOLD,note_width-76.,HORIZONTAL_ALIGNMENT_LEFT,true)
	elif page.gear!="" and note_width>=212.:
		Gear.icon(o,int(page.icon),Rect2(x+2.,405.,60.,60.))
		Art.write(o,"本局"+str(page.why),Vector2(x+79.,426.),19,Art.MUTE,note_width-79.)
		Art.write(o,game._localize_hero_ids(str(page.gear)),Vector2(x+79.,462.),23,Art.GOLD,note_width-79.,HORIZONTAL_ALIGNMENT_LEFT,true)
	else:
		var note:=str(page.milestone)
		if page.gear!="":note=game._localize_hero_ids(page.gear)
		if note=="":note=Journal.place_string(page)
		Art.write(o,"本局足迹",Vector2(x,421.),19,Art.MUTE)
		Art.write(o,note,Vector2(x,462.),22,Art.GOLD,note_width,HORIZONTAL_ALIGNMENT_LEFT,true)
	if not _locked and page.tape.size()<4:
		var space:=w-2.*EDGE
		Art.write(o,"轻触回合查看当时的局面",Vector2(EDGE+space*.47,565.),20,Art.MUTE,space*.53,HORIZONTAL_ALIGNMENT_RIGHT)

func _messages(snapshot:Dictionary)->Array:
	var results:=[]
	var t0:=int(snapshot.turn)
	var t1:=t0 if _last_blow(moment) else maxi(0,t0-1)
	for i in range(page.lines.size()-1,-1,-1):
		var row:Array=page.lines[i]
		if int(row[0])!=t1:continue
		var sentence:=str(row[1]).strip_edges()
		if sentence=="" or "你阵亡" in sentence or "HP 过低" in sentence or "生命垂危" in sentence or "你死了" in sentence:continue
		results.push_front(sentence)
		if results.size()>=2:break
	if results.is_empty() and moment>0:
		var prior:Dictionary=page.tape[moment-1]
		var gap:=int(snapshot.turn)-int(prior.turn)
		if prior.at!=snapshot.at:results.append("进入另一层。")
		elif int(prior.x)!=int(snapshot.x) or int(prior.y)!=int(snapshot.y):results.append("移动了位置。")
		else:results.append("留在原地。")
		if gap>1:results.append("距上一条记录 %d 回合。" % gap)
	elif results.is_empty():results.append("此时的可见范围")
	while results.size()<2:results.append("")
	return results

func _last_blow(i:int)->bool:
	return page.exit=="dead" and i==page.tape.size()-1 and int(page.tape[i].hp)<=0

func _step_face(o:Button,i:int)->void:
	if page.is_empty() or i>=page.tape.size():return
	var f:Dictionary=page.tape[i]
	var r:=Rect2(Vector2.ZERO,o.size).grow(-2.)
	if r.size.x<53.:return
	var chosen:=moment==i
	var col:=Art.GOLD if chosen else Color("66839b")
	var lost:=i>0 and int(f.hp)<int(page.tape[i-1].hp)
	Frame._metal(o,r,8.,Color("4b3826") if chosen else Color("1d3449"),Color("09111d"))
	Frame._border(o,r,8.,col,2.3 if chosen else 1.3)
	if chosen:Frame._star(o,Vector2(r.get_center().x,r.position.y),7.,5.,Art.GOLD)
	if i==int(_pivot.get("i",-1)):Frame._star(o,Vector2(r.get_center().x,r.position.y),7.,6.,Art.JADE)
	var label:="第%d回合"%int(f.turn)
	if int(f.turn)>99:label="T"+str(int(f.turn))
	if _last_blow(i):label="致命"
	Art.middle(o,label,Rect2(4.,10.,o.size.x-8.,32.),18,Art.GOLD if chosen else Art.MUTE,false)
	var hp:=maxi(0,int(f.hp))
	var tone:=Art.ROSE if lost or hp==0 else Art.JADE
	Art.middle(o,str(hp),Rect2(4.,41.,o.size.x-8.,36.),25,tone)
	var span:=r.size.x-22.
	o.draw_rect(Rect2(13.,83.,span,5.),Color("384960"))
	if hp>0:o.draw_rect(Rect2(13.,83.,span*clampf(float(hp)/maxf(1.,float(f.max)),.0,1.),5.),tone)
