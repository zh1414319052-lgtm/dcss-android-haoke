extends RefCounted
## A public status on the player, never a guess at which creature is holding them.
enum { FREE, GRIPPED, ROOTS, HANDS }
const LABELS:=["","被缠绕","树根缠身","鬼手缠身"]
const LINKS:=22
const SEGMENTS:=14
const SIDES:=6
var state:=FREE
var world:Node
var chain:MeshInstance3D
var _clock:=0.
var _age:=0.

static func read(statuses:Array)->int:
	for st in statuses:
		if not st is Dictionary or st.get("light","")!="Constr":continue
		match str(st.get("text","")):
			"constricted (roots)":return ROOTS
			"constricted (zombie hands)":return HANDS
		return GRIPPED
	return FREE

func setup(w:Node)->void:
	world=w
	chain=MeshInstance3D.new()
	chain.name="Constriction"
	chain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chain.hide()
	world.add_child(chain)

func clear()->void:
	state=FREE
	_clock=0.
	_age=0.
	if chain:chain.hide()

func sync(statuses:Array,live:bool)->void:
	var kind:=read(statuses)
	if kind==FREE:
		clear()
		return
	if state!=kind:
		_age=0. if live else 1.
		_clock=0.
	state=kind

func tick(dt:float)->void:
	if state==FREE:return
	_age=minf(_age+dt,1.)
	if world.hero_dead or not world._hero_initialized or world.is_first_person() or not world.is_visible_in_tree():
		chain.hide()
		return
	if chain.mesh==null:chain.mesh=_forge()
	var radius:=1.
	var angle:=0.
	if not world.reduced_motion:
		_clock=fmod(_clock+dt,24.)
		var snap:=1.-smoothstep(.0,.29,_age)
		var breath:=sin(_clock*TAU/2.)
		radius+=.21*snap+.022*breath
		angle=.24*snap+.035*breath
	chain.position=world._hero_world_pos
	chain.rotation.y=angle
	chain.scale=Vector3(radius,1.,radius)
	chain.show()

# Interlocking oval links, baked highlights and a dark bevel, one opaque draw.
# Nothing points into unknown cells. Only the slow tightening runs on idle.
static func _forge()->ArrayMesh:
	var vertices:=PackedVector3Array()
	var colors:=PackedColorArray()
	var triangles:=PackedInt32Array()
	var light:=Vector3(-.47,.88,.25).normalized()
	for j in LINKS:
		var t:=j/float(LINKS-1)
		var a:=t*TAU*1.56+.27
		var radial:=Vector3(cos(a),0.,sin(a))
		var tangent:=Vector3(-sin(a),.145,cos(a)).normalized()
		var up:=tangent.cross(radial)
		var center:=radial*(.465+.057*t)+Vector3.UP*(.19+.88*t)
		var twist:=-.22 if j%2==0 else 1.35
		var across:=up*cos(twist)+radial*sin(twist)
		var binormal:=across.cross(tangent)
		var base:=vertices.size()
		for k in SEGMENTS:
			var u:=k*TAU/float(SEGMENTS)
			var pt:=center+tangent*(.153*cos(u))+across*(.079*sin(u))
			var outer:=(tangent*(.079*cos(u))+across*(.153*sin(u))).normalized()
			for s in SIDES:
				var v:=s*TAU/float(SIDES)
				var normal:=outer*cos(v)+binormal*sin(v)
				var edge:=.5+.5*normal.dot(light)
				var plate:=Color("ffbe59") if j%5==0 else Color("f84236")
				var c:=Color("3c112f").lerp(plate,smoothstep(.09,.72,edge))
				c=c.lerp(Color("fff2bf"),smoothstep(.71,.99,edge))
				vertices.append(pt+normal*.027)
				colors.append(c)
				var n:=base+k*SIDES
				var m:=base+(k+1)%SEGMENTS*SIDES
				var p:=(s+1)%SIDES
				triangles.append_array([n+s,n+p,m+s,n+p,m+p,m+s])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=triangles
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mesh.surface_set_material(0,mat)
	return mesh
