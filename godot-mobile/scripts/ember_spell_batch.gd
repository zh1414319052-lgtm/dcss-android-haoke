extends RefCounted
## Three persistent batches in dungeon coordinates. No new node, movie,
## texture upload or audio timer is created on the impact frame.
const LIGHT = preload("res://shaders/ember_spell_light.gdshader")
const JEWEL = preload("res://shaders/ember_spell_facet.gdshader")
const CAP := [368,96,5]
const UP:=Vector3.UP
var batch:Array[MultiMeshInstance3D]=[]
var mesh:Array[MultiMesh]=[]
var n:=PackedInt32Array([0,0,0])
var right:=Vector3.RIGHT
var up:=UP
var eye:=Vector3.BACK
var camera:=Vector3.ZERO
var fp:=false
var reduced:=false
var chill:=false
var warm:=0
var drawn:=false
var budget:=1.
var peak:=0
var dropped:=0

static func _tri(points:PackedVector3Array,normals:PackedVector3Array,uv:PackedVector2Array,a:Vector3,b:Vector3,c:Vector3,tint:float,low:float,high:float,top:float)->void:
	var dir:=(b-a).cross(c-a).normalized()
	# Godot uses clockwise fronts. The shader also handles reversed facets.
	for v:Vector3 in [a,b,c]:
		points.append(v)
		normals.append(-dir)
	uv.append(Vector2(tint,low))
	uv.append(Vector2(tint,high))
	uv.append(Vector2(tint,top))

static func gem(heart:bool)->ArrayMesh:
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var shell:=ArrayMesh.new()
	var contour:=PackedVector3Array()
	if heart:
		for j in 34:
			var t:=TAU*j/34.
			var h:=13.*cos(t)-5.*cos(2.*t)-2.*cos(3.*t)-cos(4.*t)
			contour.append(Vector3(pow(absf(sin(t)),3.)*signf(sin(t)),(h+2.)*.0625,0.))
	else:
		for j in 6:
			var a:=TAU*j/6.+.29
			contour.append(Vector3(cos(a),.61+.083*cos(2.*a),sin(a)))
	for j in contour.size():
		var a:=contour[j]
		var b:=contour[(j+1)%contour.size()]
		var f:=float(j%2)
		if heart:
			var start:=Vector3(0.,-.07,.516)
			var a0:=a*.68+Vector3.BACK*.313
			var b0:=b*.68+Vector3.BACK*.313
			_tri(points,normals,uv,b,a,a0,f,.15,.15,.65)
			_tri(points,normals,uv,b,a0,b0,1.-f,.15,.65,.65)
			_tri(points,normals,uv,a0,start,b0,f,.65,.91,.65)
		else:
			var a0:=Vector3(a.x*.73,0.,a.z*.73)
			var b0:=Vector3(b.x*.73,0.,b.z*.73)
			_tri(points,normals,uv,a,b,Vector3(.16,1.,-.19),1.-f,a.y,b.y,1.)
			_tri(points,normals,uv,b,a,a0,f,b.y,a.y,.04)
			_tri(points,normals,uv,b,a0,b0,1.-f,b.y,.04,.04)
			_tri(points,normals,uv,b0,a0,Vector3(0.,-.35,0.),f,.04,.04,.01)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	# Barycentric edge distance gives each individual shard a thin light rim.
	var face:=PackedVector2Array()
	for k in points.size():
		face.append(Vector2(1.,.0) if k%3==0 else (Vector2(.0,1.) if k%3==1 else Vector2.ZERO))
	arrays[Mesh.ARRAY_TEX_UV2]=face
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
	shell.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return shell

func setup(w:Node3D)->void:
	for i in 3:
		var m:=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.use_custom_data=true
		m.use_colors=true
		m.mesh=QuadMesh.new() if i==0 else gem(i==2)
		m.instance_count=CAP[i]
		m.visible_instance_count=0
		var mat:=ShaderMaterial.new()
		mat.shader=LIGHT if i==0 else JEWEL
		mat.render_priority=[6,7,8][i]
		var view:=MultiMeshInstance3D.new()
		view.name=["Sorcery","Splinters","Heartcut"][i]
		view.multimesh=m
		view.material_override=mat
		view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.hide()
		w.add_child(view)
		mesh.append(m)
		batch.append(view)

func begin(w:Node3D)->void:
	var b:Basis=w._cam.global_basis
	camera=w._cam.global_position
	right=b.x
	up=b.y
	eye=b.z
	fp=w.is_first_person()
	reduced=w.reduced_motion
	budget=(.67 if fp else 1.)*(.675 if reduced else 1.)
	n.fill(0)
	var bounds:=AABB(w._hero_world_pos-Vector3(27.,6.,27.),Vector3(54.,16.,54.))
	for v in batch:v.custom_aabb=bounds

func prime(w:Node3D)->void:
	if warm==2 or not w._hero_initialized:return
	if warm==1:
		clear()
		warm=2
		return
	begin(w)
	var pos:=camera-eye*1.46
	for i in 3:
		_put(i,pos,Basis.IDENTITY.scaled(Vector3.ONE*.008),Color.BLACK,Color(0.,0.,0.,0.))
	flush()
	warm=1

func flush()->void:
	drawn=false
	for i in 3:
		mesh[i].visible_instance_count=n[i]
		batch[i].visible=n[i]>0
		if n[i]>0:drawn=true
	peak=maxi(peak,n[0])

func clear()->void:
	if warm==1:warm=2
	n.fill(0)
	if not mesh.is_empty():flush()

func _put(i:int,p:Vector3,b:Basis,color:Color,data:Color)->void:
	if n[i]>=CAP[i]:
		dropped+=1
		return
	if fp and camera.distance_squared_to(p)<.58:return
	var m:=mesh[i]
	var j:=n[i]
	m.set_instance_transform(j,Transform3D(b,p))
	m.set_instance_color(j,color)
	m.set_instance_custom_data(j,data)
	n[i]=j+1

func sheet(mode:int,p:Vector3,tint:Color,x:float,y:float,strength:float,angle:=.0,time:=.0,salt:=.0)->void:
	if strength<.006 or minf(x,y)<.001:return
	var xx:=right*cos(angle)+up*sin(angle)
	var yy:=up*cos(angle)-right*sin(angle)
	_put(0,p,Basis(xx*x,yy*y,eye),tint,Color(mode/32.,clampf(time,0.,1.),fposmod(salt,1.),minf(strength*budget,1.)))

func floor_mark(mode:int,p:Vector3,tint:Color,size:float,power:float,time:=.0,a:=.0)->void:
	if power<.005 or size<.002:return
	var x:=Vector3(cos(a),0.,sin(a))*size
	var y:=Vector3(sin(a),0.,-cos(a))*size
	_put(0,p+UP*.059,Basis(x,y,UP),tint,Color(mode/32.,clampf(time,.0,1.),.16,minf(power*budget,1.)))

func line(a:Vector3,b:Vector3,width:float,color:Color,intensity:float,style:=2)->void:
	if intensity<.007 or width<.001:return
	var axis:=b-a
	if axis.length_squared()<.000003:return
	var x:=axis.cross(eye)
	if x.length_squared()<.000001:return
	_put(0,(a+b)*.5,Basis(x.normalized()*width,axis*(1.21 if style==2 else 1.),eye),color,Color(style/32.,.15,.31,minf(intensity*budget,1.)))

func jewel(p:Vector3,axis:Vector3,radius:float,tint:Color,alpha:float,roll:=.0,age:=.0)->void:
	if radius<.001 or alpha<.005 or axis.length_squared()<.00001:return
	var v:=axis.normalized()
	var x:=v.cross(Vector3.RIGHT if absf(v.x)<.91 else Vector3.BACK).normalized().rotated(v,roll)*radius
	_put(1,p,Basis(x,axis,x.cross(v)),tint,Color(0.,clampf(age,0.,1.),fposmod(roll,1.),minf(1.,alpha*sqrt(budget))))

func heart(p:Vector3,scale:float,alpha:float,roll:float,t:float)->void:
	if scale<.001 or alpha<.01:return
	var x:=(right*cos(roll)+up*sin(roll))*scale
	var y:=(up*cos(roll)-right*sin(roll))*scale
	_put(2,p,Basis(x,y,eye*scale),Color("f81866"),Color(0.,clampf(t,.0,1.),.61,minf(1.,alpha*sqrt(budget))))

func halo(p:Vector3,color:Color,diameter:float,intensity:float)->void:
	sheet(0,p,color,diameter,diameter,intensity)

func star(p:Vector3,color:Color,diameter:float,intensity:float,rotation:=.0)->void:
	sheet(1,p,color,diameter,diameter,intensity,rotation)

func flash(p:Vector3,color:Color,diameter:float,intensity:float)->void:
	halo(p,color,diameter*1.38,intensity*.84)
	star(p,color,diameter*.72,intensity,.092)
	sheet(1,p,color,diameter*1.42,diameter*.143,intensity*.76,.083)
