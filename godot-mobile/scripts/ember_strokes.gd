extends RefCounted
## Solid, feathered strokes for small untextured controls. Positions stay in
## canvas units. A wheel can be rotated without rebuilding its geometry.
var _pos:=PackedVector2Array()
var _color:=PackedColorArray()
var _index:=PackedInt32Array()

func _put(p:Vector2,c:Color)->void:
	_pos.append(p)
	_color.append(c)

func _quad(i:int,j:int,k:int,l:int)->void:
	_index.append_array(PackedInt32Array([i,j,k,i,k,l]))

func tri(a:Vector2,b:Vector2,c:Vector2,tint:Color)->void:
	var i:=_pos.size()
	_put(a,tint)
	_put(b,tint)
	_put(c,tint)
	_index.append_array(PackedInt32Array([i,i+1,i+2]))

func kite(p:Vector2,n:Vector2,s:Vector2,tint:Color)->void:
	var i:=_pos.size()
	_put(p+n,tint)
	_put(p+s,tint)
	_put(p-n,tint)
	_put(p-s,tint)
	_quad(i,i+1,i+2,i+3)

func _band(p:Vector2,n:Vector2,near:float,far:float,c:Color,connect_last:bool)->void:
	var i:=_pos.size()
	var edge:=minf((far-near)*.48,.53)
	var fade:=Color(c,0.)
	_put(p+n*(near-.56),fade)
	_put(p+n*(near+edge),c)
	_put(p+n*(far-edge),c)
	_put(p+n*(far+.56),fade)
	if connect_last:
		for j in 3:_quad(i+j-4,i+j,i+j+1,i+j-3)

func line(a:Vector2,b:Vector2,c:Color,w:=1.)->void:
	var normal:=(b-a).orthogonal().normalized()
	_band(a,normal,-w*.5,w*.5,c,false)
	_band(b,normal,-w*.5,w*.5,c,true)

func sector(p:Vector2,r0:float,r1:float,a:float,b:float,c:Color,segments:int)->void:
	for j in range(segments+1):
		var n:=Vector2.from_angle(lerpf(a,b,float(j)/segments))
		_band(p,n,r0,r1,c,j!=0)

func ring(p:Vector2,radius:float,c:Color,w:=1.5,a:=0.,b:=TAU,segments:=80)->void:
	sector(p,radius-w*.5,radius+w*.5,a,b,c,segments)

func disc(p:Vector2,r:float,c:Color,segments:=72)->void:
	var center:=_pos.size()
	_put(p,c)
	for j in range(segments+1):
		var n:=Vector2.from_angle(TAU*j/segments)
		var i:=_pos.size()
		_put(p+n*(r-.5),c)
		_put(p+n*(r+.5),Color(c,0.))
		if j==0:continue
		_index.append_array(PackedInt32Array([center,i-2,i]))
		_quad(i-2,i,i+1,i-1)

func finish()->ArrayMesh:
	var v:=ArrayMesh.new()
	var surfaces:=[]
	surfaces.resize(Mesh.ARRAY_MAX)
	surfaces[Mesh.ARRAY_VERTEX]=_pos
	surfaces[Mesh.ARRAY_COLOR]=_color
	surfaces[Mesh.ARRAY_INDEX]=_index
	v.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surfaces)
	return v
