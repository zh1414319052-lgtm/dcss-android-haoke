extends RefCounted
## Banks only know the four neighbouring, already explored map squares.
## A movement changes the exposure of existing instances, never the perimeter.
const FIELD=preload("res://assets/ember/current_field.res")
const DIRS:=[Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]
const WATER:=["water_shallow","water_deep","sea_edge"]
const MOLTEN:=["lava","lava_edge"]
var world:Node
var _rocks:MultiMeshInstance3D
var _dust:MultiMeshInstance3D
var _lamp:OmniLight3D
var _materials:Array[ShaderMaterial]=[]
# Key -> surface buffer, index, shore directions, bank range, first spark, lava.
var _tiles:Dictionary={}
var _bands:Array[Transform3D]=[]
var _sparks:Array[Transform3D]=[]
var _hot:int=0
var _reduce:=false
var _last:=Vector2i(-10000,-10000)
var _aim:=Vector3.ZERO
var _fuel:=0.
var _chart_on:=false
var _recent:=Vector3(0.,0.,2.)
var _prior:=Vector3(0.,0.,2.)

func survey(vault:Node)->void:
	if _chart_on==vault._active:return
	_chart_on=vault._active
	for i in 3:
		_materials[i].set_shader_parameter("charted",_chart_on)
		if _chart_on:_materials[i].set_shader_parameter("survey",vault._tex)

func install(w:Node)->void:
	world=w
	for layer in [w._mm_lava,w._mm_water,w._mm_water_shallow]:
		layer.multimesh.use_custom_data=true
		var mat:ShaderMaterial=layer.material_override
		mat.set_shader_parameter("current_field",FIELD)
		_materials.append(mat)
	var basalt:=ShaderMaterial.new()
	basalt.shader=preload("res://shaders/ember_bank.gdshader")
	basalt.set_shader_parameter("current_field",FIELD)
	var spark:=ShaderMaterial.new()
	spark.shader=preload("res://shaders/ember_cinders.gdshader")
	_materials.append_array([basalt,spark])
	_rocks=w._make_mm("CurrentBanks",_scree(),basalt,false)
	_dust=w._make_mm("CurrentSparks",_fireflies(),spark,false)
	_rocks.multimesh.use_custom_data=true
	_dust.multimesh.use_custom_data=true
	_lamp=OmniLight3D.new()
	_lamp.name="Furnace"
	_lamp.light_color=Color("ff6121")
	_lamp.omni_range=4.7
	_lamp.omni_attenuation=1.36
	_lamp.light_specular=.36
	_lamp.shadow_enabled=false
	_lamp.hide()
	w._env_root.add_child(_lamp)
	motion(w.reduced_motion)

func motion(reduced:bool)->void:
	_reduce=reduced
	if reduced:_settle()
	for mat in _materials:
		mat.set_shader_parameter("motion",0. if reduced else 1.)
	if _dust:_dust.visible=not reduced and not _sparks.is_empty()

func reset()->void:
	_tiles.clear()
	_bands.clear()
	_sparks.clear()
	_last=Vector2i(-10000,-10000)
	_hot=0
	_fuel=0.
	_settle()
	if _lamp:_lamp.hide()
	if _rocks:_rocks.hide()
	if _dust:_dust.hide()

func rebuild(hot:Array[Transform3D],deep:Array[Transform3D],shallows:Array[Transform3D])->void:
	_tiles.clear()
	_bands.clear()
	_sparks.clear()
	_last=Vector2i(-10000,-10000)
	_hot=hot.size()
	_register(world._mm_lava,hot,true)
	_register(world._mm_water,deep,false)
	_register(world._mm_water_shallow,shallows,false)
	world._upload_mm(_rocks,_bands)
	world._upload_mm(_dust,_sparks)
	if _reduce:_dust.hide()
	if _tiles.is_empty() or _hot==0:_lamp.hide()
	for k in _tiles:_expose(k)

func _register(layer:MultiMeshInstance3D,positions:Array[Transform3D],hot:bool)->void:
	for i in positions.size():
		var p:=positions[i].origin
		var key:Vector2i=world.world_to_grid(p)
		var banks:=PackedInt32Array()
		var begin:=_bands.size()
		var sparks:=_sparks.size()
		for index in DIRS.size():
			var d:Vector2i=DIRS[index]
			var adj:Dictionary=world.cells.get(key+d,{})
			var kind:String=adj.get("hf","unseen")
			if kind=="unseen" or kind in MOLTEN or kind in WATER:continue
			# Keep doorways and stairs clear. A wall already extends down to the surface.
			if kind not in ["floor","tree","escape_up","altar","shop"]:continue
			banks.append(index)
			var n:=Vector3(d.x,0.,d.y)
			var a:Vector3=p+n*world.TILE*.5
			var v:=phase(key,index)
			var basis:=Basis(Vector3.UP,atan2(n.x,n.z))
			var scale:=Vector3(1.,.62+v*.91,.73+v*.45) if hot else Vector3(1.,.64+v*.55,.55+v*.31)
			a.y=-.035 if hot else (-.09 if layer==world._mm_water else -.05)
			_bands.append(Transform3D(basis.scaled_local(scale),a))
			if hot:_sparks.append(Transform3D(basis,a-n*.29))
		_tiles[key]=[layer.multimesh,i,banks,begin,_bands.size(),sparks,hot]

static func phase(g:Vector2i,v:int)->float:
	return float(((g.x*193+g.y*87+v*177)^(g.y*31+g.x*71+v*43))&255)/255.

func _expose(key:Vector2i)->void:
	var link:Array=_tiles[key]
	var vis:=int(world.cells.get(key,{}).get("hv",0))
	var brightness:=1. if vis>=2 else (.24 if vis==1 else .0)
	var mm:MultiMesh=link[0]
	var banks:PackedInt32Array=link[2]
	var flags:=0
	var seen:=[0,0,0,0]
	for index in DIRS.size():
		var adj:Dictionary=world.cells.get(key+DIRS[index],{})
		var feel:String=adj.get("hf","unseen")
		if feel=="unseen" or feel in MOLTEN or feel in WATER:continue
		seen[index]=int(adj.get("hv",0))
		if seen[index]>0:flags|=1<<index
	mm.set_instance_custom_data(link[1],Color(float(flags)/15.,brightness,.0,1.))
	var j:int=link[5]
	for b in range(link[3],link[4]):
		var side:=mini(vis,seen[banks[b-link[3]]])
		var exposure:=1. if side>=2 else (.24 if side==1 else .0)
		var data:=Color(1. if link[6] else .0,exposure,phase(key,b-link[3]),1.)
		_rocks.multimesh.set_instance_custom_data(b,data)
		if link[6]:
			_dust.multimesh.set_instance_custom_data(j,data)
			j+=1

func sync(batch:Array)->void:
	if _tiles.is_empty():return
	var changed:={}
	for k in batch:
		if _tiles.has(k):changed[k]=true
		for d:Vector2i in DIRS:
			if _tiles.has(k+d):changed[k+d]=true
	for k in changed:_expose(k)
	if _hot:_last=Vector2i(-10000,-10000)

func splash(at:Vector3)->void:
	if _reduce or world.hero_can_fly or world.hero_dead:return
	var k:Vector2i=world.world_to_grid(at)
	var cell:Dictionary=world.cells.get(k,{})
	if cell.get("hv",0)<2 or cell.get("hf","") not in ["water_shallow","water_deep"]:return
	_prior=_recent
	_recent=Vector3(at.x,at.z,0.)
	_pass_wakes()

func _pass_wakes()->void:
	for i in [1,2]:
		_materials[i].set_shader_parameter("wake_a",_recent)
		_materials[i].set_shader_parameter("wake_b",_prior)

func _settle()->void:
	if _recent.z>=.83 and _prior.z>=.83:return
	_recent=Vector3(0.,0.,2.)
	_prior=_recent
	_pass_wakes()

func advance(dt:float)->void:
	if _recent.z<.83 or _prior.z<.83:
		_recent.z+=dt
		_prior.z+=dt
		_pass_wakes()
	if not _hot:return
	var g:Vector2i=world._dcss_grid
	if _last!=g:
		_last=g
		var strength:=0.
		var total:=0.
		var core:=Vector3.ZERO
		for y in range(-2,3):
			for x in range(-2,3):
				var k:=g+Vector2i(x,y)
				if not _tiles.has(k) or not _tiles[k][6] or world.cells.get(k,{}).get("hv",0)<2:continue
				var weight:=1.0/(1.0+x*x+y*y)
				core+=world.grid_to_world(k.x,k.y)*weight
				total+=weight
				strength=maxf(strength,weight)
		_fuel=clampf(strength*5.2,0.,2.41)
		if total<=0.:
			_lamp.hide()
			return
		var footing:Vector3=world.grid_to_world(g.x,g.y)
		_aim=footing.lerp(core/total,.61)+Vector3(0.,.95,0.)
		if not _lamp.visible or _lamp.position.distance_squared_to(_aim)>16.:_lamp.position=_aim
		_lamp.show()
	if not _lamp.visible:return
	_lamp.position=_aim if _reduce else _lamp.position.lerp(_aim,1.-exp(-10.*dt))
	var shimmer:=.0 if _reduce else .043*sin(world._time_s*4.6)+.03*sin(world._time_s*7.4)
	_lamp.light_energy=_fuel*(1.+shimmer)

# Small, faceted overhangs project into the liquid and leave the passable cell clear.
static func _triangle(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	var n:=(c-a).cross(b-a).normalized()
	s.set_normal(n)
	s.add_vertex(a)
	s.add_vertex(b)
	s.add_vertex(c)

static func _scree()->ArrayMesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng:=RandomNumberGenerator.new()
	rng.seed=32541
	for i in 8:
		var pebble:=i>=6
		var center:=Vector3(-.75+.30*(i%6),.01,-.038)
		if pebble:center=Vector3(.49 if i==6 else -.304,-.038,-.193)
		var length:=(.093 if pebble else .199)*rng.randf_range(.93,1.16)
		var width:=(.079 if pebble else .176)*rng.randf_range(.63,1.21)
		var height:=(.056 if pebble else .115)*rng.randf_range(.51,1.26)
		var rim:=PackedVector3Array()
		var toe:=PackedVector3Array()
		var cap:=center+Vector3(.023,height+.023,-.012)
		for j in 6:
			var a:=TAU*j/6.+rng.randf_range(-.21,.21)
			var r:=Vector3(length*cos(a),0.,width*sin(a))
			toe.append(center+r*1.13+Vector3.DOWN*.265)
			rim.append(center+r*rng.randf_range(.61,.98)+Vector3.UP*height*rng.randf_range(.46,1.06))
		for j in 6:
			var k:=(j+1)%6
			_triangle(s,cap,rim[j],rim[k])
			_triangle(s,rim[j],toe[j],toe[k])
			_triangle(s,rim[j],toe[k],rim[k])
	return s.commit()

static func _fireflies()->ArrayMesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coords:=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	for center:Vector3 in [Vector3(-.59,0.,-.48),Vector3(.21,0.,-.03),Vector3(.54,0.,-.82)]:
		for j in [0,1,2,0,2,3]:
			s.set_uv(coords[j])
			s.add_vertex(center)
	return s.commit()
