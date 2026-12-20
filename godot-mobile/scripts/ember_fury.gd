extends RefCounted
## Presentation only. The original core owns the duration, HP and action rules.
const WARCRY=preload("res://assets/ember/foley/rage.wav")
enum { COLD, RUSH, FADING, SPENT }

var phase:=COLD
var slowed:=false
var w:Node
var _coil:MeshInstance3D
var _age:=0.
var _spark:=0.

func setup(world:Node)->void:
	w=world
	_coil=MeshInstance3D.new()
	_coil.name="BloodRush"
	_coil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_coil.hide()
	w.add_child(_coil)

func active()->bool:
	return phase==RUSH or phase==FADING

func clear()->void:
	phase=COLD
	slowed=false
	_age=0.
	_spark=0.
	if _coil:_coil.hide()

func caption()->String:
	match phase:
		RUSH:return "狂暴中　·　近战更强，行动加快"
		FADING:return "狂暴将尽　·　当心随后的迟缓"
		SPENT:return "狂暴冷却　·　行动迟缓" if slowed else "狂暴冷却　·　暂时无法再次发动"
	return ""

func sync(statuses:Array,live:bool)->void:
	var running:=active()
	phase=COLD
	slowed=false
	for st in statuses:
		if not st is Dictionary:continue
		match str(st.get("light","")):
			"Berserk":phase=FADING if "(expiring)" in str(st.get("text","")) else RUSH
			"-Berserk":
				if not active():phase=SPENT
			"Slow":slowed=true
	if not active():
		_coil.hide()
		return
	if running:return
	# A full state snapshot after a load includes current buffs. Resume the
	# quiet, steady part without replaying the initial percussion or flash.
	_age=0. if live else 1.
	_spark=0.
	if not live:return
	w._play_sfx(WARCRY,-6.5)
	if not _visible():return
	var foot:Vector3=w._hero_world_pos+Vector3.UP*.064
	w._clash._arc(foot,2,Color("ff7434"),2.66,.52,true,.96)
	for i in 21:
		var a:=TAU*i/21.
		var radial:=Vector3(cos(a),0.,sin(a))
		var v:=Vector3.UP*(2.35+.33*(i%6))+radial*.93+radial.cross(Vector3.UP)*1.32
		w._clash._add(foot+radial*.42,v,Color("ffb540") if i%3 else Color("ff4016"),.45+.073*(i%4),.046,4.4,.96,true)

func _visible()->bool:
	return w._hero_initialized and not w.hero_dead and not w.reduced_motion and not w.is_first_person() and w.is_visible_in_tree()

func tick(delta:float)->void:
	if not active():return
	_age+=delta
	if not _visible():
		_coil.hide()
		return
	if _coil.mesh==null:_coil.mesh=_weave()
	var pos:Vector3=w._hero_world_pos
	var scale_y:=.57 if phase==FADING else .93
	var swell:=maxf(.0,1.-_age/.6)
	var radius:=1.04+.18*swell+.025*cos(_age*4.74)
	_coil.position=pos
	_coil.rotation.y=-_age*2.31
	_coil.scale=Vector3(radius,scale_y+.64*swell+.071*sin(_age*5.77),radius)
	_coil.visible=w._grasp.state==0
	_spark-=delta
	if _spark<=.0:
		_spark=.147 if phase==FADING else .083
		var a:=_age*24.69
		var radial:=Vector3(cos(a),0.,sin(a))
		var v:=Vector3.UP*(1.91+.45*sin(_age*13.))+radial.cross(Vector3.UP)*.47
		w._clash._add(pos+radial*.58+Vector3.UP*.08,v,Color("ffb538"),.596,.033,1.36,.91,true)

# Two tapered ribbons. Each carries a hot filament and a translucent outer
# falloff. Depth-test the far half against the body and the dungeon walls.
func _weave()->ArrayMesh:
	var points:=PackedVector3Array()
	var colors:=PackedColorArray()
	var faces:=PackedInt32Array()
	var shades:=[Color("b30000",0.),Color("fe3305",.67),Color("ffc13e",.99),Color("ff4613",.71),Color("c71901",0.)]
	for side in 2:
		for j in 41:
			var s:=float(j)/40.
			var a:=PI*side+4.37*s
			var d:=Vector3(cos(a),0.,sin(a))
			var mid:=Vector3.UP*(.075+1.01*s*s)+(.716-.167*s+.033*sin(17.*s))*d
			var f:=pow(sin(PI*s),.62)
			var span:Vector3=(Vector3.UP*(.149+.156*s)+d*.082)*f
			var start:=points.size()
			for k in 5:
				var c:Color=shades[k]
				c.a*=f
				points.append(mid+span*float([-1.,-.22,0.,.124,1.][k]))
				colors.append(c)
				if j>0 and k>0:
					var i:=start+k
					faces.append_array([i-6,i-5,i-1,i-1,i-5,i])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=faces
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mesh.surface_set_material(0,mat)
	return mesh
