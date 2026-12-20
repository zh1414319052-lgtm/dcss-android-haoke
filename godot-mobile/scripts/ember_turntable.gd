extends Control
## Touch a model on the appraisal screen to see the very same geometry
## as the dungeon. Only render the isolated texture when the pose changes.
const Gear=preload("res://scripts/ember_gear.gd")
const Case=preload("res://scripts/ember_exhibit.gd")
const Art=preload("res://scripts/ember_art.gd")
const Frame=Art.Frame
const GOLD=Art.GOLD
const JADE=Art.JADE
const VIEW:=Rect2(38.,136.,1144.,396.)
var view:SubViewport
var scene:Node3D
var surface:TextureRect
var return_key:Button
var home_key:Button
var _pivots:Array[Node3D]=[]
var _poses:Array[Vector3]=[]
var _captions:Array=[]
var _metrics:Array=[]
var _fingers:=-2
var _start:=Vector2.ZERO
var _last:=0
var offset:=Vector2.ZERO
var _goal:=Vector2.ZERO
var _drift:=Vector2.ZERO
var _quiet:=false
var _moved:=false

func prepare(parent:Control,desk:Control,current:Dictionary,other:Dictionary,data:Array,quiet:bool,on_close:Callable)->bool:
	var second:=Case.for_row(current)
	if second.is_empty():return false
	var first:=Case.for_row(other)
	var pair:=not first.is_empty()
	parent.add_child(self)
	name="Turntable"
	size=parent.size
	mouse_filter=Control.MOUSE_FILTER_STOP
	_quiet=quiet
	_metrics=data
	view=SubViewport.new()
	view.size=Vector2i(VIEW.size)
	view.own_world_3d=true
	view.transparent_bg=true
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	view.gui_disable_input=true
	add_child(view)
	scene=Node3D.new()
	view.add_child(scene)
	Case.studio(scene,2.)
	if pair:
		if not _piece(first,other,-1,"当前装备",desk):return false
	var status:="这件装备" if pair else ("已装备" if current.worn else "随身物品")
	if not _piece(second,current,1 if pair else 0,status,desk):return false
	surface=TextureRect.new()
	add_child(surface)
	surface.texture=view.get_texture()
	surface.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	surface.mouse_filter=Control.MOUSE_FILTER_IGNORE
	surface.position=VIEW.position
	surface.size=VIEW.size
	return_key=Art.action(self,"返回详情",on_close,"",true,23)
	Art.pos(return_key,970.,35.,194.,70.)
	home_key=Art.action(self,"复位",_home,"compass",false,22)
	Art.pos(home_key,799.,35.,157.,70.)
	if not quiet:offset=Vector2(-31.,-5.)
	_rotate()
	set_process(not quiet)
	queue_redraw()
	return true

func _piece(spec:Dictionary,row:Dictionary,side:int,status:String,desk:Control)->bool:
	var file:=ResourceLoader.load(str(spec.path)) as PackedScene
	if not file:return false
	var item:=file.instantiate() as Node3D
	if item==null:return false
	var mount:=Node3D.new()
	scene.add_child(mount)
	mount.position.x=side*VIEW.size.x*.5/VIEW.size.y
	mount.add_child(item)
	var sheen:=Gear.sheen(int(row.get("base",-1)),str(row.name))
	Case.dress(item,sheen)
	var dimensions:=Case.bounds(item).size
	if dimensions.is_zero_approx():return false
	var ceiling:=1.80*dimensions[dimensions.max_axis_index()]/dimensions.length()
	Case.prepare(item,minf(1.70 if side==0 else 1.63,ceiling))
	_pivots.append(mount)
	_poses.append(Case.camera_pose(spec))
	var title:=str(desk.game._localize_hero_ids(row.name))
	_captions.append([side,status,title,sheen])
	return true

func _home()->void:
	_fingers=-2
	_moved=false
	_drift=Vector2.ZERO
	_goal=Vector2.ZERO
	offset.x=wrapf(offset.x,-180.,180.)
	if _quiet:
		offset=_goal
		_rotate()
	else:set_process(true)

func _rotate()->void:
	for i in _pivots.size():
		var home:=_poses[i]
		_pivots[i].basis=Basis(Vector3.RIGHT,deg_to_rad(offset.y))*Basis(Vector3.UP,deg_to_rad(offset.x))*Basis.from_euler(home*PI/180.)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	if not RenderingServer.frame_post_draw.is_connected(_rest_frame):
		RenderingServer.frame_post_draw.connect(_rest_frame,CONNECT_ONE_SHOT)

func _rest_frame()->void:
	if is_instance_valid(view):view.render_target_update_mode=SubViewport.UPDATE_DISABLED

func _begin(number:int,p:Vector2)->void:
	if _fingers!=-2 or p.y<111. or p.y>608.:return
	_fingers=number
	_start=p
	_moved=false
	_last=Time.get_ticks_msec()
	_goal=offset
	_drift=Vector2.ZERO
	set_process(false)

func _move(number:int,p:Vector2)->void:
	if number!=_fingers:return
	var dv:=p-_start
	if not _moved and dv.length()<5.:return
	_moved=true
	_start=p
	var stamp:=Time.get_ticks_msec()
	var step:=dv*Vector2(.52,-.37)
	_drift=_drift.lerp((step*1000./maxf(stamp-_last,8.)).limit_length(560.),.48)
	_last=stamp
	_goal+=step
	_goal.y=clampf(_goal.y,-85.,85.)
	offset=_goal
	_rotate()

func _end(number:int,cancelled:bool)->void:
	if _fingers!=number:return
	_fingers=-2
	if cancelled or _quiet or not _moved or Time.get_ticks_msec()-_last>100:
		_drift=Vector2.ZERO
		return
	set_process(true)

func retire()->void:
	hide()
	set_process(false)
	if is_instance_valid(view):view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if is_instance_valid(scene):Case.release(scene)
	queue_free()

func _notification(what:int)->void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		_fingers=-2
		_drift=Vector2.ZERO
	if what==NOTIFICATION_APPLICATION_RESUMED and is_instance_valid(view):_rotate()

func _gui_input(event:InputEvent)->void:
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:_begin(event.index,event.position)
		else:_end(event.index,event.canceled)
	elif event is InputEventScreenDrag:_move(event.index,event.position)
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:_begin(-1,event.position)
		else:_end(-1,event.canceled)
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:_move(-1,event.position)
	accept_event()

func _process(dt:float)->void:
	if not is_visible_in_tree() or _fingers!=-2:return
	var dt0:=minf(dt,.06)
	if _drift.length_squared()>2.:
		_goal+=_drift*dt0
		_goal.y=clampf(_goal.y,-85.,85.)
		_drift*=exp(-8.5*dt0)
	offset=offset.lerp(_goal,1.-exp(-6.3*dt0))
	if offset.distance_squared_to(_goal)<.028 and _drift.length_squared()<=2.:
		offset=_goal
		set_process(false)
	_rotate()

func _ring(center:Vector2,c:Color,side:int,sheen:float)->void:
	var rad:=164. if side!=0 else 178.
	var rim:=Color("4c99cb") if side<0 else Color("d59849")
	if sheen>0.:
		rim=Color("229f9d")
		Art.Brush.glow(self,center,rad*.68,Color(Gear.GLEAM,.36*sheen))
		for i in 8:
			var n:=Vector2.from_angle((i+.33)*TAU/8.)
			var q:=center+n*(rad*.76+sin(i*7.)*11.)
			Frame._star(self,q,2.4 if i%2 else 4.,6. if i%2 else 9.,Color(c,.51*sheen))
	Art.Brush.glow(self,center,rad*1.17,Color(rim,.362))
	draw_arc(center,rad,0.,TAU,128,Color(c,.16),1.4,true)
	draw_arc(center,rad-7.,0.,TAU,128,Color(c,.11),1.,true)
	var ticks:=PackedVector2Array()
	for i in 48:
		var a:=float(i)*TAU/48.
		var dir:=Vector2.from_angle(a)
		var major:=i%6==0
		if major:
			draw_arc(center,rad+8.,a-.28,a+.28,32,Color(c,.35),1.5,true)
			Frame._star(self,center+dir*(rad+9.),4.,7.,Color(c,.76))
		else:
			ticks.append(center+dir*(rad-7.))
			ticks.append(center+dir*(rad-16. if i%3==0 else rad-11.))
	draw_multiline(ticks,Color(c,.32),1.51,true)
	for d in [-1.,1.]:
		var z:=center+Vector2(d*(rad+18.),0.)
		Art.gradient(self,Rect2(z if d>0. else z-Vector2(54.,0.),Vector2(55.,1.8)),Color(c,.46 if d>0. else 0.),Color(c,0. if d>0. else .46),true)
	draw_set_transform(center+Vector2(0.,rad*.86),0.,Vector2(1.,.118))
	Art.Brush.glow(self,Vector2.ZERO,107.,Color(Art.INK,.442))
	draw_set_transform(Vector2.ZERO)

func _draw()->void:
	Art.panel(self,Rect2(Vector2.ZERO,size))
	Art.write(self,"装备检视",Vector2(48,83),36,GOLD,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(self,"左右转动    ·    上下倾斜",Vector2(244.,81.),22,Art.MUTE,522.)
	Art.thread(self,Vector2(51.,112.),1095.)
	if _captions.size()>1:
		Art.gradient(self,Rect2(609.,165.,1.8,167.),Color(GOLD,.0),Color(GOLD,.36))
		Art.gradient(self,Rect2(609.,332.,1.8,167.),Color(GOLD,.36),Color(GOLD,.0))
		Frame._star(self,Vector2(610.,333.),7.,14.,GOLD)
	for piece in _captions:
		var side:=int(piece[0])
		var x:=610.+float(side)*286.
		var c:=JADE if side<0 else GOLD
		if piece[3]>0.:c=Gear.GLEAM
		_ring(Vector2(x,333.),c,side,piece[3])
		var name0:=str(piece[2])
		var width:=530. if side!=0 else 995.
		var px:=29
		while px>19 and Art.Bold.get_string_size(name0,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
		Art.middle(self,piece[1],Rect2(x-width*.5,520.,width,34.),20,c,false)
		Art.middle(self,name0,Rect2(x-width*.5,554.,width,46.),px,Art.PALE)
	draw_line(Vector2(52.,615.),Vector2(1168.,615.),Color(GOLD,.41),1.6,true)
	if _metrics.is_empty():
		Art.middle(self,"拖动实物查看细节",Rect2(54.,643.,1112.,61.),23,Art.MUTE,false)
		return
	var span:=1112./_metrics.size()
	for i in _metrics.size():
		var x:=54.+i*span
		var row:Dictionary=_metrics[i]
		if i>0:draw_line(Vector2(x,642.),Vector2(x,709.),Color(GOLD,.26),1.5,true)
		var line:=str(row.next)
		if not str(row.now).is_empty():line=str(row.now)+"    →    "+line
		var c:=JADE if row.sign>0 else (Art.ROSE if row.sign<0 else Art.PALE)
		Art.middle(self,row.label,Rect2(x,633.,span,38.),22,Art.MUTE,false)
		Art.middle(self,line,Rect2(x,674.,span,48.),28,c)
