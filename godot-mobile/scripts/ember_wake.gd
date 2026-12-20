extends MeshInstance3D
## Brief, noninteractive memorial, assembled from curved feather vanes and ash.
## No queries on undiscovered cells and no persistence outside the journal.
const GOLD:=Color(1.,.52,.073)
const FLAME:=Color(1.,.135,.015)
const EFFECT=preload("res://shaders/ash_feather.gdshader")
var _mat:ShaderMaterial
var _at:=Vector2i.ZERO
var _age:=0.
var _started:=-1
var _waiting:=false

func _init()->void:
	name="FeatherInlay"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()
	_mat=ShaderMaterial.new()
	_mat.shader=EFFECT
	_mat.render_priority=2
	material_override=_mat
	mesh=_shape()
	extra_cull_margin=1.1

static func _point(st:SurfaceTool,p:Vector3,c:Color,u:float,v:float,tag:Vector2)->void:
	st.set_color(c)
	st.set_uv(Vector2(u,v))
	st.set_uv2(tag)
	st.add_vertex(p)

static func _plume(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,width:float,seed:float,light:float)->void:
	var left:=Vector3.ZERO
	var right:=Vector3.ZERO
	var prev:=Color.WHITE
	var tag:=Vector2(0.,seed)
	for i in 12:
		var t:=float(i)/11.
		var z:=a.lerp(b,t).lerp(b.lerp(c,t),t)
		var axis:=(b-a).lerp(c-b,t)
		var edge:=axis.cross(Vector3(.0,.795,.627)).normalized()
		var scale:=width*pow(maxf(.0,sin(t*PI)),.72)*(1.19-.42*t)
		var u:=z-edge*scale
		var v:=z+edge*scale
		var ink:=GOLD.lerp(FLAME,t*.87)
		ink.a=light
		if i>0:
			var old_t:=float(i-1)/11.
			_point(st,left,prev,old_t,0.,tag)
			_point(st,right,prev,old_t,1.,tag)
			_point(st,u,ink,t,0.,tag)
			_point(st,u,ink,t,0.,tag)
			_point(st,right,prev,old_t,1.,tag)
			_point(st,v,ink,t,1.,tag)
		left=u
		right=v
		prev=ink

static func _shape()->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side:float in [-1.,1.]:
		var root:=Vector3(.038*side,.184,.47)
		for i in 6:
			var k:=float(i)/5.
			var a:=root.lerp(Vector3(.285*side,.66,.235),k)
			var b:=Vector3((.47+k*.448)*side,.16+.55*k,.63-k*.40)
			var end:=Vector3((.732+.60*k+.135*sin(k*2.9))*side,.39+1.65*k,.45-k*.71)
			_plume(st,a,b,end,.035+.018*k,k,.84)
			_plume(st,a,b,end,.114,k,.097)
		_plume(st,root,Vector3(1.06*side,.05,.88),Vector3(1.25*side,.99,-.12),.023,.0,.77)
		_plume(st,Vector3(.83*side,.04,-.21),Vector3(.73*side,.07,-.79),Vector3(.09*side,.056,-.76),.021,.0,.79)
		_plume(st,Vector3(.032*side,.04,.65),Vector3(.29*side,.06,.25),Vector3(.025*side,.05,-.62),.063,.77,.87)
		_plume(st,Vector3(.005*side,.045,.48),Vector3(.022*side,.053,.8),Vector3(.16*side,.05,.96),.046,.56,.93)
		for i in 12:
			var n:=float(i)+(3.1 if side>0 else .0)
			var tag:=Vector2(1.,fposmod(n*.621,1.))
			var at:=Vector3((.81+sin(n*4.53)*.269)*side,.1+tag.y*.97,cos(n*7.2)*.59)
			var axis:=Vector3.RIGHT*.021
			var colour:=FLAME.lerp(GOLD,tag.y)
			for j in 2:
				_point(st,at-axis,colour,.0,0.,tag)
				_point(st,at+axis,colour,1.,1.,tag)
				_point(st,at+Vector3.UP*(.072 if j==0 else -.047),colour,.5,.5,tag)
	return st.commit()

func clear()->void:
	hide()
	_waiting=false
	_age=0.
	_started=-1

func arm(at:Vector2i)->void:
	if _waiting or _started>=0:return
	_waiting=true
	_at=at

func observing()->bool:
	return _waiting or _started>=0

static func eligible(cell:Dictionary)->bool:
	return int(cell.get("hv",0))==2 and cell.get("hf")=="floor" and not cell.get("hi") is Dictionary and not cell.get("hm") is Dictionary

func tick(game:Node,dt:float)->void:
	var w:Node=game._world
	var j=game._journal
	if not game._in_game or game._returning_to_lobby or game._is_dead or not j.active() or not j.run.has("echo"):
		clear()
		return
	var memory:Dictionary=j.run.echo
	var place:=str(game._p_state.branch_code)+str(int(game._p_state.depth))
	if memory.at!=place or not eligible(w.cells.get(_at,{})):
		clear()
		return
	if w.hero_dead or w.is_first_person() or not game._play_hud.visible or game._scenic.visible or game._menu_overlay.visible or game._input_mode!=1:
		hide()
		return
	if _waiting:
		var pos:Vector3=w.grid_to_world(_at.x,_at.y)
		var eye:Camera3D=w._cam
		if w._hero_world_pos.distance_squared_to(pos)>16. or eye.is_position_behind(pos):return
		var clip:=Rect2(Vector2.ZERO,w.get_viewport().get_visible_rect().size).grow(-41.)
		if not clip.has_point(eye.unproject_position(pos)):return
		position=pos
		var front:=eye.global_basis.z
		rotation.y=atan2(front.x,front.z)
		_started=int(j.run.turn)
		_waiting=false
		memory.seen=true
		var line:="上次，你在这里走到了第 %d 回合。"%int(memory.turn)
		j.on_line(line,_started,11)
		game._append_log_line("[color=#fac384]"+line+"[/color]")
		game._refresh_log_view()
	var quiet:bool=w.reduced_motion
	_age+=minf(dt,.09)
	if int(j.run.turn)-_started>=3 or int(j.run.get("rematch_turn",-1))>=0:_age=maxf(_age,3.8)
	if _age>4.6:
		clear()
		return
	show()
	_mat.set_shader_parameter("life",_age)
	_mat.set_shader_parameter("motion",0. if quiet else 1.)
	_mat.set_shader_parameter("gain",(.57 if quiet else .85)*smoothstep(0.,.28,_age)*(1.-smoothstep(3.73,4.6,_age)))
