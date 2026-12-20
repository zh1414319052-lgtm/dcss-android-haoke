extends RefCounted

# Keep the GLES programs and small immutable meshes resident on the world.
# Only the mutable colour, transform and progress belong to a single impact.
const Slash=preload("res://shaders/slash_arc.gdshader")
const LIMITS:={"arc":8,"burst":12,"drop":36,"stain":24}
var world:Node3D
var _stocks:Dictionary={"arc":[],"burst":[],"drop":[],"stain":[]}
var snare:=preload("res://scripts/ember_snare.gd").new()
var _missiles:Dictionary={}
var _fletching:ArrayMesh
var _glint:StandardMaterial3D
var _paint:Dictionary={}
var _light:StandardMaterial3D
var _orb:QuadMesh

func setup(w:Node3D)->void:
	world=w
	var arc:=ShaderMaterial.new()
	arc.shader=Slash
	arc.set_shader_parameter("streak_tex",w._tex_vfx_streak)
	var flare:=StandardMaterial3D.new()
	flare.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flare.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	flare.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	flare.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	flare.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	flare.albedo_texture=w._tex_vfx_star if w._tex_vfx_star else w._tex_vfx_burst
	_light=flare.duplicate() as StandardMaterial3D
	_light.albedo_texture=w._tex_vfx_orb if w._tex_vfx_orb else w._tex_vfx_vortex
	_orb=_quad(.72,.72)
	var stain:=StandardMaterial3D.new()
	stain.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	stain.albedo_texture=w._tex_blood_stain
	stain.roughness=.57
	stain.metallic_specular=.13
	stain.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	var drop:=StandardMaterial3D.new()
	drop.roughness=.25
	_paint={"arc":arc,"burst":flare,"drop":drop,"stain":stain}
	_arrows(w)
	if w._is_mobile_perf:_prepare()

func _quad(a:float,b:float)->QuadMesh:
	var q:=QuadMesh.new()
	q.size=Vector2(a,b)
	return q

func _part(mesh:Mesh,mat:Material,pos:=Vector3.ZERO,rot:=Vector3.ZERO)->Array:
	return [mesh,mat,Transform3D(Basis.from_euler(rot),pos)]

func _shaft(a:float,b:float,h:float)->CylinderMesh:
	var s:=CylinderMesh.new()
	s.top_radius=a
	s.bottom_radius=b
	s.height=h
	s.radial_segments=6
	return s

func _arrows(w:Node3D)->void:
	var stone:=StandardMaterial3D.new()
	stone.albedo_color=Color(.68,.70,.74)
	stone.roughness=.55
	stone.emission_enabled=true
	stone.emission=Color(.32,.34,.38)
	var sphere:=SphereMesh.new()
	sphere.radius=.095
	sphere.height=.19
	sphere.radial_segments=10
	sphere.rings=6
	var thread:=StandardMaterial3D.new()
	thread.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	thread.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	thread.cull_mode=BaseMaterial3D.CULL_DISABLED
	var wood:=stone.duplicate() as StandardMaterial3D
	wood.albedo_color=Color(.82,.64,.38)
	wood.emission=Color(.36,.28,.14)
	var steel:=StandardMaterial3D.new()
	steel.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	steel.albedo_color=Color(1.,.96,.82)
	var quill:=steel.duplicate() as StandardMaterial3D
	quill.cull_mode=BaseMaterial3D.CULL_DISABLED
	quill.albedo_color=Color(.96,.28,.20)
	var tail:=thread
	tail.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	tail.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	tail.albedo_texture=w._tex_spark_needle if w._tex_spark_needle else w._tex_vfx_streak
	tail.albedo_color=Color(1.8,1.55,.95,.82)
	_glint=thread.duplicate() as StandardMaterial3D
	_glint.vertex_color_use_as_albedo=true
	_glint.vertex_color_is_srgb=true
	_glint.albedo_texture=null
	_glint.albedo_color=Color(1.0,1.0,1.0,1.)
	_fletching=_flight_mesh()
	var ribbon:=_quad(.20,1.05)
	var feather:=_quad(.18,.22)
	_missiles.stone=[_part(sphere,stone)]
	_missiles.net=[_part(snare.airborne(),snare.fabric())]
	for line in [["arrow",.86,.022],["bolt",.62,.026],["dart",.44,.018],["javelin",1.32,.028]]:
		var h:float=line[1]
		var r:float=line[2]
		_missiles[line[0]]=[_part(_shaft(r*.85,r,h),wood),
			_part(_shaft(.002,r*2.2,.19),steel,Vector3.UP*(h*.5+.08)),
			_part(feather,quill,Vector3.UP*(-h*.5+.08))]
	for key in _missiles:
		if key=="net":continue
		for yaw in [0.,PI*.5]:
			_missiles[key].append(_part(ribbon,tail,Vector3.DOWN*.32,Vector3.UP*yaw))

func _new_part(mesh:Mesh,mat:Material)->MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.mesh=mesh
	part.material_override=mat
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part

# One depth-tested surface. The shaft points along +Y. A pair of warm
# tapered streaks with a feathered edge makes a distant arrow legible even
# over moss, without a screen-space line piercing the foreground walls.
static func _flight_mesh()->ArrayMesh:
	var pts:=PackedVector3Array()
	var colors:=PackedColorArray()
	var idx:=PackedInt32Array()
	var widths:=[-.235,-.051,-.020,.020,.051,.235]
	var inks:=[Color("ff7d2800"),Color("ffad4581"),Color("fff8caee"),Color("fff8caee"),Color("ffad4581"),Color("ff7d2800")]
	for axis:Vector3 in [Vector3.RIGHT,Vector3.FORWARD]:
		for section in [Vector3(0.,.50,.0),Vector3(.085,1.,1.),Vector3(.28,.61,.87),Vector3(.76,.33,.42),Vector3(1.,.027,0.)]:
			var start:=pts.size()
			for j in widths.size():
				pts.append(axis*float(widths[j])*section.y-Vector3.UP*section.x)
				var ink:Color=inks[j]
				ink.a*=section.z
				colors.append(ink)
				if j==0 or section.x<=0.:continue
				var i:=start+j
				var h:=i-widths.size()
				idx.append_array(PackedInt32Array([h-1,h,i,i,i-1,h-1]))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=pts
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func arrow(holder:Node3D,kind:String,bright:=false)->MeshInstance3D:
	var long_flight:=bright and kind in ["arrow","javelin","bolt","dart"]
	for item in _missiles.get(kind,_missiles.arrow):
		if long_flight and item[0] is QuadMesh and item[1].blend_mode==BaseMaterial3D.BLEND_MODE_ADD:continue
		var node:=_new_part(item[0],item[1])
		node.transform=item[2]
		holder.add_child(node)
	if not long_flight:return null
	var plume:=_new_part(_fletching,_glint)
	plume.position.y=-.29
	plume.hide()
	holder.add_child(plume)
	return plume

func orb(holder:Node3D,col:Color)->void:
	var paint:=_light.duplicate() as StandardMaterial3D
	paint.albedo_color=Color(col.r*2.5,col.g*2.5,col.b*2.5,1.)
	holder.add_child(_new_part(_orb,paint))

func take(kind:String,parent:Node3D=null)->MeshInstance3D:
	var stock:Array=_stocks[kind]
	var item:MeshInstance3D
	if parent==null and not stock.is_empty():
		item=stock.pop_back()
		item.transform=Transform3D.IDENTITY
		item.show()
		return item
	var mesh:Mesh
	match kind:
		"arc":mesh=world._mesh_crescent_slash
		"burst":mesh=QuadMesh.new()
		"drop":mesh=world._mesh_blood_drop
		"stain":mesh=PlaneMesh.new()
	item=_new_part(mesh,_paint[kind].duplicate() as Material)
	if parent==null:world._vfx_root.add_child(item)
	else:parent.add_child(item)
	return item

func release(kind:String,item:MeshInstance3D)->void:
	if not is_instance_valid(item):return
	var stock:Array=_stocks[kind]
	if stock.size()>=LIMITS[kind] or item.get_parent()!=world._vfx_root:
		item.queue_free()
	else:
		item.hide()
		stock.append(item)

# Prime under the opaque title. Reuse the four real renderables on the
# first hit. Never pause first exploration to load combat-only materials.
func _prepare()->void:
	var w:=world
	var samples:=Node3D.new()
	samples.name="MaterialPrimer"
	w._cam.add_child(samples)
	samples.position=Vector3(0.,0.,-1.36)
	samples.scale=Vector3.ONE*.021
	var first:Dictionary={}
	for k in _paint:
		var part:=take(k)
		first[k]=part
		part.global_transform=samples.global_transform
		if k=="stain":
			part.rotate_object_local(Vector3.RIGHT,PI*.5)
		if k=="arc":
			(part.material_override as ShaderMaterial).set_shader_parameter("progress",.35)
	RenderingServer.frame_post_draw.connect(_retire.bind(first),CONNECT_ONE_SHOT)
	for k in ["arrow","stone","net"]:arrow(samples,k)
	samples.add_child(_new_part(_fletching,_glint))
	var empty:=_light.duplicate() as StandardMaterial3D
	empty.albedo_color=Color.TRANSPARENT
	samples.add_child(_new_part(_orb,empty))
	samples.add_child(_new_part(_quad(1.,1.),w._axe_trail_mat))
	samples.add_child(_new_part(w._move_marker.mesh,w._move_marker.material_override))
	samples.add_child(_new_part(w._mesh_top_ring,w._mat_top_ring_hostile))
	# GLES uses distinct programs for an instanced overlay, a mesh in the
	# shadow of an omni light and an unlit sample. Use the actual render state.
	var v:Node3D=w._vault
	var e:RefCounted=v.realms.echoes
	for src:MultiMeshInstance3D in [e._mesh[0],e._wake,w._clash._rings,w._clash._dust,
			v._breeze._leaves,v.realms._air,v._batches.Oculus,v._batches.Finch]:
		_prime_batch(samples,src,src.material_override)
	_prime_batch(samples,w._mm_b_floor_los[0],v._stones[0])
	for mat in [w._mat_torch_wood,w._mat_torch_bracket,w._mat_torch_body,w._mat_torch_core,w._mat_torch_ember]:
		samples.add_child(_new_part(_orb,mat))
	var lamp:=OmniLight3D.new()
	lamp.omni_range=.43
	lamp.shadow_enabled=true
	lamp.omni_shadow_mode=OmniLight3D.SHADOW_CUBE
	lamp.light_energy=.04
	lamp.position=Vector3(0.,3.,6.)
	samples.add_child(lamp)
	RenderingServer.frame_post_draw.connect(samples.queue_free,CONNECT_ONE_SHOT)

func _prime_batch(samples:Node3D,src:MultiMeshInstance3D,mat:Material)->void:
	var layer:=MultiMeshInstance3D.new()
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=src.multimesh.use_colors
	mm.use_custom_data=src.multimesh.use_custom_data
	mm.mesh=src.multimesh.mesh
	mm.instance_count=1
	mm.set_instance_transform(0,Transform3D.IDENTITY)
	if mm.use_colors:mm.set_instance_color(0,Color.WHITE)
	if mm.use_custom_data:mm.set_instance_custom_data(0,Color(.4,.4,0.,0.))
	layer.multimesh=mm
	layer.material_override=mat
	layer.cast_shadow=src.cast_shadow
	samples.add_child(layer)

func _retire(first:Dictionary)->void:
	if not is_instance_valid(world):return
	for k in first:release(k,first[k])
