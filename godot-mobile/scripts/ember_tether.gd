extends RefCounted
## Extra nameplate row. It belongs to the same reserved touch bounds as the
## name, HP and status chips, and has no input handlers of its own.
const Stroke=preload("res://scripts/ember_strokes.gd")
const Art=preload("res://scripts/ember_art.gd")
const NET:=1
const COVER:=2
const HEIGHT:=36.
const WIDTH:=[0.,134.,150.]
const RIM:=[Color.WHITE,Color("ffd985"),Color("ff9064")]
const LABEL:=["","被网住","上次受阻"]
static var meshes:Dictionary={}

static func state(md:Dictionary,blocked:bool)->int:
	if blocked:return COVER
	if not "net" in md.get("st",[]):return 0
	var binding:MeshInstance3D=md.get("binding")
	if not is_instance_valid(binding) or not binding.visible:return 0
	return NET

static func _mesh(mode:int)->ArrayMesh:
	if meshes.has(mode):return meshes[mode]
	var stroke:=Stroke.new()
	var tint:Color=RIM[mode]
	var base:=Color("4f2e12fa") if mode==NET else Color("611d18fa")
	var edge:float=(WIDTH[mode]-HEIGHT)*.5
	var a:=Vector2(-edge,0.)
	var b:=-a
	var c:=a+Vector2.RIGHT*1.5
	for d in [a,b]:
		stroke.disc(d,17.,base,32)
	stroke.line(a,b,base,34.)
	for i in 2:
		var alpha:=.97 if i==0 else .30
		var t:=Color(tint,alpha)
		var r:=16.1-3.*i
		var w:=1.95-i*.85
		stroke.ring(a,r,t,w,PI*.5,PI*1.5,18)
		stroke.ring(b,r,t,w,-PI*.5,PI*.5,18)
		for sign0 in [-1.,1.]:
			var v:=Vector2.UP*r*float(sign0)
			stroke.line(a+v,b+v,t,w)
	stroke.disc(c,12.3,Color("100f17"),28)
	if mode==NET:
		# The five suspended diamonds mirror the weights on the thrown mesh.
		for i in 4:
			var dir:=Vector2.from_angle(PI*.5*i)
			var cross0:=dir.orthogonal()
			stroke.line(c+dir*10.,c+cross0*10.,tint,1.65)
			stroke.line(c+dir*5.+cross0*5.,c-dir*5.+cross0*5.,tint,1.42)
			stroke.disc(c+dir*10.,1.7,Art.PALE,8)
		stroke.line(c-Vector2(5.,5.),c+Vector2(5.,5.),tint,1.33)
		stroke.line(c-Vector2(5.,-5.),c+Vector2(5.,-5.),tint,1.33)
	else:
		stroke.ring(c,7.3,tint,1.8,0.,TAU,28)
		for i in 4:
			var dir:=Vector2.from_angle(PI*.5*i)
			stroke.line(c+dir*4.5,c+dir*10.3,tint,1.8)
		stroke.line(c+Vector2(-8.,8.),c+Vector2(8.,-8.),Art.PALE,3.2)
	meshes[mode]=stroke.finish()
	return meshes[mode]

static func paint(o:Control,mode:int,x:float,y:float)->void:
	var center:=Vector2(roundf(x),roundf(y+HEIGHT*.5))
	o.draw_mesh(_mesh(mode),null,Transform2D(0.,center))
	var width:float=WIDTH[mode]-46.
	Art.middle(o,LABEL[mode],Rect2(center.x-width*.5+13.,center.y-HEIGHT*.5,width,HEIGHT),23,Art.PALE)
