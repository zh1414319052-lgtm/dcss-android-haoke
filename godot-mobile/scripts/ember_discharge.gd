extends MeshInstance3D
## A short light filament to a real spell impact, never a trajectory preview.
## Bounded split branches share a single mesh and material per reported hit.
const FLASH=preload("res://shaders/ember_lightning.gdshader")
var ink:ShaderMaterial
var _rng:=RandomNumberGenerator.new()
var _pts:=PackedVector3Array()
var _dirs:=PackedVector3Array()
var _uv:=PackedVector2Array()
var _colors:=PackedColorArray()
var _indices:=PackedInt32Array()

func _thread(line:PackedVector3Array,start:float,finish:float,thickness:float,light:float)->void:
	for i in line.size():
		var u:=float(i)/(line.size()-1)
		var weight:=thickness*lerpf(.93,.46 if thickness<.94 else .88,u)
		var tangent:=(line[mini(line.size()-1,i+1)]-line[maxi(0,i-1)]).normalized()
		var k:=_pts.size()
		for side in 2:
			_pts.append(line[i])
			_dirs.append(tangent)
			_uv.append(Vector2(lerpf(start,finish,u),float(side)))
			_colors.append(Color(weight,light,0.,1.))
		if i>0:_indices.append_array(PackedInt32Array([k-2,k-1,k,k-1,k+1,k]))

func form(origin:Vector3,impact:Vector3,seed0:int)->void:
	top_level=true
	position=origin
	_rng.seed=seed0
	var axis:=impact-origin
	var d:=axis.length()
	var right:=axis.cross(Vector3.UP).normalized()
	if right.length_squared()<.5:right=Vector3.RIGHT
	var up:=right.cross(axis).normalized()
	var count:=clampi(ceili(d*3.35),6,45)
	var line:=PackedVector3Array([Vector3.ZERO])
	var swing:=minf(.245,.06*d)
	for i in range(1,count):
		var f:=float(i)/float(count)
		var scale:=swing*(.45+.55*sin(f*PI))
		var r0:=right*(sin(f*11.)*.83+_rng.randf_range(-1.,1.))
		var r1:=up*(.53+sin(f*17.)*.55+_rng.randf_range(-.76,.88))
		line.append(axis*f+(r0+r1)*scale)
	line.append(axis)
	_thread(line,0.,1.,1.,1.)
	for i in range(2,count-1,5):
		var a:=line[i]
		var length:=minf(d*.28,_rng.randf_range(.52,1.33))
		var delta:=(right*_rng.randf_range(-1.05,1.05)+up*_rng.randf_range(-.52,1.03)+axis.normalized()*.45).normalized()*length
		var e:=PackedVector3Array([a])
		for j in range(1,6):
			e.append(a+delta*(j*.2)+right*_rng.randf_range(-.083,.083)+up*_rng.randf_range(-.09,.12))
		var t:=float(i)/count
		_thread(e,t,minf(1.,t+.17),.53,.76)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=_pts
	arrays[Mesh.ARRAY_NORMAL]=_dirs
	arrays[Mesh.ARRAY_TEX_UV]=_uv
	arrays[Mesh.ARRAY_COLOR]=_colors
	arrays[Mesh.ARRAY_INDEX]=_indices
	var surface:=ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh=surface
	custom_aabb=surface.get_aabb().grow(.46)
	ink=ShaderMaterial.new()
	ink.shader=FLASH
	material_override=ink
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin=.4

func follow(t:float,quiet:bool)->void:
	visible=not quiet
	if visible:ink.set_shader_parameter("travel",clampf(t,0.,1.))
