extends RefCounted
## Simple isolated light box for an inventory model. No game camera, timers,
## input processing, global lights or persistent rendering work.
const Armory=preload("res://scripts/ember_armory.gd")
const Catalogue=preload("res://scripts/hero_weapon_catalog.gd")

static func for_row(row:Dictionary)->Dictionary:
	if row.is_empty():return {}
	var name0:=str(row.get("en",""))
	var cls:=int(row.get("base",-1))
	if name0.is_empty() or cls==9:name0=str(row.get("name",""))
	if name0.is_empty():return {}
	return Catalogue.display_spec(cls,name0)

static func studio(scene:Node3D,extent:float,background:=false)->void:
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR if background else Environment.BG_CLEAR_COLOR
	env.background_color=Color("0b1929")
	var box:=WorldEnvironment.new()
	box.environment=env
	scene.add_child(box)
	var eye:=Camera3D.new()
	eye.projection=Camera3D.PROJECTION_ORTHOGONAL
	eye.size=extent
	eye.position=Vector3(0.,0.,12.)
	scene.add_child(eye)
	eye.current=true

static func bounds(root:Node3D)->AABB:
	var pieces:Array[AABB]=[]
	for ch in root.get_children():Armory._expand(ch,Transform3D.IDENTITY,pieces)
	if pieces.is_empty():return AABB()
	var box:=pieces[0]
	for b in pieces:box=box.merge(b)
	return box

static func prepare(model:Node3D,size:float)->void:
	var bb:=bounds(model)
	var factor:=size/maxf(.001,bb.size[bb.size.max_axis_index()])
	model.scale=Vector3.ONE*factor
	model.position=-bb.get_center()*factor

static func camera_pose(spec:Dictionary)->Vector3:
	var key:=str(spec.key)
	var yaw:=-17.
	var lean:=24.
	var pitch:=7.
	match key:
		"bow","longbow":lean=-19.
		"quiver":lean=16.
		"flail","heavy_flail","whip","sling":lean=9.
		"club","spiked","giant_club","mace","great_mace","star":lean=33.
		"handcannon":lean=56.
		"stones","darts","boomerang","net":pitch=21.
		"javelin":
			pitch=12.
			lean=-24.
		"hand_axe":lean=41.
		"axe":lean=-17.
		"greatsword":lean=3.
		"hat","boots","helm","hood","leather","scale","plate","robe","gloves","mantle","focus","buckler","tower","kite":lean=0.
		"crossbow":lean=28.
		"ring":
			lean=-16.
			pitch=33.
		"amulet":lean=2.
		"wand":lean=33.
	if spec.get("flip",false):lean+=180.
	return Vector3(pitch,yaw,-lean)

const Metal=preload("res://shaders/ember_metal.gdshader")
static func dress(node:Node,sheen:=0.)->void:
	if node is MeshInstance3D and node.mesh!=null:
		var mesh:Mesh=node.mesh
		for i in mesh.get_surface_count():
			var old:Material=node.get_active_material(i)
			var mat:=ShaderMaterial.new()
			mat.shader=Metal
			if sheen>0.:mat.set_shader_parameter("sheen",sheen)
			var has_color:bool=(mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_COLOR)!=0
			mat.set_shader_parameter("painted",has_color)
			if old is StandardMaterial3D:
				mat.set_shader_parameter("pigment",old.albedo_color)
				if old.albedo_texture!=null:mat.set_shader_parameter("skin",old.albedo_texture)
				mat.set_shader_parameter("polished",clampf((1.-old.roughness)*.85+old.metallic,.08,1.))
			node.set_surface_override_material(i,mat)
	for ch in node.get_children():dress(ch,sheen)

# A cached mesh may be in the hero and preview at once. Detach preview-only
# material RIDs before freeing the viewport during a same-frame equipment swap.
static func release(model:Node)->void:
	if model is MeshInstance3D and model.mesh!=null:
		for i in model.mesh.get_surface_count():model.set_surface_override_material(i,null)
	for child in model.get_children():release(child)
