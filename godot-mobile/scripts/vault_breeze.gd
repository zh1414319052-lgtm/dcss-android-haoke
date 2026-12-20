extends Node3D
## Petals use soft drag, gravity and a ground contact. Moths are small
## winged mesh instances tethered to already visible, flowering wall pockets.
const SURFACE=preload("res://shaders/petal_flight.gdshader")
const LIMIT:=44
const PAIRS:=6
const AMBER:=[Color("ee6e24"),Color("e6451b"),Color("ffa728"),Color("c23912"),Color("ffa85b")]
const PEARL:=[Color("ffe8ac"),Color("e5dcff"),Color("b2ceff"),Color("ffa3b9"),Color("dd76a7")]
var _rng:=RandomNumberGenerator.new()
var _leaves:MultiMeshInstance3D
var _moths:MultiMeshInstance3D
var _falling:Array[Dictionary]=[]
var _patches:Array[Vector3]=[]
var _perches:Array[Vector3]=[]
var _hero:=Vector3.ZERO
var _flight:=.0
var _shedding:=.24
var _disturb:Dictionary={}
var _world:Node3D

func setup(w:Node3D)->void:
	_world=w
	name="TheOrchard"
	_rng.seed=1703
	_leaves=_batch(false,LIMIT)
	_moths=_batch(true,PAIRS)
	reset()

func _batch(wings:bool,n:int)->MultiMeshInstance3D:
	var batch:=MultiMeshInstance3D.new()
	var m:=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_colors=true
	m.mesh=_shape(wings)
	m.instance_count=n
	m.visible_instance_count=0
	batch.multimesh=m
	var mat:=ShaderMaterial.new()
	mat.shader=SURFACE
	mat.set_shader_parameter("wing",wings)
	batch.material_override=mat
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	return batch

func _shape(wing:bool)->ArrayMesh:
	var vertices:=PackedVector3Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	for side in [-1.,1.]:
		var k:=vertices.size()
		if wing:
			for p in [Vector3(0,.002,.012),Vector3(.116,.0,.089),Vector3(.159,.0,.053),Vector3(.113,.0,-.014),Vector3(.092,.0,-.075),Vector3(.043,.0,-.093),Vector3(.004,0,-.04),Vector3(.079,.009,.018)]:
				vertices.append(Vector3(p.x*side,p.y,p.z))
			for shade in [.27,.82,.26,.42,.89,.52,.29,1.4]: colors.append(Color.WHITE*shade)
			for j in 7:indices.append_array(PackedInt32Array([k+7,k+j,k+(j+1)%7]))
		else:
			for p in [Vector3(0.,0.,-.101),Vector3(.042,.004,-.043),Vector3(.059,.005,.005),Vector3(.037,.001,.046),Vector3(0.,.014,.108),Vector3(0.,.018,-.008)]:
				vertices.append(Vector3(p.x*side,p.y,p.z))
			for shade in [.65,.84,.96,1.04,1.16,.89]:colors.append(Color.WHITE*shade)
			for j in 4:indices.append_array(PackedInt32Array([k+5,k+j,k+j+1]))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in indices:
		st.set_color(colors[idx])
		st.add_vertex(vertices[idx])
	st.generate_normals()
	return st.commit()

func reset()->void:
	_falling.clear()
	_patches.clear()
	_perches.clear()
	_disturb.clear()
	_leaves.multimesh.visible_instance_count=0
	_moths.multimesh.visible_instance_count=0

func pockets(list:Array[Vector3],grove:Dictionary,hero:Vector3)->void:
	_perches.clear()
	_patches.clear()
	_patches.assign(list)
	var active:Dictionary={}
	for g:Vector2i in grove:
		if int(_world.cells.get(g,{}).get("hv",0))==2:
			_patches.append(Vector3(float(g.x)*1.8,1.76,float(g.y)*1.8))
	_patches.sort_custom(func(a:Vector3,b:Vector3):return a.distance_squared_to(hero)<b.distance_squared_to(hero))
	var r:=AABB(hero-Vector3(16.,5.,16.),Vector3(32.,10.,32.))
	_moths.custom_aabb=r
	_leaves.custom_aabb=r
	for p in _patches:
		if p.distance_squared_to(hero)>80.:break
		if _perches.size()>=PAIRS:break
		var nearby:=false
		for other in _perches:
			if p.distance_squared_to(other)<6.25:
				nearby=true
				break
		if nearby:continue
		_perches.append(p)
		active[p]=float(_disturb.get(p,0.))
	_disturb=active

func _cast(p:Vector3,v:Vector3,light:bool,scale0:float)->void:
	if _falling.size()>=LIMIT:return
	var pal:=PEARL if light else AMBER
	var item:Dictionary={"p":p,"v":v,"theta":_rng.randf_range(-PI,PI),"spin":_rng.randf_range(-11.,11.),
		"age":.0,"life":_rng.randf_range(2.09,3.17),"rest":false,
		"color":pal[_rng.randi_range(0,pal.size()-1)],"s":scale0}
	_falling.append(item)

func kick(at:Vector2,d:Vector2,wet:bool,drop:bool)->void:
	var center:=Vector3(at.x,.065,at.y)
	for p in _perches:
		if p.distance_squared_to(center)<8.4:_disturb[p]=1.
	if drop:return
	var found:=false
	for p in _patches:
		if p.distance_squared_to(center)<10.:
			found=true
			break
	if not found and wet:return
	for j in (7 if found else 3):
		var dir:=d.rotated(_rng.randf_range(-2.6,2.6))
		var speed:=_rng.randf_range(.42,1.96)
		var p:=center+Vector3(dir.x,0.,dir.y)*_rng.randf_range(.1,.44)
		var toss:=Vector3(dir.x*speed,.71+_rng.randf()*1.16,dir.y*speed)
		_cast(p,toss,wet and j%2==0,_rng.randf_range(.47,.97))

func tick(dt:float,hero:Vector3,top:bool)->void:
	visible=not top
	if top:return
	_flight+=dt
	_hero=hero
	_shedding-=dt
	if _shedding<0. and not _patches.is_empty():
		_shedding=_rng.randf_range(.19,.48)
		var src:=_patches[_rng.randi_range(0,mini(4,_patches.size()-1))]
		if src.distance_squared_to(hero)<62.:
			_cast(src+Vector3(0.,_rng.randf_range(1.24,2.18),.0),Vector3(.472,-.038,.21),src.y<1.,_rng.randf_range(.43,.83))
	_tick_meshes(minf(dt,.07))

func _tick_meshes(dt:float)->void:
	var foliage:=_leaves.multimesh
	for i in range(_falling.size()-1,-1,-1):
		var f:=_falling[i]
		f.age+=dt
		if f.age>=f.life or _hero.distance_squared_to(f.p)>114.:
			_falling.remove_at(i)
			continue
		var pos:Vector3=f.p
		if not f.rest:
			var phase:float=f.theta
			var vel:Vector3=f.v
			vel+=Vector3(.632*cos(phase)+.147,-3.26,.521*sin(phase))*dt
			vel*=exp(-1.48*dt)
			vel.y=maxf(-.92,vel.y)
			pos+=vel*dt
			if pos.y<.033:
				pos.y=.031
				f.rest=true
				if int(_world.cells.get(_world.world_to_grid(pos),{}).get("hv",0))!=2:
					_falling.remove_at(i)
					continue
			f.v=vel
			f.p=pos
			f.theta+=f.spin*dt
	foliage.visible_instance_count=_falling.size()
	for i in _falling.size():
		var f:=_falling[i]
		var rot:float=f.theta
		var basis0:=Basis(Vector3.UP,rot)
		if not f.rest:basis0=basis0.rotated(Vector3.RIGHT,rot*1.27)
		var scale0:float=f.s*(1.-smoothstep(f.life-.65,f.life,f.age))
		foliage.set_instance_color(i,f.color)
		foliage.set_instance_transform(i,Transform3D(basis0.scaled(Vector3.ONE*scale0),f.p))
	var flock:=_moths.multimesh
	flock.visible_instance_count=_perches.size()
	for i in _perches.size():
		var anchor:=_perches[i]
		var alarm:=move_toward(float(_disturb.get(anchor,0.)),0.,dt*.44)
		_disturb[anchor]=alarm
		var flutter:=sin(PI*(1.-alarm))
		var t:=float((int(anchor.x*57.)^int(anchor.z*81.))%263)+_flight*1.72
		var r:=.244+.102*sin(t*.42)+flutter*.62
		var offset:=Vector3(r*cos(t),.64+.22*cos(t*1.4)+sin(t*3.1)*.062+flutter*.61,r*sin(t*.94))
		var sz:=.73+.13*sin(t*.1)
		var tr:=Transform3D(Basis(Vector3.UP,-t).scaled(Vector3.ONE*sz),anchor+offset)
		flock.set_instance_transform(i,tr)
		flock.set_instance_color(i,Color("fcb227") if i%2==0 else Color("83eeff"))
