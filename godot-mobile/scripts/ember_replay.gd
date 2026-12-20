extends Control
## Enlarged read-only record. The compact panel owns the selected snapshot,
## playback clock and archive, so both views always return to the same turn.
const Art=preload("res://scripts/ember_art.gd")
const Board=preload("res://scripts/ember_board.gd")
const Journal=preload("res://scripts/ember_journal.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Brass=preload("res://assets/ember/astrolabe.png")
const SIDE:=594.
const INSET:=46.
const HEIGHT:=794.
var host:Control
var _mat:Rect2
var field:Control
var plate:Control
var graph:Control
var close_button:Button
var toggle:Button
var previous:Button
var following:Button
var lookup:Button
var _finger:=-2
var _drag:=-2
var _source:=Vector2.ZERO
var _origin:=-1
var _gazed:=-1
var _cancelled:=false
var _known:=-1
var _intro:Tween

func setup(echo:Control)->void:
	host=echo
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	field=Control.new()
	add_child(field)
	field.mouse_filter=MOUSE_FILTER_STOP
	field.gui_input.connect(_field_input)
	plate=Control.new()
	add_child(plate)
	plate.draw.connect(_info)
	plate.mouse_filter=MOUSE_FILTER_IGNORE
	graph=Control.new()
	plate.add_child(graph)
	graph.mouse_filter=MOUSE_FILTER_STOP
	graph.draw.connect(_curve)
	graph.gui_input.connect(_seek)
	close_button=Art.action(plate,"返回",dismiss,"",false,26)
	previous=Art.action(plate,"上一步",_move.bind(-1),"",false,25)
	following=Art.action(plate,"下一步",_move.bind(1),"",false,25)
	toggle=Art.action(plate,"播放",_toggle,"",true,26)
	lookup=Art.blank(plate,"查图鉴",_learn)
	lookup.draw.connect(_paint_enemy)
	resized.connect(_layout)
	_layout()

func _layout()->void:
	if not is_instance_valid(lookup):return
	var span:=clampf(size.x-80.,1510.,1720.)
	var x:=roundf((size.x-span)*.5)
	var w:=span-843.
	var y:=roundf((size.y-HEIGHT)*.5)
	_mat=Rect2(x,(size.y-850.)*.5,813.,850.)
	Art.pos(field,x+109.5,_mat.position.y+115.,SIDE,SIDE)
	Art.pos(plate,x+843.,y,w,HEIGHT)
	Art.pos(close_button,w-INSET-153.,33.,153.,72.)
	Art.pos(graph,INSET,188.,w-INSET*2.,212.)
	Art.pos(lookup,INSET,557.,w-INSET*2.,100.)
	var part:=roundf((w-INSET*2.-34.)*.294)
	Art.pos(previous,INSET,681.,part,78.)
	Art.pos(following,w-INSET-part,681.,part,78.)
	Art.pos(toggle,INSET+part+17.,681.,w-INSET*2.-part*2.-34.,78.)
	redraw()

func open(play:=false)->void:
	if host._locked or host.page.is_empty() or host.page.tape.is_empty() or host._detail:return
	_clear_gesture()
	host._stage.hide()
	host._scene.hide()
	host._flames.hide()
	show()
	host._playing=false
	if play and host.page.tape.size()>1:host._toggle_play()
	else:host._refresh()
	modulate.a=1.
	if not host.game._world.reduced_motion:
		if _intro and _intro.is_valid():_intro.kill()
		modulate.a=.3
		_intro=create_tween()
		_intro.tween_property(self,"modulate:a",1.,.14)

func reset()->void:
	if _intro and _intro.is_valid():_intro.kill()
	_clear_gesture()
	hide()
	host._stage.show()
	host._scene.show()
	host._flames.show()
	_known=-1

func dismiss()->void:
	if not visible:return
	reset()
	host._playing=false
	host._refresh()

func suspend()->void:
	_clear_gesture()
	if not visible or host._locked:return
	host._playing=false
	host._refresh()

func _clear_gesture()->void:
	_finger=-2
	_drag=-2
	_cancelled=false
	_origin=-1
	_gazed=-1

func _toggle()->void:
	if _finger!=-2 or _drag!=-2:return
	host._toggle_play()

func _move(n:int)->void:
	if _finger!=-2 or _drag!=-2:return
	host._select(host.moment+n)

func _learn()->void:
	if _finger!=-2 or _drag!=-2 or _known<0 or not visible:return
	_index(_known)

func _index(i:int)->void:
	_clear_gesture()
	if i<0 or not host.game._journal.book.has(str(i)):return
	host._playing=false
	host._refresh()
	host.game._open_codex(str(host.page.uid),i)

func key(event:InputEventKey)->void:
	if not event.pressed or event.echo:return
	match event.keycode:
		KEY_ESCAPE,KEY_BACKSPACE:dismiss()
		KEY_LEFT:_move(-1)
		KEY_RIGHT:_move(1)
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:_toggle()

func _seek(e:InputEvent)->void:
	if not visible or _finger!=-2 or host._locked:return
	if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		var id:=int(e.index) if e is InputEventScreenTouch else -1
		if e.pressed:
			if _drag!=-2:return
			_drag=id
			_track(e.position.x)
		elif id==_drag:
			if not e.canceled:_track(e.position.x)
			_drag=-2
	elif _drag!=-2 and ((e is InputEventScreenDrag and e.index==_drag) or (_drag==-1 and e is InputEventMouseMotion)):
		_track(e.position.x)

func _track(x:float)->void:
	var last:=int(host.page.tape.size())-1
	var t:=clampf((x-44.)/(graph.size.x-88.),0.,1.)
	var n:=roundi(t*last)
	if host._playing or n!=host.moment:host._select(n)

func _field_input(e:InputEvent)->void:
	if not visible or _drag!=-2 or host._locked:return
	if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		var id:=int(e.index) if e is InputEventScreenTouch else -1
		if e.pressed:
			if _finger!=-2:return
			_finger=id
			_source=e.position
			_origin=int(host.moment)
			_gazed=host._foe_here(e.position*host.BOARD/SIDE)
			_cancelled=false
			if host._playing:host._select(_origin)
		elif id==_finger:
			var tap:bool=not e.canceled and not _cancelled and _origin==host.moment and e.position.distance_to(_source)<26.
			var at:=int(host._foe_here(e.position*host.BOARD/SIDE))
			if tap and at>=0 and at==_gazed:_index(at)
			_clear_gesture()
	elif _finger!=-2 and ((e is InputEventScreenDrag and e.index==_finger) or (_finger==-1 and e is InputEventMouseMotion)):
		var amount:Vector2=e.position-_source
		if amount.length()>24.:_cancelled=true
		if absf(amount.x)>absf(amount.y)*1.27:
			var next:=clampi(_origin-roundi(amount.x/113.),0,host.page.tape.size()-1)
			if next!=host.moment:host._select(next)

func redraw()->void:
	if not visible or not is_instance_valid(plate) or host.page.is_empty() or host.page.tape.is_empty():return
	previous.disabled=host.moment==0
	following.disabled=host.moment==host.page.tape.size()-1
	toggle.disabled=host.page.tape.size()<2
	toggle.text="暂停" if host._playing else ("重新播放" if following.disabled else "播放")
	_known=host.current_foe()
	lookup.disabled=_known<0
	for n in [plate,graph,previous,following,toggle,lookup,self]:n.queue_redraw()

func _draw()->void:
	if not visible or host.page.is_empty() or host.page.tape.is_empty():return
	draw_rect(Rect2(Vector2.ZERO,size),Color("040914"))
	Art.gradient(self,Rect2(Vector2.ZERO,size),Color("0a1428"),Color("030710"))
	draw_texture_rect(Brass,_mat,false,Color(.94,.94,.99))
	Board.paint(self,host.page,host.moment,field.position,SIDE,host.game._journal.book)

func _info()->void:
	if not visible or host.page.is_empty() or host.page.tape.is_empty():return
	var seq:Array=host.page.tape
	var i:=int(host.moment)
	var f:Dictionary=seq[i]
	var w:=plate.size.x
	var room:=w-INSET*2.
	var focus:=int(host._pivot.get("i",-1))==i
	var dead:=bool(host._last_blow(i))
	var head:="第 %d 回合" % int(f.turn)
	if dead:head+="   ·   致命一击"
	elif focus:head+="   ·   转折"
	Art.panel(plate,Rect2(Vector2.ZERO,plate.size))
	Art.write(plate,head,Vector2(INSET,83.),37,Art.GOLD if not dead else Art.ROSE,room-168.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.thread(plate,Vector2(INSET,116.),room)
	var color:=Art.JADE if int(f.hp)>.4*int(f.max) else Art.ROSE
	var delta:=""
	if i>0:
		var diff:=int(f.hp)-int(seq[i-1].hp)
		if diff!=0:delta="    "+Gear.signed_number(diff)
	Art.write(plate,"生命  %d / %d%s"%[int(f.hp),int(f.max),delta],Vector2(INSET,164.),30,color,room-138.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(plate,"魔力  %d"%int(f.mp),Vector2(w-INSET-150.,162.),25,Color("a6cdfb"),150.,HORIZONTAL_ALIGNMENT_RIGHT,true)
	var move:=Journal.decision(host.page,i)
	var notes:Array=host._messages(f)
	var detail:="本回合记录"
	if focus:detail=host._pivot.label
	elif dead:detail="生命耗尽" if move=="" else "最后选择   ·   "+move
	elif f.has("grip"):detail=Journal.Hold.LABELS[int(f.grip)]
	elif int(f.near)>0:detail="%d 个敌人贴身"%int(f.near)
	elif int(f.poison)==0 and int(f.hp)>0:detail="毒素威胁生命"
	elif i>0:
		var old:Dictionary=seq[i-1]
		if f.at!=old.at:detail="切换楼层"
		elif int(f.turn)>int(old.turn)+1:detail="距上次记录 %d 回合"%(int(f.turn)-int(old.turn))
	var consecutive:=Journal.waits(host.page,i)
	if not dead and consecutive>=2 and not f.has("grip"):detail="敌人贴身时，已连续等待 %d 次"%consecutive
	elif not dead and move!="":detail=move if detail=="本回合记录" else detail+"   ·   "+move
	var detail_size:=26
	while detail_size>20 and Art.Bold.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,detail_size).x>room:detail_size-=1
	Art.write(plate,detail,Vector2(INSET,446.),detail_size,Art.STRAW,room,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(plate,str(notes[0]),Vector2(INSET,492.),24,Art.PALE,room)
	Art.write(plate,str(notes[1]),Vector2(INSET,530.),24,Art.MUTE,room)

func _paint_enemy()->void:
	if not visible or host.page.is_empty() or host.page.tape.is_empty():return
	var f:Dictionary=host.page.tape[host.moment]
	var r:=Rect2(Vector2.ZERO,lookup.size).grow(-1.5)
	var warm:=Color("26364c") if lookup.button_pressed else Color("112138")
	Frame._metal(lookup,r,13.,warm,Color("08111f"))
	Frame._border(lookup,r,13.,Color(Art.JADE,.55) if _known>=0 else Color("3c4f66"),1.5)
	var count:=0
	var others:Dictionary={}
	for foe in f.foes:
		if absf(foe[0])>4. or absf(foe[1])>4.:continue
		count+=1
		others[foe[2]]=true
	if _known<0:
		var text:="此处没有可见敌人" if not count else "可见敌人    "+"、".join(others.keys())
		Art.middle(lookup,text,r.grow(-16.),24,Art.MUTE,false)
		return
	var box:=Rect2(13.,11.,78.,78.)
	Journal.Index.paint(lookup,_known,box,1.07)
	lookup.draw_rect(box,Art.GOLD,false,1.9)
	var title:String=Journal.Index.NAMES[_known]
	var head:="查看"+title+"图鉴"
	var note:="轻触棋盘上的敌人可查图鉴"
	if count>0:note="盘内 %d 个敌人   ·   %d 个贴身"%[count,int(f.near)]
	Art.write(lookup,head,Vector2(112.,42.),25,Art.JADE,r.size.x-176.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(lookup,note,Vector2(112.,79.),21,Art.PALE,r.size.x-176.)
	var point:=r.get_center()+Vector2(r.size.x*.5-34.,0.)
	for dy in [-1.,1.]:lookup.draw_line(point,point+Vector2(-13.,dy*12.),Art.JADE,3.5,true)

func _curve()->void:
	if not visible or host.page.is_empty() or host.page.tape.is_empty():return
	var seq:Array=host.page.tape
	var w:=graph.size.x
	var focus:=int(host.moment)
	var top:=1.
	for f in seq:top=maxf(float(f.max),top)
	var r:=Rect2(Vector2.ZERO,graph.size)
	Frame._metal(graph,r,11.,Color("050e19"),Color("101e31"))
	Frame._border(graph,r,11.,Color("32475f"),1.4)
	Art.write(graph,"生命变化",Vector2(19.,33.),22,Art.PALE,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(graph,"轻触或拖动回看",Vector2(w-274.,33.),20,Art.MUTE,253.,HORIZONTAL_ALIGNMENT_RIGHT)
	for y in [74.,110.,146.]:
		graph.draw_line(Vector2(25.,y),Vector2(w-25.,y),Color("304358"),1.1,false)
	var points:=PackedVector2Array()
	for n in seq.size():
		var x:=44.+(w-88.)*n/maxi(1,seq.size()-1) if seq.size()>1 else w*.5
		var y:=147.-clampf(float(seq[n].hp)/top,0.,1.)*78.
		points.append(Vector2(x,y))
	var tint:=Art.JADE
	for n in range(1,points.size()):
		var a:=points[n-1]
		var b:=points[n]
		var stroke:=Art.ROSE if b.y>a.y else tint
		if a.y<160. or b.y<160.:
			graph.draw_polygon(PackedVector2Array([a,b,Vector2(b.x,164.),Vector2(a.x,164.)]),
				PackedColorArray([Color(stroke,.24),Color(stroke,.24),Color(stroke,0.),Color(stroke,0.)]))
		graph.draw_line(a,b,stroke,4.1,true)
	for n in points.size():
		var p:=points[n]
		var chosen:=n==focus
		var col:=Art.GOLD if chosen else (Art.ROSE if n>0 and p.y>points[n-1].y else Art.JADE)
		if chosen:
			graph.draw_line(Vector2(p.x,49.),Vector2(p.x,164.),Color(Art.GOLD,.69),1.65,true)
			Art.Brush.glow(graph,p,23.,Color(Art.GOLD,.28))
			graph.draw_arc(p,14.,0,TAU,42,col,2.,true)
		Art.Brush.dot(graph,p,10. if chosen else 7.,Art.INK)
		Art.Brush.dot(graph,p,7.5 if chosen else 5.5,col)
		var text:="致命" if host._last_blow(n) else str(int(seq[n].turn))
		var space:=minf(85.,(w-88.)/maxi(1,seq.size()-1)-2.)
		Art.middle(graph,text,Rect2(p.x-space*.5,166.,space,39.),21 if text.length()<5 else 16,col if chosen else Art.MUTE,chosen)
