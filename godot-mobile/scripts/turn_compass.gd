extends Control
## One tap is one vi direction. Its orientation is locked between press and
## release, even if the camera is still settling after a pinch or preset change.
signal pointed(step: Vector2i)
signal chosen(step: Vector2i)
signal cancelled
const FONT := preload("res://assets/fonts/NotoSerifSC-Bold.ttf")
const INK := Color("050d18")
const SUN := Color("f4c675")
const PALE := Color("fff1cd")
const SEA := Color("74e8ed")
const Ink=preload("res://scripts/ember_strokes.gd")
var _rim_mesh:ArrayMesh
var _sectors:ArrayMesh
var _selected:ArrayMesh
# Only the radius and colour scheme change the rim. Keep both schemes
# and a short set of sector arrangements, independent of camera rotation.
var _rims:Dictionary={}
var _arrangements:Dictionary={}
var _pressed:Dictionary={}
var _dial_radius:=-1.
var _aiming:=false
var _mask:=-1
var _lit:=-2
const NONE := -2
const STILL := -1
const DIRS := [Vector2i.RIGHT,Vector2i(1,1),Vector2i.DOWN,Vector2i(-1,1),Vector2i.LEFT,Vector2i(-1,-1),Vector2i.UP,Vector2i(1,-1)]
var finger := NONE
var sector := NONE
var angle := 0.0
var center_text := "等候"
var mark := -1
var player_state := 0
var danger_mask := 0
var risky_wait:=false
var _cancel_wait := false

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_NONE
	hidden.connect(cancel)

func sync(yaw: float, mode: int, title: String, enemies: int, risk:=false) -> void:
	if finger != NONE:
		return
	if absf(angle-yaw) > .006 or mode != player_state or center_text != title or enemies != danger_mask or risky_wait!=risk:
		angle = yaw
		player_state = mode
		center_text = title
		danger_mask = enemies
		risky_wait=risk
		queue_redraw()

func _has_point(p: Vector2) -> bool:
	return (p - size*.5).length() <= size.x*.51

func pick(p: Vector2) -> int:
	var a := p-size*.5
	var r := a.length() / size.x
	if r > .566: return NONE
	if r < .147: return STILL
	return posmod(roundi((a.angle() - angle) / (PI/4.)),8)

func _shift(p: Vector2) -> void:
	var i := pick(p)
	if i == STILL and _cancel_wait: i = NONE
	if i == sector: return
	if i >= 0: _cancel_wait = true
	sector = i
	queue_redraw()
	if i == NONE:
		cancelled.emit()
	else:
		pointed.emit(Vector2i.ZERO if i == STILL else DIRS[i])

func cancel() -> void:
	if finger != NONE:
		finger = NONE
		sector = NONE
		_cancel_wait = false
		cancelled.emit()
		queue_redraw()

func _begin(id: int, p: Vector2) -> void:
	if finger != NONE: return
	finger = id
	_shift(p)

func _end(id: int, p: Vector2, aborted: bool) -> void:
	if id != finger: return
	if not aborted: _shift(p)
	var i := sector
	cancel()
	if not aborted and i != NONE:
		chosen.emit(Vector2i.ZERO if i == STILL else DIRS[i])

# Own the pointer until release. Godot may emulate a second mouse event from a
# touch. Handling only native touches on phones avoids two turns from one tap.
func _gui_input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed: _begin(e.index,e.position)
		else: _end(e.index,e.position,e.canceled)
		accept_event()
	elif e is InputEventScreenDrag and e.index == finger:
		_shift(e.position)
		accept_event()
	elif not OS.has_feature("mobile") and e.device != InputEvent.DEVICE_ID_EMULATION:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed: _begin(-1,e.position)
			else: _end(-1,e.position,e.canceled)
			accept_event()
		elif e is InputEventMouseMotion and finger == -1:
			_shift(e.position)
			accept_event()

func _base(r:float,trim:Color)->ArrayMesh:
	var o:=Ink.new()
	var c:=Vector2.ZERO
	o.disc(c+Vector2(0.,3.),r+4.,Color(INK,.55),104)
	o.disc(c,r,Color("0b1824e8"),104)
	o.ring(c,r,Color("977347"),2.)
	o.ring(c,r-3.,Color("edca8d"),1.2)
	o.ring(c,r-9.,Color("735638"),1.4)
	o.ring(c,r*.386,Color("a58151"),1.5)
	o.disc(c,r*.351,Color("143947"),56)
	o.ring(c,r*.351,trim,2.,0.,TAU,56)
	o.ring(c,r*.314,Color(SEA,.44),1.2,0.,TAU,56)
	return o.finish()

func _needle(o:Ink,i:int,r:float,trim:Color,selected:bool)->void:
	var a:=i*PI/4.
	var n:=Vector2.from_angle(a)
	var s:=n.orthogonal()
	var threat:=(_mask & (1<<i))!=0
	var glow:=Color("ff895a") if threat else trim
	var arrow:=Color("fff4d6") if selected else (Color("ffbc88") if threat else Color("ecd6a8"))
	var bg:=Color("702920a9") if threat else Color("25394b9a")
	if selected:bg=Color("17647a") if _aiming else Color("906031")
	o.sector(Vector2.ZERO,r*.401,r-10.,a-.372,a+.372,bg,16)
	o.ring(Vector2.ZERO,r-11.,Color(glow,1. if selected or threat else .38),2.6 if selected else 1.2,a-.36,a+.36,16)
	var m:=n*(r*.644+(3. if selected else 0.))
	var tip:=m+n*16.
	var left:=m-n*9.+s*13.6
	var right:=m-n*9.-s*13.6
	o.tri(tip,left,m-n*3.,arrow)
	o.tri(tip,right,m-n*3.,glow if selected or threat else Color("b88950"))
	o.line(left,tip,Color(PALE,.95),1.25)
	o.line(tip,right,Color(PALE,.95),1.25)
	o.line(m-n*9.,m-n*14.,glow,3.1)
	if not selected:
		var edge:=Vector2.from_angle(a+PI/8.)
		o.line(edge*r*.41,edge*(r-10.),Color("988263a7"))
	o.kite(n*(r-5.5),n*4.,s*3.,glow)

func _draw()->void:
	var c:=size*.5
	var r:=c.x-5.
	if r<26.:return
	var aiming:=player_state in [2,3,4]
	var trim:=SEA if aiming else SUN
	var mask:=danger_mask if player_state==1 else 0
	var refresh:=_rim_mesh==null or _dial_radius!=r or _aiming!=aiming
	if _dial_radius!=r:
		_rims.clear()
		_arrangements.clear()
		_pressed.clear()
		_dial_radius=r
	if refresh:
		_aiming=aiming
		if not _rims.has(aiming):
			_rims[aiming]=_base(r,trim)
		_rim_mesh=_rims[aiming]
	if refresh or _mask!=mask:
		_mask=mask
		var key:=mask|(256 if aiming else 0)
		if not _arrangements.has(key):
			var o:=Ink.new()
			for i in 8:_needle(o,i,r,trim,false)
			if _arrangements.size()>=16:
				_arrangements.erase(_arrangements.keys()[0])
			_arrangements[key]=o.finish()
		_sectors=_arrangements[key]
		_lit=NONE
	# Angle uses the exact input snapshot. Active touches cannot change yaw.
	draw_mesh(_rim_mesh,null,Transform2D(0.,c))
	var compass:=Transform2D(angle,c)
	draw_mesh(_sectors,null,compass)
	if sector>=0:
		if _lit!=sector:
			var id:=sector|(8 if aiming else 0)|(16 if mask&(1<<sector) else 0)
			if not _pressed.has(id):
				var o:=Ink.new()
				_needle(o,sector,r,trim,true)
				_pressed[id]=o.finish()
			_selected=_pressed[id]
			_lit=sector
		draw_mesh(_selected,null,compass)
	elif sector==STILL:
		draw_circle(c,r*.351-1.4,Color("995323"),true,-1.,true)
	if risky_wait and player_state==1:
		draw_circle(c,r*.34,Color("a83231") if sector==STILL else Color("681e31"),true,-1.,true)
		draw_arc(c,r*.34,0.,TAU,40,Color("ff966f"),2.5,true)
	var fs:=19
	var label:=c+Vector2(-31.,(FONT.get_ascent(fs)-FONT.get_descent(fs))*.5)
	draw_string(FONT,label+Vector2(0.,2.),center_text,HORIZONTAL_ALIGNMENT_CENTER,62.,fs,INK)
	draw_string(FONT,label,center_text,HORIZONTAL_ALIGNMENT_CENTER,62.,fs,PALE)
	for t in [-1.,1.]:
		draw_line(c+Vector2(-7.,19.*t),c+Vector2(7.,19.*t),Color(trim,.77),1.5,true)
