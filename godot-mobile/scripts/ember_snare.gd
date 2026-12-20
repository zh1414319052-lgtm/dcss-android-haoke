extends RefCounted
## One indexed rope mesh in flight and one draped mesh shared between
## monsters. The projectile and the visible immobilisation status have
## independent lifetimes; an arriving projectile never entangles anything.
const N:=10
const LEVELS:=5
var _canvas:StandardMaterial3D
var _air:ArrayMesh
var _cover:ArrayMesh
var _pts:=PackedVector3Array()
var _col:=PackedColorArray()
var _idx:=PackedInt32Array()

func cord(a:Vector3,b:Vector3,r:float,colour:Color)->void:
	var f:=(b-a).normalized()
	var side:=f.cross(Vector3.UP if absf(f.y)<.97 else Vector3.RIGHT).normalized()*r
	var up:=side.cross(f)
	var off:=[up,side,-up,-side]
	var start:=_pts.size()
	for i in 4:
		var d:Vector3=off[i]
		var c:=colour*([1.32,1.04,.61,.84][i] as float)
		_pts.push_back(a+d)
		_pts.push_back(b+d)
		_col.push_back(c)
		_col.push_back(c)
		var s:=start+i*2
		var t:=start+((i+1)%4)*2
		_idx.append_array(PackedInt32Array([s,t,s+1,s+1,t,t+1]))

func weight(p:Vector3,r:float)->void:
	var start:=_pts.size()
	for d:Vector3 in [Vector3.UP*1.27,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK,Vector3.DOWN*1.27]:
		_pts.push_back(p+r*d)
		_col.push_back(Color("fff0bc") if d.y>0. else (Color("74462e") if d.y<0. else Color("dc9744")))
	for i in 4:
		var k:=start+1+i
		var k2:=start+1+(i+1)%4
		_idx.append_array(PackedInt32Array([start,k,k2,start+5,k2,k]))

func knot(layer:int,index:int,wrapped:bool)->Vector3:
	var angle:=(float(index)+.5*float(layer%2))*TAU/N
	var t:=float(layer)/LEVELS
	var d:=Vector3(cos(angle),0.,sin(angle))
	if wrapped:
		var radius:=sqrt(maxf(0.,1.-pow(t,2.8)))
		var y:=.99*t+(.011+sin(3.*angle)*.041)*(1.-t)
		return d*radius*(.98+.04*cos(3.*angle+t))+Vector3.UP*y
	var radius:=1.-t
	var y:=.30-.54*radius*radius+.074*sin(4.*angle)*radius
	return d*radius*(1.+.06*cos(4.*angle))+Vector3.UP*y

func _weave(wrapped:bool)->ArrayMesh:
	_pts.clear()
	_col.clear()
	_idx.clear()
	for i in N:
		var foot:=knot(0,i,wrapped)
		cord(foot,knot(0,i+1,wrapped),.035,Color("ffbe64"))
		weight(foot,.062)
		for level in LEVELS:
			var start:=knot(level,i,wrapped)
			var one:=knot(level+1,i,wrapped)
			cord(start,one,.022,Color("ebce8e"))
			if level+1<LEVELS:
				var two:=knot(level+1,i+(-1 if level%2==0 else 1),wrapped)
				cord(start,two,.022,Color("ffe1a2"))
	weight(knot(LEVELS,0,wrapped),.072)
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=_pts
	arr[Mesh.ARRAY_COLOR]=_col
	arr[Mesh.ARRAY_INDEX]=_idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	_pts=PackedVector3Array()
	_col=PackedColorArray()
	_idx=PackedInt32Array()
	return mesh

func fabric()->StandardMaterial3D:
	if not _canvas:
		_canvas=StandardMaterial3D.new()
		_canvas.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		_canvas.cull_mode=BaseMaterial3D.CULL_DISABLED
		_canvas.vertex_color_use_as_albedo=true
		_canvas.vertex_color_is_srgb=true
	return _canvas

func airborne()->ArrayMesh:
	if not _air:_air=_weave(false)
	return _air

static func fly(node:Node3D,basis0:Basis,at:Vector3,t:float,quiet:bool)->void:
	var size0:=.68 if quiet else lerpf(.22,.82,smoothstep(.0,.72,t))
	var fall:=.0 if quiet else 4.*t*(1.-t)
	node.position=at+Vector3.UP*.46*fall
	# A weighted rim unfurls, rotates and tips down relative to the path.
	var local:=Basis(Vector3.RIGHT,(-.12-.96*smoothstep(.50,1.,t)) if not quiet else -.32)
	if not quiet:local*=Basis(Vector3.UP,t*3.3)
	node.basis=(basis0*local).scaled_local(Vector3(size0,.68,size0))

func sync(md:Dictionary)->void:
	if not "net" in md.get("st",[]) or md.get("is_plant",false):
		clear(md)
		return
	if is_instance_valid(md.get("binding")):return
	if not _cover:_cover=_weave(true)
	var layer:=MeshInstance3D.new()
	layer.name="VisibleSnare"
	layer.mesh=_cover
	layer.material_override=fabric()
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.visible=false
	md.root.add_child(layer)
	md.binding=layer
	md.settle=0.

static func clear(md:Dictionary)->void:
	if is_instance_valid(md.get("binding")):
		md.binding.hide()
		md.binding.queue_free()
	md.erase("binding")
	md.erase("settle")

static func step(md:Dictionary,delta:float,live:bool,bolts:Array,quiet:bool)->void:
	var node:MeshInstance3D=md.binding
	if not live:
		node.hide()
		return
	var t:=float(md.settle)
	if t<=0.:
		for shot:Dictionary in bolts:
			if shot.get("woven",false) and shot.dg==md.grid and not shot.missed and not shot.blocked:
				node.hide()
				return
	if t>=1. and node.visible:return
	node.show()
	t=1. if quiet else minf(1.,t+delta*5.6)
	md.settle=t
	var h:=clampf(float(md.height)*1.09,.59,2.09)
	var r:=clampf(float(md.radius)*1.37+.103,.535,.875)
	var roll:=1.-smoothstep(.0,.91,t)
	var dip:=.058*sin(PI*t*2.)
	node.scale=Vector3(r*(1.+roll*.34),h*(1.-roll*.64-dip),r*(1.+roll*.34))
	node.position.y=.054+roll*(h*.67+.10)
	node.rotation.y=.34*roll
