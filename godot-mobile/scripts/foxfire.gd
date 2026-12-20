extends Node3D
## Original flame bodies for DCSS Foxfire. Each one is bound to its own
## monster id and disappears with the core entity, like other summons.
const FOX=preload("res://assets/ember/cinderfox.glb")
const COAT=preload("res://shaders/ember_fox.gdshader")
const AURA=preload("res://shaders/vault_radiance.gdshader")
var phase:=.0
var age:=.0
var little:Node3D
var halo:MeshInstance3D
var paint:ShaderMaterial
var quiet:=false
var pace:=0.

func prepare(id:int,steady:bool)->void:
	phase=float(posmod(id*73,197))*.03189
	quiet=steady

func _ready()->void:
	little=FOX.instantiate()
	add_child(little)
	paint=ShaderMaterial.new()
	paint.shader=COAT
	paint.set_shader_parameter("phase",phase)
	paint.set_shader_parameter("motion",0. if quiet else 1.)
	var shapes:=little.find_children("*","MeshInstance3D",true,false)
	if little is MeshInstance3D:shapes.append(little)
	for shape:MeshInstance3D in shapes:
		shape.material_override=paint
		shape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shape.extra_cull_margin=.18
	halo=MeshInstance3D.new()
	halo.mesh=QuadMesh.new()
	halo.mesh.size=Vector2(2.29,2.06)
	halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bright:=ShaderMaterial.new()
	bright.shader=AURA
	bright.set_shader_parameter("tint",Color("ff7521"))
	bright.set_shader_parameter("energy",.55)
	bright.set_shader_parameter("phase",phase)
	halo.material_override=bright
	add_child(halo)
	_process(0.)

func glide(speed:float,steady:bool)->void:
	pace=clampf(speed*.152,0.,1.)
	if quiet!=steady:
		quiet=steady
		paint.set_shader_parameter("motion",0. if quiet else 1.)

func _process(delta:float)->void:
	age+=delta
	var t:=phase+age*3.75
	var height:=0. if quiet else sin(t)*.078+.021*sin(t*2.41)
	var size:=.982 if quiet else lerpf(.42,.982,smoothstep(0.,.162,age))
	little.scale=Vector3.ONE*size
	little.rotation.x=0. if quiet else -.092+sin(t+1.45)*.056+pace*.144
	little.rotation.z=0. if quiet else .034*sin(t*.74)
	little.position.y=height+.725*(1.-size)
	halo.position=Vector3(0.,.815+height,-.156)
