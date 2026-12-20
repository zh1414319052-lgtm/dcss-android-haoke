extends RefCounted
## Draw at the acknowledged square. All strokes are screen space, so the
## marker remains readable at maximum zoom on a phone. It is not a ray test.
const Stroke=preload("res://scripts/ember_strokes.gd")
static var _sights:Dictionary={}
const Brush=preload("res://scripts/ember_brush.gd")
const FONT=preload("res://assets/fonts/NotoSerifSC-Bold.ttf")
const INK:=Color("070b16f0")

static func offscreen(o:Control,cam:Camera3D,world:Vector3,delta:Vector2i,c:Color)->bool:
	var behind:=cam.is_position_behind(world)
	var middle:=o.size*.5
	var direction:Vector2
	if behind:
		var local:=cam.to_local(world)
		direction=Vector2(local.x,maxf(.25,local.z)).normalized()
	else:
		var point:=cam.unproject_position(world)
		if Rect2(Vector2(22.,28.),o.size-Vector2(44.,56.)).has_point(point):return false
		direction=(point-middle).normalized()
	var rim:=o.size*Vector2(.296,.276)
	var r:=minf(rim.x/maxf(.001,absf(direction.x)),rim.y/maxf(.001,absf(direction.y)))
	var anchor:=middle+direction*r
	var normal:=direction.orthogonal()
	var tip:=anchor+direction*46.
	var tri:=PackedVector2Array([tip,anchor+direction*28.+normal*12.,anchor+direction*28.-normal*12.,tip])
	o.draw_polyline(tri,INK,6.,true)
	o.draw_colored_polygon(tri.slice(0,3),c)
	o.draw_circle(anchor,29.,INK,true,-1.,true)
	o.draw_arc(anchor,25.,0.,TAU,44,c,2.2,true)
	var text:="身后" if behind else "%d格"%maxi(absi(delta.x),absi(delta.y))
	o.draw_string(FONT,anchor+Vector2(-24.,7.),text,HORIZONTAL_ALIGNMENT_CENTER,48.,19,c)
	return true

static func brackets(o:Control,at:Vector2,pts:PackedVector2Array,c:Color,steady:bool)->void:
	var pulse:=0. if steady else sin(Time.get_ticks_msec()*.0046)*1.6
	var radius:=clampf(maxf(pts[0].distance_to(pts[2]),pts[1].distance_to(pts[3]))*.36,25.,64.)
	var base:=clampi(roundi(radius/9.),3,7)*9
	var key:=base*2+(1 if c.r>.91 else 0)
	if not _sights.has(key):
		var o2:=Stroke.new()
		for i in 4:
			var start:=PI*.5*i
			var axis:=Vector2.from_angle(start)
			o2.ring(Vector2.ZERO,base,INK,7.8,start-.34,start+.34,12)
			o2.ring(Vector2.ZERO,base,c,3.4,start-.34,start+.34,12)
			var center:=axis*(base+2.)
			o2.line(center-axis*8.,center+axis*6.,INK,7.)
			o2.line(center-axis*8.,center+axis*6.,Color("fff7df"),3.)
		_sights[key]=o2.finish()
	var scale:=(radius+pulse)/base
	o.draw_mesh(_sights[key],null,Transform2D(0.,at).scaled_local(Vector2.ONE*scale))

# Fixed-length strips use one draw call. Stretching only the local X axis
# keeps the feather and the line weight readable when the camera zooms.
static var _paths:Dictionary={}

static func _strip(steps:int,confirmed:bool,warm:bool)->ArrayMesh:
	var id:=steps*4+int(confirmed)*2+int(warm)
	if _paths.has(id):return _paths[id]
	var tip:=Color("ffe2a4") if warm else Color("affffd")
	var rim:=Color("eaa659") if warm else Color("68d2dc")
	var shadow:=Color("110f1ce8")
	var light:=Color("fff6d9") if warm else Color("e5ffff")
	var ink:=Stroke.new()
	var pitch:=42.
	var total:=steps*pitch
	if confirmed:
		ink.line(Vector2.ZERO,Vector2(total,0.),shadow,6.2)
		ink.line(Vector2.ZERO,Vector2(total,0.),Color(rim,.88),2.2)
		ink.line(Vector2.ZERO,Vector2(total,0.),Color(light,.76),.9)
	for i in steps:
		var p:=Vector2((i+.5)*pitch,0.)
		if confirmed:
			ink.kite(p,Vector2(8.,0.),Vector2(0.,5.),shadow)
			ink.kite(p,Vector2(6.,0.),Vector2(0.,3.3),tip)
			ink.kite(p,Vector2(3.,0.),Vector2(0.,2.),light)
		elif i==steps-1 or (i+2)%5==0 and i+2<steps:
			for side in [-1.,1.]:
				var a:=p+Vector2(-6.,side*6.)
				var b:=p+Vector2(4.,0.)
				ink.line(a,b,shadow,7.5)
				ink.line(a,b,light,3.1)
		else:
			var d:=Vector2(12.,0.)
			ink.line(p-d,p+d,shadow,6.3)
			ink.line(p-d,p+d,Color(tip,.94),2.6)
	_paths[id]=ink.finish()
	return _paths[id]

static func bearing(o:Control,start:Vector2,end:Vector2,c:Color,confirmed:bool,steady:=false)->void:
	var span:=end-start
	var length:=span.length()
	if length<126.:return
	var d:=span/length
	var a:=start+d*46.
	var b:=end-d*(60. if confirmed else 42.)
	var len_px:=a.distance_to(b)
	var steps:=clampi(roundi(len_px/42.),1,63)
	var mesh:=_strip(steps,confirmed,c.r>.91)
	o.draw_mesh(mesh,null,Transform2D(d.angle(),a).scaled_local(Vector2(len_px/(steps*42.),1.)))
	if steady or steps<4:return
	var t:=fposmod(Time.get_ticks_msec()*.00043,1.)
	var bead:=a.lerp(b,t)
	var alpha:=.5*sin(t*PI)
	Brush.glow(o,bead,21.,Color(c,alpha*.48))
	Brush.spark(o,bead,3.3,Color("fff6e1",alpha),1.2)
