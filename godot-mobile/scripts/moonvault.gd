extends Node3D

## Presentation layer for the main dungeon. Only discovered cells get detail.
## Snapshot transforms are never written to DCSS's map or collision state.
const KIT := preload("res://assets/moonvault/moonvault.glb")
const STONE := preload("res://shaders/moon_stone.gdshader")
const TRIM := preload("res://shaders/vault_trim.gdshader")
const GLOW := preload("res://shaders/vault_radiance.gdshader")
const MIST := preload("res://shaders/vault_mist.gdshader")
const HAZE := preload("res://shaders/moon_haze.gdshader")
const FLECK := preload("res://shaders/vault_ember.gdshader")
const TEX := "res://assets/pbr_kit/textures/"
const TILE := 1.8
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const INVALID := Vector2i(-120,-120)
const RADIUS := 8
var world: Node3D
var realms:=preload("res://scripts/dungeon_realms.gd").new()
var _map := Image.create(96,96,false,Image.FORMAT_RGBA8)
var _tex: ImageTexture
var _meshes := {}
var _batches := {}
var _pools := {}
var _offsets := {}
var _stones: Array[ShaderMaterial] = []
var _crystal:ShaderMaterial
var _pane:ShaderMaterial
var _doors:Dictionary={}
var _open_arch:ShaderMaterial
var _original := {}
var _sun: DirectionalLight3D
var _aura: OmniLight3D
var _altar_light: OmniLight3D
var _nexus_light: OmniLight3D
var _altar: Node3D
var _dust: CPUParticles3D
var _lowered := {}
var _resume_cut:Dictionary={}
var _active := false
var _seal := INVALID
var _nexus := INVALID
var _origin := INVALID
var _veil: MeshInstance3D
var _veil_mat: ShaderMaterial
var _device: Node3D
var _meridian: MeshInstance3D
var _orbit: MultiMeshInstance3D
var _stars:=ShaderMaterial.new()
var _awaken:=.0
var _hero_pool: MeshInstance3D
var _grove := {}
var _phase := 0.0
var _last_mode := -1
var _wait := .0
var _refresh := true
var _exposed := {}
var _canopy:Dictionary={}
var _glows: Array[MeshInstance3D] = []
var _light_rays: Node3D
var _lens_rays:Array=[]
var _lens_gain:=-1.
var _height := 1.88
var _tight_goal:=.0
var _tight:=.0
var _arrival_ready := true
var _arrival_pose := false
var _arrival_zoom := 0.0
var _lamps:Array[MeshInstance3D]=[]
var _lights_at:Array[Dictionary]=[]
var _accents:Array[MeshInstance3D]=[]
var _runners:Dictionary={}
var _inlay_radius:=0.
var _tread_materials:Array[ShaderMaterial]=[]
var _pulse:=Vector4(-300.,-300.,2.,0.)
var _foot0:=Vector4(-300,-300,3,0)
var _foot1:=Vector4(-300,-300,3,0)
var _breeze:=preload("res://scripts/vault_breeze.gd").new()
var _blooms:Array[Vector3]=[]

func setup(owner_world: Node3D) -> void:
	world = owner_world
	name = "Moonvault"
	_tex = ImageTexture.create_from_image(_map)
	var kit: Node = KIT.instantiate()
	for node in kit.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		var id := str(part.name)
		var mat := ShaderMaterial.new()
		mat.shader = TRIM
		mat.set_shader_parameter("stone",load(TEX+"floor_pbr_albedo.png"))
		mat.set_shader_parameter("survey",_tex)
		mat.set_shader_parameter("relief",load(TEX+"floor_pbr_normal.png"))
		mat.set_shader_parameter("weather",load(TEX+"biomes/moss_floor_albedo.png"))
		mat.set_shader_parameter("leaves",id in ["TrailingIvy","Fern","Fallen","Primrose","Willow","CopperBeech","Foxglove","Thistle","Marigolds","Hellebore"])
		mat.set_shader_parameter("boughs",id in ["Willow","CopperBeech"])
		mat.set_shader_parameter("cloth",id=="Pennant")
		mat.set_shader_parameter("ornament",1+["Oculus","Scriptorium","Vigil","Votive","Glowcap","Scree","Fallen","Hearthrose"].find(id))
		mat.set_shader_parameter("runner",id in ["Carpet","Processional"])
		if id in ["Orrery","Lightwork","Astrolabe","Exedra","Carpet","Processional"]:
			_tread_materials.append(mat)
		mat.set_shader_parameter("lightwork",id in ["Lightwork","Heart"])
		mat.set_shader_parameter("window",id=="Lancet")
		mat.set_shader_parameter("floor_metal",id in ["Orrery","Lightwork","Astrolabe","Exedra"])
		mat.set_shader_parameter("door",id=="Doorleaf")
		mat.set_shader_parameter("coping",id=="Coping")
		mat.set_shader_parameter("lantern",id=="HoneyGlass")
		mat.set_shader_parameter("jade",id in ["Geode","Druse"])
		mat.set_shader_parameter("arch",id in ["Archivolt","Pilgrim","Pier","Cornice"])
		if id=="Archivolt":
			mat.set_shader_parameter("lintel",1)
			_open_arch=mat.duplicate() as ShaderMaterial
			_open_arch.set_shader_parameter("lintel",2)
		register(part,mat)
	kit.free()
	for wall in [false,true]:
		for remembered in [false,true]:
			var m:=ShaderMaterial.new()
			m.shader=STONE
			var base: String = TEX+("wall_pbr_" if wall else "floor_pbr_")
			m.set_shader_parameter("stone",load(base+"albedo.png"))
			m.set_shader_parameter("relief",load(base+"normal.png"))
			m.set_shader_parameter("cavity",load(base+"orm.png"))
			m.set_shader_parameter("grain",load("res://assets/pbr_kit/textures/biomes/moss_floor_albedo.png"))
			m.set_shader_parameter("survey",_tex)
			m.set_shader_parameter("rose",preload("res://assets/moonvault/glasslight.png"))
			m.set_shader_parameter("vertical",wall)
			m.set_shader_parameter("recalled",remembered)
			_stones.append(m)
	for key in ["_mm_b_floor_los","_mm_b_floor_fog","_mm_b_wall_los","_mm_b_wall_fog"]:
		for mmi in world.get(key):
			_original[mmi]=mmi.material_override
	_crystal=ShaderMaterial.new()
	_crystal.shader=preload("res://shaders/vault_crystal.gdshader")
	_crystal.set_shader_parameter("survey",_tex)
	_crystal.set_shader_parameter("mineral",load(TEX+"biomes/moss_floor_albedo.png"))
	_crystal.set_shader_parameter("detail",load(TEX+"wall_pbr_normal.png"))
	_pane=ShaderMaterial.new()
	_pane.shader=preload("res://shaders/vault_transom.gdshader")
	_pane.set_shader_parameter("survey",_tex)
	_pane.set_shader_parameter("grain",load(TEX+"floor_pbr_albedo.png"))
	_original[world._mm_wall_crystal]=world._mm_wall_crystal.material_override
	_original[world._mm_wall_clear]=world._mm_wall_clear.material_override
	realms.setup(self)
	_lighting()
	_suspended_void()
	add_child(_breeze)
	_breeze.setup(world)
	visible=false

func register(part:MeshInstance3D,mat:ShaderMaterial)->void:
	var id:=str(part.name)
	var bucket:=MultiMeshInstance3D.new()
	bucket.name=id
	bucket.multimesh=MultiMesh.new()
	bucket.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	bucket.multimesh.mesh=part.mesh
	bucket.material_override=mat
	bucket.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if id=="CrownShadow" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bucket)
	_meshes[id]=part.mesh
	_batches[id]=bucket
	_pools[id]=[]

func mark_door(parent:Node3D,opened:bool)->void:
	if not is_instance_valid(parent):return
	var cap:=parent.get_node_or_null("Archivolt") as MeshInstance3D
	if cap:
		cap.material_override=_open_arch if opened else _batches.Archivolt.material_override

func door(parent:Node3D,pivot:Node3D,opened:bool=false)->void:
	# The leaf and the static arch live on different sides of the hinge.
	for id in ["Archivolt","Doorleaf"]:
		var mesh:=MeshInstance3D.new()
		mesh.name=id
		mesh.mesh=_meshes[id]
		mesh.material_override=_batches[id].material_override
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if id=="Doorleaf": pivot.add_child(mesh)
		else: parent.add_child(mesh)
	if opened:mark_door(parent,true)

func light_steps(parent:Node3D) -> void:
	for id in ["Pilgrim","HoneyGlass"]:
		var mount:=MeshInstance3D.new()
		mount.name=id
		mount.mesh=_meshes[id]
		mount.material_override=_batches[id].material_override
		mount.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mount)
	for x in [-.774,.774]:
		for z in [-.701,.69]:
			_radiance(parent, Vector3(x,.397,z), Vector2(1.31,1.31),Color("ffa84a"),.72)

func shrub(parent:Node3D,grid:Vector2i,scale_hint:float) -> MeshInstance3D:
	# The core can reassign actor ids after a load. Keep botanical landmarks fixed.
	var pattern:=absi(grid.x*73856093 ^ grid.y*19349663)
	var kind:="Foxglove" if (pattern>>8)%3==0 else "Thistle"
	var bush:=MeshInstance3D.new()
	bush.mesh=_meshes[kind]
	bush.material_override=_batches[kind].material_override
	bush.scale=Vector3.ONE*(scale_hint/.45)*(.90+(pattern%7)*.032)
	bush.rotation.y=float((pattern>>4)%37)*.77
	bush.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bush)
	return bush

func reset() -> void:
	_resume_cut.clear()
	_undo_cut()
	_origin=INVALID
	_tight=.0
	_tight_goal=.0
	_arrival_ready=true
	_arrival_pose=false
	_arrival_zoom=0.
	_awaken=.0
	_seal=INVALID
	_nexus=INVALID
	_breeze.reset()
	realms.reset()
	_runners.clear()
	_inlay_radius=0.
	_pulse=Vector4(-300.,-300.,2.,0.)
	for m in _tread_materials:m.set_shader_parameter("contact_pulse",_pulse)
	_foot0=Vector4(-300,-300,3,0)
	_foot1=_foot0
	_lights_at.clear()
	for lamp in _lamps:lamp.hide()
	for glow in _accents:glow.hide()
	_refresh=true
	_exposed.clear()
	_canopy.clear()
	_grove.clear()
	_glows_visible(false)
	if _active:
		_enable(false)
	visible=false

func _glows_visible(value:bool) -> void:
	for g in _glows: g.visible=value

func _enable(value:bool) -> void:
	_active=value
	visible=value
	# The masonry is a local style. Dedicated branch materials remain independent.
	var pools:Array=[world._mm_b_floor_los,world._mm_b_floor_fog,world._mm_b_wall_los,world._mm_b_wall_fog]
	for i in pools.size():
		for j in pools[i].size():
			var mmi:MultiMeshInstance3D=pools[i][j]
			mmi.material_override = _stones[i] if value else _original[mmi]
	world._mm_wall_crystal.material_override=_crystal if value else _original[world._mm_wall_crystal]
	world._mm_wall_clear.material_override=_pane if value else _original[world._mm_wall_clear]
	world._mm_wall_cap_all.visible=not value and not world.is_first_person()
	_dust.emitting=value
	_refresh=true

func _lighting() -> void:
	_sun=DirectionalLight3D.new()
	_sun.name="RoseWindow"
	_sun.light_color=Color("98cfff")
	_sun.light_energy=1.11
	_sun.rotation_degrees=Vector3(-51,-146,0)
	_sun.shadow_enabled=true
	_sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance=23.0
	_sun.shadow_opacity=.79
	_sun.shadow_bias=.065
	_sun.shadow_normal_bias=.48
	_sun.shadow_blur=1.2
	_sun.light_angular_distance=0.
	add_child(_sun)
	_aura=OmniLight3D.new()
	_aura.name="ExplorerFill"
	_aura.light_color=Color("ffd7a0")
	_aura.light_energy=1.93
	_aura.omni_range=4.47
	_aura.omni_attenuation=1.34
	_aura.light_specular=.77
	add_child(_aura)
	_altar=Node3D.new()
	_altar.name="Vestibule"
	add_child(_altar)
	_altar_light=OmniLight3D.new()
	_altar_light.position=Vector3(-.86,2.67,-.98)
	_altar_light.light_color=Color("9cdef0")
	_altar_light.light_energy=3.22
	_altar_light.omni_range=5.92
	_altar_light.omni_attenuation=1.13
	_altar_light.light_specular=.48
	_altar.add_child(_altar_light)
	_nexus_light=OmniLight3D.new()
	_nexus_light.name="ZotNexusLight"
	_nexus_light.light_color=Color("eae5f5")
	_nexus_light.light_energy=1.55
	_nexus_light.omni_range=7.2
	_nexus_light.omni_attenuation=1.18
	_nexus_light.light_specular=.08
	_nexus_light.shadow_enabled=false
	_nexus_light.visible=false
	add_child(_nexus_light)
	_light_rays=Node3D.new()
	_altar.add_child(_light_rays)
	_radiance(_light_rays,Vector3(1.15,2.82,-1.),Vector2(3.55,7.0),Color("84efff"),.167,true)
	_radiance(_light_rays,Vector3(.92,2.6,-1.),Vector2(.26,6.98),Color("afffff"),.27,true)
	_radiance(_light_rays,Vector3(1.4,2.55,-1.1),Vector2(.158,6.87),Color("94fbff"),.21,true)
	_radiance(_altar,Vector3(.03,.24,0.),Vector2(3.28,1.32),Color("30eefa"),.278)
	_device=Node3D.new()
	_altar.add_child(_device)
	_meridian=MeshInstance3D.new()
	_meridian.mesh=_meshes.Meridian
	_meridian.material_override=_batches.Meridian.material_override
	_device.add_child(_meridian)
	var heart:=MeshInstance3D.new()
	heart.mesh=_meshes.Heart
	heart.material_override=_batches.Heart.material_override
	_device.add_child(heart)
	_radiance(_device,Vector3.ZERO,Vector2(2.04,2.04),Color("19faff"),.56)
	_radiance(_device,Vector3.ZERO,Vector2(.71,.88),Color("c6ffff"),.57)
	_stars.shader=preload("res://shaders/vault_orbit.gdshader")
	_orbit=MultiMeshInstance3D.new()
	_orbit.name="OrrerySparks"
	_orbit.multimesh=MultiMesh.new()
	_orbit.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	_orbit.multimesh.mesh=QuadMesh.new()
	_orbit.material_override=_stars
	_orbit.multimesh.instance_count=8*14
	for i in 8*14:_orbit.multimesh.set_instance_transform(i,Transform3D.IDENTITY)
	_orbit.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orbit.custom_aabb=AABB(Vector3(-2.6,-.4,-2.6),Vector3(5.2,3.2,5.2))
	_altar.add_child(_orbit)
	_hero_pool=_radiance(self,Vector3.ZERO,Vector2(3.12,1.87),Color("ffc35b"),.068)
	for i in 6:
		_glows.append(_radiance(self,Vector3.ZERO,Vector2(2.92,2.92),Color("ff8c38"),.64))
	_glows_visible(false)
	for i in 12:
		var glow:=_radiance(self,Vector3.ZERO,Vector2(2.27,1.83),Color("ffb43c"),.63)
		glow.visible=false
		_lamps.append(glow)
	for i in 3:
		var glow:=_radiance(self,Vector3.ZERO,Vector2(2.82,7.6),Color("8cd7ff"),.16,true)
		glow.visible=false
		_accents.append(glow)
	_dust=_particles(self,74,Vector3(6.,1.7,5.),4.4,.031,Color("ffdc92"))
	_particles(_altar,48,Vector3(.92,.19,.92),3.37,.047,Color("84ffff")).position=Vector3(0.,.24,0.)

func _particles(p:Node3D,n:int,ext:Vector3,life:float,scale0:float,tint:Color)->CPUParticles3D:
	var motes:=CPUParticles3D.new()
	motes.amount=n
	motes.lifetime=life
	motes.preprocess=life*.68
	motes.local_coords=p==_altar
	motes.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents=ext
	motes.direction=Vector3(0.32,1.,0.1)
	motes.initial_velocity_min=.18
	motes.initial_velocity_max=.55
	motes.spread=31.
	motes.gravity=Vector3(.009,.055,.017)
	motes.scale_amount_min=scale0*.33
	motes.scale_amount_max=scale0
	motes.color_ramp=Gradient.new()
	motes.color_ramp.offsets=PackedFloat32Array([0,.16,.7,1])
	motes.color_ramp.colors=PackedColorArray([Color(tint,0.),tint,Color(tint,.8),Color(tint,.0)])
	var q:=QuadMesh.new()
	var m:=ShaderMaterial.new()
	m.shader=FLECK
	m.set_shader_parameter("colored",true)
	q.size=Vector2(.9,.9)
	q.material=m
	motes.mesh=q
	motes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(motes)
	return motes

func well_bloom(value:float)->void:
	var next:=lerpf(.22,1.,value)
	if absf(_lens_gain-next)<.004:return
	_lens_gain=next
	for row in _lens_rays:
		row[0].set_shader_parameter("energy",next*row[1])

func _radiance(parent3d:Node3D,pos:Vector3,extent:Vector2,tint:Color,strength:float,beam:=false)->MeshInstance3D:
	var mi:=MeshInstance3D.new()
	var q:=QuadMesh.new()
	q.size=extent
	var m:=ShaderMaterial.new()
	m.shader=GLOW
	m.set_shader_parameter("tint",tint)
	m.set_shader_parameter("energy",strength)
	if parent3d==_device or parent3d==_light_rays or parent3d==_altar:_lens_rays.append([m,strength])
	m.set_shader_parameter("beam",beam)
	m.set_shader_parameter("phase",pos.x*13.)
	q.material=m
	mi.position=pos
	mi.mesh=q
	mi.extra_cull_margin=4.
	mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent3d.add_child(mi)
	return mi

func _suspended_void() -> void:
	var noise:=FastNoiseLite.new()
	noise.frequency=.026
	noise.noise_type=FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	var n:=NoiseTexture2D.new()
	n.noise=noise
	n.width=256
	n.height=256
	n.seamless=true
	var m:=ShaderMaterial.new()
	m.shader=MIST
	m.set_shader_parameter("cloud",n)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(290,290)
	plane.material=m
	var below:=MeshInstance3D.new()
	below.name="Undercroft"
	below.mesh=plane
	below.position=Vector3(72,-3.7,62)
	below.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(below)
	_veil_mat=ShaderMaterial.new()
	_veil_mat.shader=HAZE
	_veil_mat.set_shader_parameter("survey",_tex)
	_veil_mat.set_shader_parameter("cloud",n)
	_veil_mat.render_priority=12
	var v:=PlaneMesh.new()
	v.size=Vector2(150.,150.)
	v.material=_veil_mat
	_veil=MeshInstance3D.new()
	_veil.mesh=v
	_veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_veil)

func rebuild() -> void:
	# Tile buffers have just been re-uploaded. Only individual sconce nodes
	# survive the upload, so never replay the previous frame's tile indices.
	# Carry easing across geometry uploads by grid, never by MultiMesh index.
	if not _lowered.is_empty():_resume_cut=_lowered.duplicate()
	for g in _lowered:
		_sconce(g,1.)
		_arch_scale(g,1.)
	_doors.clear()
	_lowered.clear()
	_enable(realms.supports(world.current_branch))
	if not _active: return
	_map.fill(Color.BLACK)
	_seal=INVALID
	_nexus=INVALID
	for k in world.cells:
		_record(k)
	_tex.update(_map)
	_refresh=true

func _record(k:Vector2i) -> void:
	if k.x<0 or k.y<0 or k.x>=96 or k.y>=96: return
	var c:Dictionary=world.cells.get(k,{})
	var feat:=str(c.get("hf","unseen"))
	var seen:=int(c.get("hv",0))
	var free:=not feat.begins_with("wall_") and feat!="unseen" and seen>0
	var pane:float=1. if seen>0 and feat=="wall_clear" else 0.
	# Alpha is one on undiscovered and ordinary cells. Bilinear sampling
	# supplies a continuous, depth-correct warm edge on neighbouring masonry.
	var molten:=seen>=2 and (feat=="lava" or feat=="lava_edge")
	_map.set_pixel(k.x,k.y,Color(1. if free else 0.,1. if seen>=2 else (.38 if seen==1 else .0),pane,0. if molten else 1.))
	if world._prop_nodes.has(k):
		var prop:Node3D=world._prop_nodes[k].node
		if is_instance_valid(prop):prop.visible=seen>0 or world.is_first_person()
	if feat=="escape_up" and seen>=1 and world.current_branch=="D":
		_seal=k
	elif k==_seal:
		_seal=INVALID
	if _nexus==INVALID and seen>=1 and world.current_branch in ["Zot","Abyss","Pan","Zig","WizLab","Necropolis"] and feat in ["stairs_up","portal_up","stairs_down","altar"]:
		_nexus=k

func sync_visibility(keys:Array)->void:
	if not _active:return
	for k in keys:
		_record(k)
	_tex.update(_map)
	_refresh=true

func _add(id:String,xf:Transform3D,wall:=INVALID) -> void:
	var batch:Array=_pools[id]
	if id=="Elder":_canopy[wall]=true
	if wall!=INVALID:
		if not _offsets.has(wall): _offsets[wall]=[]
		_offsets[wall].append([id,batch.size()])
	batch.append(xf)

# A tree covers the stone but never breaks the pavement beneath it.
func _paved(pos:Vector2i)->bool:
	var c:Dictionary=world.cells.get(pos,{})
	return int(c.get("hv",0))>0 and c.get("hf","") in ["floor","escape_up","tree"]

func _engrave(g:Vector2i,pos:Vector3)->void:
	_stars.set_shader_parameter("span",.423)
	_inlay_radius=.96
	_add("Orrery",Transform3D(Basis.IDENTITY,pos))
	_add("Lightwork",Transform3D(Basis.IDENTITY,pos))
	for x in range(-1,2):
		for y in range(-1,2):
			if not _paved(g+Vector2i(x,y)):return
	_inlay_radius=3.95
	_add("Astrolabe",Transform3D(Basis.IDENTITY,pos))
	_stars.set_shader_parameter("span",1.)
	# Low fixtures mark tile corners. All four floor cells must be known.
	for dx in [-1,1]:
		for dy in [-1,1]:
			var side:=Vector2i(dx,dy)
			var open:=true
			for v in [Vector2i(dx,0),Vector2i(0,dy),side,Vector2i.ZERO]:
				var cell:Dictionary=world.cells.get(g+side+v,{})
				if int(cell.get("hv",0))<1 or cell.get("hf")!="floor":open=false
			if not open:continue
			var hearth:=pos+Vector3(dx,0,dy)*(TILE*1.5)
			var facing:=Basis(Vector3.UP,Vector2(side).angle())
			realms.corners(g+side,hearth,facing)

	for i in 8:
		var a:=i*PI*.25
		var clear:=true
		for q in [-.37,-.19,0.,.19,.37]:
			if not _paved(g+Vector2i((Vector2.from_angle(a+q)*2.26).round())):
				clear=false
				break
		if clear:
			var b:=Basis(Vector3.UP,-a)
			_add("Exedra",Transform3D(b,pos))
			if i%2==0:
				var axis:=Vector2i(roundi(b.x.x),roundi(b.x.z))
				if _carpet_fits(g,axis):
					_runners[g+axis*3]=true
					_add("Processional",Transform3D(b,pos))
					for sign0 in [-1.,1.]:
						var spot:Vector3=pos+b.x*(3.5*TILE)+b.z*(sign0*TILE*.5)
						var t:=b.scaled(Vector3.ONE*.84)
						_add("Votive",Transform3D(t,spot))
						_add("Fallen",Transform3D(t,spot))
						_lantern(g+axis*3,spot+Vector3.UP*.32,Color("ffa950"),.86)
					for step in range(4,8):
						if not _aisle_row(g,axis,step):break
						_runners[g+axis*step]=true
						_add("Carpet",Transform3D(b,pos+b.x*((step-4)*TILE)))
					continue
				_add("Fallen",Transform3D(b,pos+b.x*4.))
				_add("Scree",Transform3D(b.rotated(Vector3.UP,PI*.5),pos+b.x*4.17))
				_add("Fern",Transform3D(b.scaled(Vector3.ONE*.59),pos+b.x*4.19+b.z*.29))

# A carpet is purely decorative. A break, stair or undiscovered square ends
# the strip. None of this enters the tile data sent to the pathfinder.
func _carpet_fits(g:Vector2i,axis:Vector2i)->bool:
	return _aisle_row(g,axis,2) and _aisle_row(g,axis,3) and _aisle_row(g,axis,4)

func _aisle_row(g:Vector2i,axis:Vector2i,along:int)->bool:
	var across:=Vector2i(-axis.y,axis.x)
	for column in range(-1,2):
		var c:Dictionary=world.cells.get(g+axis*along+across*column,{})
		if int(c.get("hv",0))<1 or c.get("hf","")!="floor":return false
	return true

func _fill(center:Vector2i) -> void:
	if not _lowered.is_empty():_resume_cut=_lowered.duplicate()
	_undo_cut()
	_refresh=false
	_origin=center
	_lights_at.clear()
	_blooms.clear()
	_runners.clear()
	_inlay_radius=0.
	_last_mode=world.cam_preset
	_height=2.38 if world.is_first_person() else (.78 if world.is_top_down() else 1.88)
	_offsets.clear()
	_grove.clear()
	_exposed.clear()
	_canopy.clear()
	_doors.clear()
	for id in _pools: _pools[id].clear()
	realms.begin(center)
	var area:=RADIUS if not world.is_top_down() else 11
	for y in range(center.y-area,center.y+area+1):
		for x in range(center.x-area,center.x+area+1):
			var g:=Vector2i(x,y)
			var c:Dictionary=world.cells.get(g,{})
			if int(c.get("hv",0))<1: continue
			var feat:=str(c.get("hf","unseen"))
			var pos:=Vector3(x*TILE,0.,y*TILE)
			var seed0:=absi(x*73856093 ^ y*19349663)
			if feat=="floor":realms.grout(g,pos,seed0)
			if feat in ["wall_crystal","wall_clear"]:
				_exposed[g]=true
				if feat=="wall_crystal":
					if not world.is_first_person():
						var height_scale:=.42+float((seed0>>3)%13)*.054
						if world.is_top_down():height_scale*=.48
						var rock:=Basis(Vector3.UP,PI*.5*(seed0%4)).scaled(Vector3(1.,height_scale,1.))
						_add("Geode",Transform3D(rock,pos+Vector3.UP*_height),g)
					if not world.is_top_down():
						for i in 4:
							var direction:Vector2i=DIRECTIONS[i]
							if (seed0+i)%7 in [1,3,4,6] or not _paved(g+direction):continue
							var face:=Basis(Vector3.UP,atan2(float(direction.x),float(direction.y)))
							var height_fraction:=.52+.037*(seed0%14)
							_add("Druse",Transform3D(face.scaled(Vector3(1.,height_fraction*_height/1.88,1.)),pos),g)
			elif feat.begins_with("door_") and world._prop_nodes.has(g):
				var pd:Dictionary=world._prop_nodes[g]
				if pd.kind=="door" and is_instance_valid(pd.node):
					_doors[g]=pd.node
					_exposed[g]=true
			elif feat.begins_with("wall_") and feat!="wall_grate":
				if not world.is_first_person():
					_add("Coping",Transform3D(Basis(Vector3.UP,PI*.5*(seed0%4)),pos+Vector3.UP*_height),g)
				if not world._tile_vis_slot.has(g) and not world._special_wall_slot.has(g):continue
				_exposed[g]=true
				for i in 4:
					var d:Vector2i=DIRECTIONS[i]
					var neighbour:Dictionary=world.cells.get(g+d,{})
					var f:=str(neighbour.get("hf","unseen"))
					if f.begins_with("wall_") or f in ["unseen","tree"] or int(neighbour.get("hv",0))<1:continue
					var forward:=Vector3(d.x,0,d.y)
					var basis:=Basis(Vector3.UP,atan2(float(d.x),float(d.y)))
					var wall:=Transform3D(basis.scaled(Vector3(1.,_height/1.88,1.)),pos)
					var side:=absi(seed0+i*733)
					_add("Cornice",wall,g)
					_exposed[g]=true
					if (x+y+i)%2==0 or side%5==0: _add("Pier",wall,g)
					var lit:bool=world._wall_torches.has(g) and world._wall_torches[g]["adj"]==d
					if world.is_top_down():continue
					# One dominant architectural subject per wall module.
					if realms.decorate(g,d,wall,basis,side,lit,f):continue
					var panel:=""
					var threshold:=pos+forward*1.31
					var wing:=pos+forward*1.35+basis.x*.35
					var district:=posmod(floori(x*.12)*7+floori(y*.121)*5,5)
					if not lit and not f.begins_with("door_"):
						var style:=side%23
						if style in [0,7,16,21] or (district==2 and style%3==1):
							panel="Oculus"
						elif style in [5,19]:
							panel="Vigil"
						elif style in [2,14] or (district==3 and style%3==0):
							panel="Scriptorium"
						elif style in [3,6,8,13,20]:
							panel="Pennant"
						elif style%4!=0:panel="Lancet"
						if panel!="":_add(panel,wall,g)
						if panel=="Oculus":
							_lantern(g,threshold+Vector3.UP*1.12,Color("467fff"),.44)
						if panel=="Vigil":_lantern(g,threshold+Vector3.UP*1.79,Color("ffd75f"),.29)
					if panel in ["","Lancet","Pennant"] and (side%4==1 or side%7==2): _add("TrailingIvy",wall,g)
					if f!="floor":continue
					if side%3!=1: _add("Scree",Transform3D(basis,pos+forward*1.16))
					if panel in ["Scriptorium","Vigil"] or (not lit and side%12==7):
						var v:=threshold+basis.x*(.37 if side%2==0 else -.34)
						_add("Votive",Transform3D(basis,v))
						_lantern(g,v+Vector3.UP*.37,Color("ff892b"),.86)
					elif side%9==3 or (district==0 and side%3==1):
						_add("Glowcap",Transform3D(basis,threshold))
						_lantern(g,threshold+Vector3.UP*.38,Color("299bef"),.56)
					elif side%8 in [0,1,5]:
						_add("Primrose" if side%5==1 else "Marigolds",Transform3D(basis,threshold))
						if int(neighbour.get("hv",0))==2:_blooms.append(wing+forward*.27)
					if side%5 in [2,3] or side%11==0:
						var sc:=.75+(side%8)*.085
						_add("Fern",Transform3D(basis.scaled(Vector3(sc,sc,sc)),pos+forward*1.27+basis.x*(.53 if side%2==1 else -.54)))
			elif feat=="tree" or (feat=="floor" and seed0%9==1):
				_add("Fallen",Transform3D(Basis(Vector3.UP,float(seed0%83)),pos))
				if feat=="tree":
					var kind:="CopperBeech" if seed0%5 in [1,3,4] else "Willow"
					var size0:=.89+(seed0%13)*.014
					var height0:float=.65 if world.is_top_down() else .80+(seed0%9)*.041
					var tree:=Transform3D(Basis(Vector3.UP,seed0%85*.32).scaled(Vector3(size0,height0,size0)),pos)
					_grove[g]=[kind,_pools[kind].size(),tree]
					_add(kind,tree)
					_add("CrownShadow",tree)
					_add("Primrose",Transform3D(Basis(Vector3.UP,float(seed0)),pos+Vector3(.29,0.,.34)))
					for j in 2:
						var t:=float(seed0%17)+j*2.4
						var sc:=.91+.39*j
						_add("Fern",Transform3D(Basis(Vector3.UP,t).scaled(Vector3(sc,sc,sc)),pos+Vector3(cos(t),0.,sin(t))*.47))
			elif feat=="escape_up" and world.current_branch=="D":
				_engrave(g,pos)
			if _nexus!=INVALID and g==_nexus and _meshes.has("ZotNexusBase"):
				_add("ZotNexusBase",Transform3D(Basis.IDENTITY,pos))
				if not world.is_top_down():
					# Clear stairs cleanly when mounted over stairs_up/down, hover at 1.72m on flat floor.
					var lift:=1.72 if feat=="floor" else 2.34
					var rsc:=1.0 if feat=="floor" else 0.88
					_add("ZotNexusRings",Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*rsc),pos+Vector3.UP*lift))
					_add("ZotNexusOrb",Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*rsc),pos+Vector3.UP*lift))
	for id in _batches:
		var mmi:MultiMeshInstance3D=_batches[id]
		var batch:Array=_pools[id]
		if batch.size()>mmi.multimesh.instance_count:
			mmi.multimesh.instance_count=maxi(batch.size()+8,mmi.multimesh.instance_count*2)
		for i in batch.size(): mmi.multimesh.set_instance_transform(i,batch[i])
		mmi.multimesh.visible_instance_count=batch.size()
		mmi.visible=not batch.is_empty()
		mmi.custom_aabb=AABB(Vector3(center.x*TILE-24,-1,center.y*TILE-24),Vector3(48,6,48))
	var seal2:=Vector2(_seal)*TILE
	for m in _stones:m.set_shader_parameter("seal",seal2)
	_altar.position=Vector3(seal2.x,0.,seal2.y)
	_altar.visible=_seal!=INVALID and _seal.distance_squared_to(center)<=area*area
	if _nexus_light:
		var show_nex:=_nexus!=INVALID and _nexus.distance_squared_to(center)<=area*area
		_nexus_light.visible=show_nex
		if show_nex:
			_nexus_light.position=Vector3(_nexus.x*TILE,2.15,_nexus.y*TILE)
	_light_rays.visible=not world.is_first_person() and not world.is_top_down()
	_veil.visible=not world.is_first_person()
	_veil_mat.set_shader_parameter("height",.49 if world.is_top_down() else 1.03)
	# Adapt the lamp by the amount of visible masonry near the explorer.
	# Never query the geometry outside the actor's remembered tiles.
	var space:=0
	for x in range(-2,3):
		for y in range(-2,3):
			var cell:Dictionary=world.cells.get(center+Vector2i(x,y),{})
			var f:=str(cell.get("hf","unseen"))
			if int(cell.get("hv",0))>0 and not f.begins_with("wall_") and f!="unseen":space+=1
	_tight_goal=1.-smoothstep(5.,16.,float(space))
	realms.end()
	_position_lights(center)
	_breeze.pockets(_blooms,_grove,world._hero_world_pos)
	if not world.is_top_down() and not world.is_first_person():
		for key in _resume_cut:
			if _exposed.has(key) or int(world._tile_vis_slot.get(key,{}).get("kind",-1))==1 or world._special_wall_slot.has(key):
				_lowered[key]=_resume_cut[key]
				_set_height(key,_lowered[key])
	_resume_cut.clear()

func _arch_scale(g:Vector2i,ratio:float)->void:
	if is_instance_valid(_doors.get(g)):
		var doorway:Node3D=_doors[g]
		doorway.scale.y=ratio

func _set_height(g:Vector2i,ratio:float)->void:
	if _doors.has(g):
		_arch_scale(g,ratio)
		return
	var slot:Dictionary
	var mmi:MultiMeshInstance3D
	if world._special_wall_slot.has(g):
		slot=world._special_wall_slot[g]
		mmi=slot.mm
	elif world._tile_vis_slot.has(g):
		slot=world._tile_vis_slot[g]
		if int(slot.kind)!=1:return
		mmi=world._get_vis_mm(slot.kind,slot.bi,slot.los)
	else:return
	var xf:Transform3D=slot.xf
	xf.basis.y*=ratio
	xf.origin.y*=ratio
	mmi.multimesh.set_instance_transform(slot.idx,xf)
	for record in _offsets.get(g,[]):
		var id:String=record[0]
		var i:int=record[1]
		var tr:Transform3D=_pools[id][i]
		tr.origin.y*=ratio
		if id!="Coping":tr.basis.y*=ratio
		var m:MultiMeshInstance3D=_batches[id]
		m.multimesh.set_instance_transform(i,tr)
	_sconce(g,ratio)

func _sconce(g:Vector2i,ratio:float)->void:
	if world._wall_torches.has(g):
		var td:Dictionary=world._wall_torches[g]
		var nd:Node3D=td.node
		if is_instance_valid(nd):
			nd.position.y=1.24*ratio
			nd.scale.y=ratio

# Pools are shared across branches. Keep the original torch power for other
# tilesets and for a torch carried by the player.
func uses_sconce(td:Dictionary)->bool:
	return _active and td.has("wall_wp") and td.get("tkey","")!="__HERO__"

func sconce_height(td:Dictionary)->float:
	if not _active or _lowered.is_empty() or not td.has("wall_wp"):return 1.
	return float(_lowered.get(world.world_to_grid(td.wall_wp),1.))

func _undo_cut()->void:
	for g in _lowered:_set_height(g,1.)
	_lowered.clear()

# A camera can be much shallower over a far creature than over the hero.
# Trace its lower silhouette against slightly expanded wall footprints. Compute
# clearance at the entry face, including oblique corner crossings. Only nearby
# already-drawn masonry is eligible. No changes to DCSS vision or collisions.
func _open_view(point:Vector3,eye:Vector3,height:float,targets:Dictionary)->void:
	var start:=Vector2(point.x,point.z)
	var diff:=Vector2(eye.x,eye.z)-start
	var dist:=diff.length()
	if dist<.48:return
	var dir:=diff/dist
	var low:=maxf(.12,minf(height*.185,.325))+point.y
	var rise:=maxf(.08,(eye.y-low)/dist)
	var reach:=minf(dist,minf(7.1,3.03/rise))
	var end:=start+dir*reach
	var ax:=1./(dir.x if absf(dir.x)>.00001 else .00001)
	var az:=1./(dir.y if absf(dir.y)>.00001 else .00001)
	var spread:=clampf(.31+height*.105,.37,.58)
	var walk:=TILE*.5+spread
	var min_x:=ceili((minf(start.x,end.x)-walk-.44)/TILE)
	var max_x:=floori((maxf(start.x,end.x)+walk+.44)/TILE)
	var min_z:=ceili((minf(start.y,end.y)-walk-.44)/TILE)
	var max_z:=floori((maxf(start.y,end.y)+walk+.44)/TILE)
	for z in range(min_z,max_z+1):
		for x in range(min_x,max_x+1):
			var g:=Vector2i(x,z)
			var arbor:=_canopy.has(g)
			var frame:=_doors.has(g)
			if not _exposed.has(g):
				var slot:Dictionary=world._tile_vis_slot.get(g,{})
				if int(slot.get("kind",-1))!=1 and not world._special_wall_slot.has(g):continue
				# A fog wall can still have an opaque MultiMesh slot. Only its
				# presentation height changes, never the survey or the cell.
			var q:=Vector2(x*TILE,z*TILE)-start
			var forward:=dir.dot(q)
			if forward<.1 and not frame:continue
			var pad:=walk+(.44 if arbor else 0.)
			var head:=2.95 if arbor else (2.35 if frame else _height+.15)
			var near_x:=q.x*ax-absf(ax)*pad
			var near_z:=q.y*az-absf(az)*pad
			var entry:=maxf(0.,maxf(near_x,near_z))
			var exit_dist:=minf(reach,minf(q.x*ax+absf(ax)*pad,q.y*az+absf(az)*pad))
			if entry>=exit_dist:continue
			var cut:=clampf((low+entry*rise-.093)/head,.092,1.)
			var amount:=smoothstep(.0,.25,exit_dist-entry)
			if not frame:amount*=smoothstep(.1,.54,forward)
			var ratio:=lerpf(1.,cut,amount)
			if ratio<.995:targets[g]=minf(ratio,float(targets.get(g,1.)))

func _reveal_hero(delta:float,center:Vector2i)->void:
	if world.is_first_person() or world.is_top_down():
		if not _lowered.is_empty():_undo_cut()
		return
	var hero:Vector3=world._hero_world_pos
	var to_cam:Vector3=world._cam.global_position-hero
	var ray:=Vector2(to_cam.x,to_cam.z).normalized()
	var side:=Vector2(-ray.y,ray.x)
	var sm:=1.-exp(-delta*20.)
	var targets:Dictionary={}
	var pitch:=clampf(tan(deg_to_rad(world._cam_pitch)),.39,1.8)
	for y in range(center.y-3,center.y+4):
		for x in range(center.x-3,center.x+4):
			var g:=Vector2i(x,y)
			if not _exposed.has(g):continue
			var offset:=Vector2(x*TILE-hero.x,y*TILE-hero.z)
			var fwd:=offset.dot(ray)
			var across:=absf(offset.dot(side))
			if _doors.has(g) and g==center:
				targets[g]=.09
				continue
			if fwd<.25 or across>2.68:continue
			var front:=smoothstep(.14,.92,fwd)*(1.-smoothstep(1.22,2.02,across))
			var projected:=clampf(((fwd-1.39)*pitch-.35)/_height,.105,1.)
			if _canopy.has(g):
				front=smoothstep(.02,.93,fwd)*(1.-smoothstep(1.11,2.68,across))
				projected=clampf(((fwd-2.19)*pitch-.27)/2.76,.145,1.)
			if _doors.has(g):
				front*=1.-smoothstep(.77,1.48,across)
				projected=clampf(((fwd-.94)*pitch-.39)/2.32,.09,1.)
			var t:=lerpf(1.,projected,front)
			if t<.998:targets[g]=t
	# Open a sightline for each visible combatant, including friendly flames.
	# A missing or stale actor must not expose the direction it moved in.
	var eye:Vector3=world._cam.global_position
	for mid in world._monsters:
		var md:Dictionary=world._monsters[mid]
		if md.get("is_plant",false) or world._missing_monsters.has(mid) or world._dying_monsters.has(mid):continue
		var grid:Vector2i=md.grid
		if grid.distance_squared_to(center)>154:continue
		var cell:Dictionary=world.cells.get(grid,{})
		if int(cell.get("hv",0))!=2 or not cell.get("hm") is Dictionary:continue
		var cid:=int(cell.hm.get("id",0))
		if cid!=0 and cid!=int(mid):continue
		var point:Vector3=md.pos
		if world._cam.is_position_behind(point):continue
		_open_view(point,eye,float(md.height),targets)
	world._relic.corridor(self,eye,targets)
	for tree_pos in _grove:
		if tree_pos.distance_squared_to(center)>16: continue
		var v:=Vector2(tree_pos.x*TILE-hero.x,tree_pos.y*TILE-hero.z)
		var distance:=v.dot(ray)
		var shrink:=smoothstep(.25,.92,distance)*(1.-smoothstep(.51,1.57,absf(v.dot(side))))*(1.-smoothstep(2.45,4.36,distance))
		var record:Array=_grove[tree_pos]
		var tree:Transform3D=record[2]
		tree.basis.y*=1.-.78*shrink
		_batches[record[0]].multimesh.set_instance_transform(record[1],tree)
	for g in _lowered:
		if not targets.has(g):targets[g]=1.
	for g in targets:
		var current:=float(_lowered.get(g,1.))
		var frac:=lerpf(current,float(targets[g]),sm if float(targets[g])<current else 1.-exp(-delta*10.5))
		if absf(frac-float(targets[g]))<.003: frac=float(targets[g])
		if current!=frac:_set_height(g,frac)
		if frac<.999:_lowered[g]=frac
		else:_lowered.erase(g)

# On the entrance seal, present the idle character in three-quarter view until
# the first action. Do not modify aiming, movement vectors or first-person yaw.
func idle_facing(heading:float,speed:float) -> float:
	if not _active:return heading
	if _arrival_ready and _seal!=INVALID:
		_arrival_ready=false
		_arrival_pose=world._dcss_grid==_seal
	if not _arrival_pose:return heading
	if world._dcss_grid!=_seal or world.hero_dead or world.is_first_person() or world._hero_mark_active or world._hero_atk_active or world._hero_attack_t>0. or world.preview_tile.x != -9999 or speed>.27:
		_arrival_pose=false
		return heading
	return .20

func framed_distance(distance:float,delta:float)->float:
	var inset:=0.
	if _arrival_pose and world.cam_preset==0 and not world.camera_locked and absf(world._goal_dist-8.45)<.001 and _seal!=INVALID:
		inset=1.15 if world._explored_cells.size()<28 else .58
	_arrival_zoom=lerpf(_arrival_zoom,inset,1.-exp(-delta*6.2))
	return maxf(distance-_arrival_zoom,2.8)

func tick(delta:float) -> void:
	if not _active or not world._hero_initialized:return
	var hero:Vector3=world._hero_world_pos
	var g:Vector2i=world.world_to_grid(hero)
	_phase=fmod(_phase+delta,TAU*10.)
	_stones[0].set_shader_parameter("hero",Vector2(hero.x,hero.z) if not world.hero_dead else Vector2(-100.,-100.))
	_tight=lerpf(_tight,_tight_goal,1.-exp(-delta*5.17))
	# A lower viewpoint catches stronger reflections. Lower the lantern as
	# the camera descends to keep the metal and silk highlights legible.
	var near_lamp:=1.-smoothstep(4.43,5.88,world._cam.global_position.y)
	_aura.omni_range=4.47+_tight*.53-near_lamp*.43
	var zot_trim:=0.78 if realms.current==9 else 1.0
	_aura.light_energy=(1.87+_tight*.13-near_lamp*.24)*zot_trim
	var near_view:=near_lamp*smoothstep(2.33,3.45,world._cam.global_position.y)
	_sun.light_energy=(1.11+_tight*.53-near_lamp*.116-near_view*.144)*zot_trim
	_altar_light.light_energy=3.05-.46*near_lamp
	_aura.position=hero+world._cam.global_basis.x*1.18+Vector3.UP*1.43+world._cam.global_basis.z*1.46
	_hero_pool.visible=not world.is_first_person() and not world.hero_dead and _hero_pool.is_inside_tree()
	_hero_pool.position=hero+Vector3.UP*.96-world._cam.global_basis.z*.52
	_dust.position=hero+Vector3.UP*1.4
	_veil.position=Vector3(hero.x,2.44,hero.z)
	if world._cam.global_position.y<2.86:_veil.visible=false
	elif not world.is_first_person():_veil.visible=true
	_wait-=delta
	if _last_mode!=world.cam_preset or _origin.distance_squared_to(g)>=9 or (_refresh and _wait<=0.):
		_fill(g)
		_wait=.13
	_reveal_hero(delta,g)
	_tread(delta)
	realms.tick(delta,hero,g)
	_breeze.tick(delta,hero,world.is_top_down() or realms.reduced)
	_animate_lamps()
	if _altar.visible:
		var dist:=Vector2(hero.x-_altar.position.x,hero.z-_altar.position.z).length()
		var amount:=smoothstep(.78,1.96,dist)
		_awaken=lerpf(_awaken,1.-smoothstep(1.05,3.35,dist),1.-exp(-delta*3.2))
		var discovered:=int(world.cells.get(_seal,{}).get("hv",0))==2
		_orbit.visible=not world.is_top_down() and not world.is_first_person() and discovered
		if _orbit.visible:
			_stars.set_shader_parameter("awaken",_awaken)
		_device.visible=amount>.015 and not world.is_top_down() and discovered
		if _device.visible:
			_device.position=Vector3(0.,.39+.53*amount+.09*sin(_phase*1.9),0.)
			_device.scale=Vector3.ONE*amount
			_device.rotation=Vector3(-.36+.18*sin(_phase*1.6),.45+.65*sin(_phase*.7),.24*sin(_phase*.9))
			_meridian.rotation.z=_phase*.3
	for i in _glows.size():
		var glow:=_glows[i]
		var show_it:bool=i<world._torch_cached_scored.size() and not world.is_top_down()
		if show_it:
			var td:Dictionary=world._torch_cached_scored[i][1]
			var pos:Vector3=td.flame_pos
			show_it=td.get("energy_mul",1.)>.16 and (int(td.get("vis",2))>0 or td.get("tkey","")=="__HERO__")
			pos.y*=sconce_height(td)
			glow.position=pos+Vector3.UP*.11
		glow.visible=show_it


func _lantern(g:Vector2i,p:Vector3,col:Color,energy:float)->void:
	if int(world.cells.get(g,{}).get("hv",0))==2:
		_lights_at.append({"at":p,"g":g,"tint":col,"power":energy})

func _position_lights(center:Vector2i)->void:
	_lights_at.sort_custom(func(a:Dictionary,b:Dictionary):return center.distance_squared_to(a.g)<center.distance_squared_to(b.g))
	for i in _lamps.size():
		var glow:=_lamps[i]
		if i>=_lights_at.size():
			glow.hide()
			continue
		var detail:=_lights_at[i]
		glow.position=detail.at
		var m:ShaderMaterial=(glow.mesh as QuadMesh).material
		m.set_shader_parameter("tint",detail.tint)
		m.set_shader_parameter("energy",detail.power)
	# Keep the moving light shaft rooted at the same point as the projected glass.
	var anchor:=Vector2(_seal)*TILE if _seal!=INVALID else Vector2.ZERO
	anchor+=Vector2(-2.44,4.37)
	var uv:=(Vector2(center)*TILE-anchor).rotated(.54)
	var closest:=Vector2(roundf(uv.x/17.)*17.,roundf(uv.y/12.2)*12.2)
	var pool:=anchor+closest.rotated(-.54)
	var g:=Vector2i((pool/TILE).round())
	var on:bool=not world.is_first_person() and not world.is_top_down() and int(world.cells.get(g,{}).get("hv",0))==2 and _paved(g)
	for i in _accents.size():
		var beam:=_accents[i]
		beam.visible=on
		if not on:continue
		beam.position=Vector3(pool.x+1.61+(i-1)*.44,2.72,pool.y-.94+i*.26)
		(beam.mesh as QuadMesh).size.x=[3.78,.5,.216][i]

func _animate_lamps()->void:
	for i in mini(_lights_at.size(),_lamps.size()):
		var light:=_lamps[i]
		var g:Vector2i=_lights_at[i].g
		light.visible=not _lowered.has(g) and not world.is_top_down() and _origin.distance_squared_to(g)<49

# Mark only the floor pieces built by _engrave(). Never infer an aisle
# from unseen terrain or select the material by the current camera angle.
func tread_surface(g:Vector2i)->String:
	if not _active:return ""
	if _runners.has(g):return "velvet"
	if _inlay_radius>0. and _seal!=INVALID and float(g.distance_squared_to(_seal))*TILE*TILE<_inlay_radius*_inlay_radius:
		return "bronze"
	return ""

func footfall(foot:Vector3,dir:Vector2,wet:bool)->void:
	var at:=Vector2(foot.x,foot.z)
	if not realms.reduced:_breeze.kick(at,dir,wet,world.hero_can_fly or world.is_top_down())
	if not world.hero_can_fly and not world.is_top_down():realms.footfall(at)
	var g:Vector2i=world.world_to_grid(foot)
	var surface:=tread_surface(g)
	if surface!="" and not world.hero_can_fly:
		_pulse=Vector4(at.x,at.y,0.,1. if g==_seal else .56)
	_foot1=_foot0
	_foot0=Vector4(at.x,at.y,0.,1. if wet else .26)

func _tread(delta:float)->void:
	if _pulse.z<1.25:
		_pulse.z=minf(1.26,_pulse.z+delta)
		for m in _tread_materials:m.set_shader_parameter("contact_pulse",_pulse)
	_foot0.z=minf(_foot0.z+delta,1.28)
	_foot1.z=minf(_foot1.z+delta,1.28)
	_stones[0].set_shader_parameter("foot0",_foot0)
	_stones[0].set_shader_parameter("foot1",_foot1)
