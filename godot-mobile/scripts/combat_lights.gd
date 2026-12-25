extends RefCounted
## Time is local to the render pass. Each record is a visual response to
## one settled DCSS outcome. No timers or awaits on the command path.
const RINGS:=preload("res://shaders/strike_rings.gdshader")
const DUST:=preload("res://shaders/strike_motes.gdshader")
const ROCK:=Color("d2c39c")
const STEEL:=Color("78d9ff")
const EDGE:=Color("ffad44")
const MAX_DUST:=160
const MAX_ARCS:=28
var w:Node3D
var _arcs:Array[Dictionary]=[]
var _flecks:Array[Dictionary]=[]
var _rings:MultiMeshInstance3D
var _dust:MultiMeshInstance3D
var _rng:=RandomNumberGenerator.new()
var _primer:=0

func setup(game:Node3D)->void:
	w=game
	_rng.seed=2164267
	_rings=_batch("Contact",RINGS,MAX_ARCS)
	_dust=_batch("HotMetal",DUST,MAX_DUST)

func _batch(id:String,shader:Shader,count:int)->MultiMeshInstance3D:
	var node:=MultiMeshInstance3D.new()
	node.name=id
	var mesh:=MultiMesh.new()
	mesh.transform_format=MultiMesh.TRANSFORM_3D
	mesh.use_custom_data=true
	mesh.use_colors=true
	mesh.mesh=QuadMesh.new()
	mesh.instance_count=count
	mesh.visible_instance_count=0
	node.multimesh=mesh
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=4
	node.material_override=mat
	node.hide()
	w.add_child(node)
	return node

func reset()->void:
	if _primer==1:_primer=0
	_arcs.clear()
	_flecks.clear()
	if is_instance_valid(_rings):_rings.hide()
	if is_instance_valid(_dust):_dust.hide()

func _arc(at:Vector3,kind:int,color:Color,size:float,life:float,ground:=false,intensity:=.91,rot:=.0)->void:
	if _arcs.size()>=MAX_ARCS:_arcs.pop_front()
	if w.reduced_motion:
		size*=.72
		intensity*=.55
	if w.is_first_person():
		size*=.72
		intensity*=.76
	_arcs.append({"p":at,"t":.0,"life":life,"kind":kind,"color":color,"size":size,"ground":ground,
		"power":intensity,"rot":rot,"seed":_rng.randf()})

func _add(p:Vector3,vel:Vector3,col:Color,life:float,r:float,gravity:float,burn:float,shape:=false)->void:
	if _flecks.size()>=MAX_DUST:return
	_flecks.append({"p":p,"v":vel,"t":0.,"tint":col,"max":life,"size":r,"g":gravity,"alpha":burn,"shape":shape})

func sparks(at:Vector3,dir:Vector3,total:int,tint:Color)->void:
	if w.reduced_motion:total=mini(5,total)
	for i in mini(total,MAX_DUST-_flecks.size()):
		var a:=_rng.randf()*TAU
		var speed:=_rng.randf_range(1.92,4.89)
		var velocity:=Vector3(cos(a)*speed,_rng.randf_range(.67,3.48),sin(a)*speed)+dir*_rng.randf_range(.77,2.35)
		var color:=tint.lerp(Color("fff1d9"),_rng.randf()*.219)
		_add(at+velocity*.012,velocity,color,_rng.randf_range(.21,.415),_rng.randf_range(.018,.049),10.,.925)

func impact(at:Vector3,dir:Vector3,col:Color,heavy:bool,plant:=false)->void:
	if plant:
		for i in (3 if w.reduced_motion else 8):
			var v:=dir*_rng.randf_range(.34,1.9)+Vector3(_rng.randf_range(-1.3,1.3),_rng.randf_range(.89,2.56),_rng.randf_range(-1.43,1.43))
			_add(at,v,Color("81c432").lerp(Color("e0ff96"),_rng.randf()*.63),.58,.043,6.4,.75,true)
		return
	_arc(at,1 if heavy else 0,col,1.78 if heavy else 1.24,.307 if heavy else .237,false,.947)
	if heavy and not w.reduced_motion:
		_arc(Vector3(at.x,.051,at.z),4,col,2.07,.4,true,.65)

func _cam_dir_angle(dir:Vector3)->float:
	if not is_instance_valid(w._cam):return 0.0
	var b:Basis=w._cam.global_basis
	var sx:=dir.dot(b.x)
	var sy:=dir.dot(b.y)
	if sx*sx+sy*sy<.0004:return 0.0
	return atan2(sy,sx)

func attack_vfx(style:String,at:Vector3,dir:Vector3,col:Color,heavy:bool,from_pos:Vector3=Vector3.ZERO)->void:
	# 10 unmistakable visual combat signatures routed through the single batched
	# strike_rings MultiMesh (slots 20..29) + tailored particle bursts.
	var dflat:=Vector3(dir.x,0.,dir.z)
	if dflat.length_squared()<.001:dflat=Vector3.FORWARD
	else:dflat=dflat.normalized()
	var sc:=1.24 if heavy else 1.0
	var ground_p:=Vector3(at.x,.056,at.z)
	var yaw_g:=-atan2(dflat.z,dflat.x)
	match style:
		"claw_rend":
			var tilt:=-.48 if (_rng.randi()&1)==0 else .48
			_arc(at,20,col,1.58*sc,.31,false,.98,tilt)
			if heavy:_arc(at+Vector3.UP*.06,20,col.lightened(.25),1.38*sc,.27,false,.88,-tilt)
			sparks(at,dflat,14 if heavy else 8,col)
		"fang_bite","pounce_bite","cobra_strike","swoop_bite","spider_lunge":
			_arc(at,21,col,1.46*sc,.34,false,.98,_rng.randf_range(-.14,.14))
			if not w.reduced_motion:
				for i in (12 if heavy else 7):
					var a:=_rng.randf()*TAU
					var vel:=Vector3(cos(a)*1.4,_rng.randf_range(.7,2.4),sin(a)*1.4)+dflat*1.1
					_add(at,vel,col.lerp(Color("c9ff66"),.35),.36,.038,7.2,.86,true)
		"pierce_thrust","spear_stab":
			var ang:=_cam_dir_angle(dflat)
			_arc(at,22,col,1.86*sc,.26,false,1.0,ang)
			if not w.reduced_motion:
				for i in (14 if heavy else 9):
					var spread:=Vector3(_rng.randf_range(-.55,.55),_rng.randf_range(-.35,.65),_rng.randf_range(-.55,.55))
					var vel:=dflat*_rng.randf_range(3.2,6.4)+spread
					_add(at-dflat*.18,vel,col.lerp(Color.WHITE,.38),.28,.026,4.2,.94)
		"heavy_slam","heavy_quake":
			_arc(ground_p,23,col,2.68*sc,.48,true,.96,_rng.randf()*TAU)
			_arc(at,1,col,1.72*sc,.30,false,.90)
			if not w.reduced_motion:
				for i in (18 if heavy else 12):
					var a:=TAU*float(i)/16.+_rng.randf()*.25
					var vel:=Vector3(cos(a)*2.2,_rng.randf_range(2.0,4.6),sin(a)*2.2)
					_add(ground_p+Vector3(cos(a),0.,sin(a))*.25,vel,ROCK.lerp(col,.48),.54,.052,11.5,.92,true)
		"axe_cleave":
			var ang:=_cam_dir_angle(dflat)+(-.42 if heavy else -.26)
			_arc(at,24,col,1.98*sc,.31,false,1.0,ang)
			if heavy and not w.reduced_motion:
				_arc(ground_p,4,col,2.10,.36,true,.62)
			sparks(at,dflat,20 if heavy else 12,col)
		"acid_splash","slug_spit":
			_arc(at,25,col,1.62*sc,.38,false,.96,_rng.randf()*TAU)
			_arc(ground_p,25,col,1.88*sc,.46,true,.74,_rng.randf()*TAU)
			if not w.reduced_motion:
				for i in (16 if heavy else 10):
					var a:=_rng.randf()*TAU
					var vel:=Vector3(cos(a)*1.9,_rng.randf_range(1.2,3.4),sin(a)*1.9)
					_add(at,vel,col.lerp(Color("d6ff70"),_rng.randf()*.55),.48,.048,6.8,.88,true)
		"ghost_chill":
			_arc(at,26,col,1.72*sc,.40,false,.98,_rng.randf()*TAU)
			_arc(ground_p,26,col,1.95*sc,.44,true,.58,_rng.randf()*TAU)
			if not w.reduced_motion:
				for i in (14 if heavy else 9):
					var a:=TAU*float(i)/12.
					var vel:=Vector3(cos(a)*1.5,_rng.randf_range(1.0,2.9),sin(a)*1.5)
					_add(at,vel,col.lerp(Color("e8fbff"),.55),.52,.042,2.2,.86,true)
		"arcane_vortex","spell_bolt":
			_arc(at,27,col,1.78*sc,.42,false,1.0,_rng.randf()*TAU)
			_arc(ground_p,27,col,2.15*sc,.48,true,.66,_rng.randf()*TAU)
			if not w.reduced_motion:
				for i in (16 if heavy else 10):
					var a:=TAU*float(i)/14.
					var n:=Vector3(cos(a),0.,sin(a))
					var vel:=n.cross(Vector3.UP)*2.1+Vector3.UP*_rng.randf_range(1.2,3.1)+n*.6
					_add(at+n*.22,vel,col.lerp(Color("fff0ff"),.42),.48,.038,1.8,.90,true)
		"palm_impact","unarmed":
			_arc(at,28,col,1.52*sc,.30,false,.98,_rng.randf()*TAU)
			if not w.reduced_motion:
				for i in (10 if heavy else 6):
					var a:=TAU*float(i)/8.
					var vel:=Vector3(cos(a)*2.4,_rng.randf_range(.3,1.4),sin(a)*2.4)+dflat*1.6
					_add(at,vel,col.lerp(Color.WHITE,.62),.26,.032,3.4,.82,true)
		"breath_cone":
			var origin:=from_pos if from_pos.length_squared()>.01 else (at-dflat*1.35)
			var mid:=origin.lerp(at,.56)
			_arc(Vector3(mid.x,maxf(.52,at.y*.72),mid.z),29,col,2.58*sc,.44,true,.96,yaw_g)
			_arc(at,29,col.lightened(.18),1.92*sc,.34,false,.92,_cam_dir_angle(dflat))
			if not w.reduced_motion:
				for i in (22 if heavy else 14):
					var spread:=Vector3(_rng.randf_range(-1.2,1.2),_rng.randf_range(.2,1.8),_rng.randf_range(-1.2,1.2))
					var vel:=dflat*_rng.randf_range(2.8,5.8)+spread
					_add(origin+Vector3.UP*.85,vel,col.lerp(Color("fff3cc"),_rng.randf()*.45),.42,.054,1.6,.90,true)
		_:
			impact(at,dflat,col,heavy)

func parry(at:Vector3,hero:bool)->void:
	if hero and is_instance_valid(w._hero_shield_node) and w._hero_shield_node.is_visible_in_tree() and not w.is_first_person():
		var shield:Vector3=w._hero_shield_node.global_position
		if shield.distance_squared_to(at)<1.49:at=shield.lerp(at,.52)
	at+=w._cam.global_basis.z*.196
	_arc(at,2,STEEL,1.45,.378)
	sparks(at,Vector3.UP,16,Color("8cd8ff"))

func evade(at:Vector3,hero:bool)->void:
	var loc:=at+Vector3.UP*(.84 if hero else .61)
	_arc(loc,3,Color("9ac3df"),1.67,.28,false,.68,-.58 if hero else .736)

func finish(at:Vector3,large:bool,plant:bool)->void:
	if plant:
		impact(at+Vector3.UP*.33,Vector3.UP,Color("6bca54"),false,true)
		return
	var col:=Color("ffb25c") if large else Color("ffc368")
	var p:=Vector3(at.x,maxf(.052,at.y+.039),at.z)
	_arc(p,4,col,2.63 if large else 1.91,.585,true,.829)
	if w.reduced_motion:return
	for i in (21 if large else 12):
		var angle:=i*2.4
		var d:=Vector3(cos(angle),0.,sin(angle))
		var speed:=_rng.randf_range(.21,.81)
		var drop:=col.lerp(Color("fff0c9"),_rng.randf()*.731)
		_add(p+d*.2+Vector3.UP*.11,d*speed+Vector3.UP*_rng.randf_range(.83,2.4),drop,_rng.randf_range(.396,.922),.036,1.89,.824,true)

# A confirmed level, rematch or gear change. One draw batch with the
# existing depth-tested contact marks. Motion reduction suppresses this.
func award(event:String,slot:String)->void:
	if not w._hero_initialized or w.is_first_person() or w.reduced_motion or not w.is_visible_in_tree():return
	var p:Vector3=w._hero_world_pos
	if event=="wear":
		var socket:Node3D=w._hero_axe_node if slot=="WEAPON" else (w._hero_shield_node if slot=="SHIELD" else null)
		var center:=p+Vector3.UP*1.24
		if is_instance_valid(socket) and socket.is_visible_in_tree() and socket.global_position.distance_squared_to(center)<2.45:
			center=socket.global_position+Vector3.UP*.13
		center+=w._cam.global_basis.z*.29
		_arc(center,19,Color("83ffee"),1.28,.58,false,.84,-.22)
		for i in 9:
			var normal:=Vector3(cos(float(i)*2.4),0.,sin(float(i)*2.4))
			_add(center+normal*.13,normal*.81+Vector3.UP*_rng.randf_range(.82,1.96),Color("b7fff4"),.53,.037,.86,.75,true)
		return
	var large:=event=="level"
	var col:=Color("ffd45c") if large else Color("61e8dc")
	p.y+=.075
	_arc(p,18,col,3.23 if large else 2.58,1.32 if large else .91,true,.936,.0)
	var total:=28 if large else 14
	for i in total:
		var angle:=TAU*i/total
		var n:=Vector3(cos(angle),0.,sin(angle))
		var rot:=n.cross(Vector3.UP)
		var speed:=_rng.randf_range(2.7,5.6) if large else _rng.randf_range(1.6,3.8)
		var color:=col.lerp(Color("fff8db"),_rng.randf()*.64)
		var vel:=rot*.71+Vector3.UP*speed-n*.54
		_add(p+n*_rng.randf_range(.72,1.28),vel,color,_rng.randf_range(.58,1.29),_rng.randf_range(.032,.057),.48,.955,true)

func cast(at:Vector3,elem:int,col:Color)->void:
	var p:=at+Vector3.UP*.076
	var school:=clampi(elem,0,5)
	_arc(p,5+school,col,2.49,.64,true,.917)
	if w.reduced_motion:return
	for i in 14:
		var a:=TAU*i/14.
		var n:=Vector3(cos(a),0.,sin(a))
		var drift:=n.cross(Vector3.UP)
		var v:=Vector3.UP*_rng.randf_range(1.66,3.16)-n*1.04+drift*.666
		_add(p+n*.928,v,col,_rng.randf_range(.33,.61),.034,1.5,.834,true)

func streak(at:Vector3,direction:Vector3,school:int,tint:Color)->void:
	if w.reduced_motion:return
	var u:=direction.cross(Vector3.UP)
	if u.length_squared()<.0001:u=Vector3.RIGHT
	else:u=u.normalized()
	var angle:=_rng.randf()*TAU
	var outward:=u*sin(angle)+Vector3.UP*cos(angle)
	var rise:=Vector3.UP*(1.46 if school==1 else .37)
	_add(at+outward*.071,outward*.69-direction*.615+rise,tint,.197,.037,.71,.638,school==2)

func spell(at:Vector3,school:int,tint:Color)->void:
	var elem:=clampi(school,0,5)
	_arc(at,11+elem,tint,2.213,.405)
	if w.reduced_motion:return
	if elem==1:
		for i in 6:
			var angle:=i*2.4
			var plume:=Vector3(cos(angle),.26,sin(angle))*.42
			_arc(at+plume,17,tint,1.15,.425,false,.83,.31*cos(angle))
	for i in (18 if elem!=3 else 12):
		var a:=TAU*i/18.+_rng.randf()*.216
		var n:=Vector3(cos(a),0.,sin(a))
		var v:=n*_rng.randf_range(1.13,2.38)+Vector3.UP*_rng.randf_range(.257,2.27)
		if elem==1:v.y+=1.66
		if elem==5:v.y-=.585
		var size:=.063 if elem==2 else .041
		_add(at+n*.051,v,tint.lerp(Color.WHITE,_rng.randf()*.43),_rng.randf_range(.284,.568),size,4.81 if elem==2 else 1.154,.75,elem in [0,2,3,5])

func tick(dt:float)->void:
	if _primer==0 and w._hero_initialized and w.is_visible_in_tree() and _arcs.is_empty() and _flecks.is_empty():
		# Compile both transparent pipelines while the room first loads.
		# One transparent fragment, no synthetic combat or gameplay event.
		for node:MultiMeshInstance3D in [_rings,_dust]:
			var pc:Vector3=w._cam.global_position-w._cam.global_basis.z*1.39
			node.custom_aabb=AABB(pc-Vector3.ONE,Vector3.ONE*2.)
			node.multimesh.set_instance_transform(0,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.008),pc))
			node.multimesh.set_instance_color(0,Color.BLACK)
			node.multimesh.set_instance_custom_data(0,Color(0.,0.,0.,0.))
			node.multimesh.visible_instance_count=1
			node.show()
		_primer=1
		return
	if _primer==1:
		_rings.hide()
		_dust.hide()
		_primer=2
	if _arcs.is_empty() and _flecks.is_empty():return
	var cam:Camera3D=w._cam
	var bounds:=AABB(w._hero_world_pos-Vector3(26.,5.,26.),Vector3(52.,13.,52.))
	if not _arcs.is_empty():
		var planes:MultiMesh=_rings.multimesh
		var j:=0
		for i in range(_arcs.size()-1,-1,-1):
			var m:Dictionary=_arcs[i]
			m.t+=dt
			var t:=float(m.t)/float(m.life)
			if t>=1.:
				_arcs.remove_at(i)
				continue
			var basis:=Basis(Vector3.RIGHT,-PI*.5) if m.ground else cam.global_basis
			basis=basis*Basis(Vector3.BACK,m.rot)
			var scale0:=float(m.size)*(.769+.231*smoothstep(0.,.33,t))
			var shape:=Vector3.ONE*scale0
			if m.kind==17:
				shape.x*=.55
				m.p+=Vector3.UP*(1.51*dt)
			elif m.kind==3:shape.y*=.74
			elif m.kind==2:shape.y*=1.179
			var transform:=Transform3D(basis.scaled_local(shape),m.p)
			planes.set_instance_transform(j,transform)
			planes.set_instance_color(j,m.color)
			planes.set_instance_custom_data(j,Color(float(m.kind)/32.,t,m.seed,m.power))
			j+=1
		_rings.custom_aabb=bounds
		planes.visible_instance_count=j
		_rings.visible=j>0
	if _flecks.is_empty():return
	var dots:MultiMesh=_dust.multimesh
	var n:=0
	for i in range(_flecks.size()-1,-1,-1):
		var f:Dictionary=_flecks[i]
		f.t+=dt
		var t:=float(f.t)/float(f.max)
		var p:Vector3=f.p
		if t>=1. or p.y<-.069:
			_flecks.remove_at(i)
			continue
		var velocity:Vector3=f.v
		velocity.y-=dt*float(f.g)
		velocity*=exp(-1.86*dt)
		p+=velocity*dt
		f.p=p
		f.v=velocity
		var delta:Vector3=cam.global_position-p
		var lateral:=velocity.cross(delta)
		if lateral.length_squared()<.000001:continue
		var h:=float(f.size)
		var stretch:=clampf(velocity.length()*(.087 if not f.shape else .055),.068,.431)
		var along:=velocity.normalized()
		var right:=lateral.normalized()
		var frame:=Basis(right*h,along*stretch,right.cross(along))
		dots.set_instance_transform(n,Transform3D(frame,p))
		dots.set_instance_color(n,f.tint)
		dots.set_instance_custom_data(n,Color(t,1. if f.shape else 0.,f.alpha,0.))
		n+=1
	_dust.custom_aabb=bounds
	dots.visible_instance_count=n
	_dust.visible=n>0
