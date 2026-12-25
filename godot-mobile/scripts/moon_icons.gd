extends RefCounted
## Small 32-unit pictograms with a common silhouette and two-tone metalwork.
## Geometry is built at display scale, keeping UI clear on both 720p and QHD.
var c: CanvasItem
var light:=Color("f7deaa")
var edge:=Color("ce9449")
var accent:=Color("81f4ef")
var shade:=Color("7c472d")

func _init(canvas:CanvasItem) -> void:
	c=canvas

func _p(coords:Array)->PackedVector2Array:
	var points:=PackedVector2Array()
	for i in range(0,coords.size(),2):
		points.append(Vector2(coords[i],coords[i+1]))
	return points

func ink(coords:Array,color:Color,width:=2.)->void:
	c.draw_polyline(_p(coords),color,width,true)

func face(coords:Array,color:Color)->void:
	c.draw_colored_polygon(_p(coords),color)

func dot(x:float,y:float,r:float,color:Color)->void:
	c.draw_circle(Vector2(x,y),r,color,true,-1,true)

func arc(x:float,y:float,r:float,a:float,b:float,col:Color,width:=2.)->void:
	c.draw_arc(Vector2(x,y),r,a,b,32,col,width,true)

func gem(x:float,y:float,w:float,h:float,col:Color)->void:
	face([x-w,y,x,y-h,x+w,y,x,y+h],col)

func star(x:float,y:float,w:float,h:float,col:Color)->void:
	var a:float=w*.24
	var b:float=h*.24
	face([x-w,y,x-a,y-b,x,y-h,x+a,y-b,x+w,y,x+a,y+b,x,y+h,x-a,y+b],col)

func weapon()->void:
	# Bevels meet on the fuller. The two halves respond to different lights.
	face([-6,2,7,-13,15,-15,13,-7,-2,6],Color("fff4ce"))
	face([-4,4,15,-15,13,-7,-2,6],Color("f6bf5d"))
	ink([-6,3,8,-12,14,-14],Color("fffde4"),.81)
	ink([-3,3,9,-9],Color("d38735"),.81)
	ink([-4,4,-12,12],shade,4.)
	ink([-4,4,-12,12],light,1.55)
	face([-12,1,-7,0,0,7,-1,12,-3,9,-9,3],edge)
	ink([-12,1,-8,1,-1,8,-1,12],light,1.34)
	gem(-5,5,2.8,2.8,shade)
	gem(-5,5,1.8,1.8,accent)
	gem(-12,12,3.,3.,light)
	star(6,-5,3.8,5.,Color("fffde5"))

func draw_symbol(key:String,center:Vector2,diameter:float,tint:Color=Color("ffe2a7"),liquid:Color=Color("d7505a"))->void:
	c.draw_set_transform(center,0.,Vector2.ONE*(diameter/32.))
	light=tint
	edge=Color("db9a44")
	match key:
		"sword":weapon()
		"flail":
			ink([-11,12,-8,-7,-3,-10,4,-8,8,0],shade,3.5)
			ink([-11,12,-8,-7,-3,-10,4,-8,8,0],light,1.7)
			for p in [Vector2(-7,-9),Vector2(-2,-10),Vector2(3,-8),Vector2(6,-4)]:
				dot(p.x,p.y,1.8,light)
			gem(-11,12,3.,3.,edge)
			gem(7,5,8.,9.,light)
			dot(7,5,5.5,edge)
			gem(6,4,3.,3.,light)
		"rapier":
			ink([-11,12,13,-14],light,1.7)
			ink([-10,0,-1,9],edge,2.4)
			arc(-6,5,6.,-1.,PI*.76,light,1.5)
			gem(-12,12,2.,2.,accent)
			star(10,-11,2.4,4.3,light)
		"trident":
			ink([-12,12,12,-12],light,2.6)
			ink([-1,-11,-3,-3,3,3,11,1],light,2.45)
			gem(-1,-11,2.3,4.,edge)
			gem(12,1,2.3,4.,edge)
			face([15,-15,12,-8,8,-12],edge)
			gem(-1,1,2.5,2.5,accent)
		"fist":
			face([-10,-4,-10,-9,-7,-12,7,-12,12,-9,13,3,8,11,-5,11,-12,3,-13,-3],light)
			for x in [-6,-1,4,9]:ink([x,-11,x,-4],shade,1.5)
			ink([-11,-4,-1,-4,2,0,-3,2,-5,7],shade,1.9)
			face([-6,10,8,10,7,14,-5,14],edge)
		"ice":
			for j in range(3):
				var a:=j*PI/3.
				var v:=Vector2.from_angle(a)*14.
				ink([v.x,v.y,-v.x,-v.y],Color("91e9ff"),1.86)
				for sg in [1.,-1.]:
					var w:Vector2=v*sg
					var side:=w.orthogonal()*.24
					var c1:=w*.78+side
					var c2:=w*.78-side
					ink([c1.x,c1.y,w.x*.49,w.y*.49,c2.x,c2.y],light,1.4)
			gem(0,0,2.7,3.2,light)
		"fire":
			face([-7,13,-12,6,-12,-2,-8,1,-7,-7,-1,-16,1,-8,5,-5,8,1,11,-3,12,5,9,11,4,14,-1,15],Color("ff9f29"))
			face([-5,12,-8,7,-6,0,-4,3,0,-6,2,0,7,5,6,11,2,14,-2,14],Color("ffeb82"))
			face([-3,11,0,3,3,10,1,14,-1,14],Color("fffde0"))
			star(8,-9,2.5,3.7,light)
		"bow":
			ink([-14,-8,-6,-9,2,-6,7,-1,10,7,9,14],light,2.9)
			ink([-14,-8,-9,9,9,14],light,1.25)
			ink([-12,12,12,-12],light,1.7)
			face([15,-15,5,-12,10,-10,12,-6],edge)
			face([-5,6,-8,5,-14,10,-11,11,-10,14,-5,9],edge)
		"shield":
			face([0,-15,13,-9,12,3,8,10,0,16,-8,10,-12,3,-13,-9],edge)
			face([0,-12,10,-7,9,3,6,8,0,12,-6,8,-9,3,-10,-7],Color("345673"))
			face([0,-12,10,-7,9,3,6,8,0,12],Color("527b92"))
			ink([-11,-8,0,-13,11,-8],light,1.95)
			star(0,-1,7.,9.,light)
			gem(0,-1,2.,4.,accent)
		"armor":
			face([-6,-14,-15,-10,-14,-4,-9,-6,-8,4,-10,11,0,15,10,11,8,4,9,-6,14,-4,15,-10,6,-14,0,-9],light)
			face([-7,-10,0,-6,7,-10,6,2,0,7,-6,2],Color("5d87a5"))
			face([0,-6,7,-10,6,2,0,7],Color("2c526e"))
			ink([-7,7,0,10,7,7],edge,2.)
			gem(0,-1,3.,5.,light)
		"vial":
			face([-5,-14,-5,-6,-12,2,-11,10,-6,14,6,14,11,10,12,2,5,-6,5,-14],light)
			face([-9,3,-2,2,8,1,9,9,5,12,-4,12,-9,9],liquid)
			ink([-6,-11,6,-11],edge,3.)
			dot(-6,5,1.6,Color.WHITE)
		"scroll":
			face([-10,-13,11,-13,14,-10,13,-6,10,-6,8,10,5,14,-11,14,-15,10,-14,6,-10,6,-8,-7],light)
			ink([-12,7,3,7,5,10,4,13],edge,2.)
			ink([-4,-7,7,-7],shade,1.5)
			ink([-5,-3,5,-3],shade,1.5)
			gem(3,2,3.,4.,Color("b74228"))
		"axe":
			ink([-10,14,9,-13],edge,4.)
			ink([-9,13,10,-13],light,1.3)
			face([-9,-14,7,-10,14,-4,7,6,0,1,-8,-3,-13,-6],light)
			face([-12,-5,-3,-4,10,3,6,7,0,3,-9,-1],edge)
			gem(5,-6,3.,4.,shade)
		"reticle":
			for i in 4:
				var dir:=Vector2.from_angle(i*PI*.5)
				c.draw_line(dir*8.,dir*15.5,light,2.,true)
				arc(0,0,11.2,i*PI*.5+.25,(i+1)*PI*.5-.25,light,2.2)
			gem(0,0,4,5,accent)
		"hour":
			ink([-10,-13,10,-13],light,2.6)
			ink([-10,13,10,13],light,2.6)
			ink([-8,-11,-7,-5,-1,0,-7,6,-8,12],light,1.7)
			ink([8,-11,7,-5,1,0,7,6,8,12],light,1.7)
			face([-5,-7,5,-7,0,-1],edge)
			face([-6,10,0,5,6,10],light)
			dot(0,2,1,accent)
		"mark":
			ink([-12,13,9,-9],shade,4.8)
			ink([-12,13,9,-9],light,2.8)
			face([-8,-10,0,-10,5,-14,11,-8,8,-5,7,2,0,-3,-6,-4,-10,-5],edge)
			face([-10,-5,-7,-11,-4,-9,0,-6,7,2,3,5,-3,3,-9,-1,-13,-6],light)
			ink([-8,-6,-5,-2,3,2],shade,1.2)
		"bag":
			ink([-5,-9,-4,-13,4,-13,5,-9],light,2.2)
			face([-12,-7,-9,-10,9,-10,12,-7,13,10,10,13,-10,13,-13,10],shade)
			ink([-12,-7,-9,-10,9,-10,12,-7,13,10,10,13,-10,13,-13,10,-12,-7],light,1.9)
			face([-11,-6,11,-6,10,0,3,3,-3,3,-10,0],edge)
			ink([-12,0,-3,4,3,4,12,0],light,1.9)
			gem(0,4,4.5,5,shade)
			gem(0,4,2.6,3.5,light)
		"more":
			for i in [-1,0,1]: gem(i*10.,.0,3.6,4.55,light)
		"compass":
			arc(0,0,11.,0,TAU,light,1.75)
			for i in 4:
				var p:=Vector2.from_angle(i*PI*.5)
				c.draw_line(p*9,p*14,light,1.8,true)
			face([-9,10,-3,-3,10,-10,3,3],edge)
			face([-3,-3,10,-10,3,3],accent)
			dot(0,0,1.6,light)
		"rest":
			# A crescent is an open contour. Draw the concave edge as strips.
			for i in 16:
				var p:=PI*i/16.
				var q:=PI*(i+1)/16.
				var a:=Vector2(-12.8*sin(p),-12.*cos(p)).rotated(-.70)
				var b:=Vector2(-12.8*sin(q),-12.*cos(q)).rotated(-.70)
				var d:=Vector2(-4.*sin(p),-12.*cos(p)).rotated(-.70)
				var e:=Vector2(-4.*sin(q),-12.*cos(q)).rotated(-.70)
				c.draw_colored_polygon(PackedVector2Array([a,b,e,d]),light)
			star(5,-4,6.6,7.5,accent)
			star(12,-11,2.5,3.,light)
		"camera":
			ink([-14,0,-8,-6,-2,-8,3,-8,9,-5,14,0,8,6,2,8,-2,8,-8,6,-14,0],light,2.1)
			arc(0,0,5.,0,TAU,edge,1.7)
			gem(0,0,2.8,3.8,accent)
		"locked","unlock":
			if key=="locked":
				arc(0,-5,7.,PI,TAU,light,2.4)
				ink([7,-5,7,0],light,2.4)
			else:arc(0,-5,7.,PI,TAU-.59,light,2.4)
			ink([-7,-6,-7,1],light,2.4)
			ink([-10,-2,10,-2,10,12,-10,12,-10,-2],light,2.1)
			dot(0,4,2.35,accent)
			ink([0,4,0,9],accent,1.8)
		"menu":
			for i in [-1,0,1]:
				ink([-11,i*7.,11,i*7.],light,2.1)
			gem(0,0,4.,4.6,shade)
			gem(0,0,2.9,3.1,light)
		"up","down":
			var s:=1 if key=="up" else -1
			ink([-10,4*s,0,-5*s,10,4*s],light,3.)
			ink([-10,-4*s,0,-13*s,10,-4*s],edge,2.)
			ink([-10,12*s,0,3*s,10,12*s],accent,2.)
		"grab":
			ink([-12,-4,0,1,12,-4,12,8,0,14,-12,8,-12,-4],light,2.)
			ink([0,1,0,13],light,1.6)
			ink([-11,-5,-4,-8],light,1.75)
			ink([11,-5,4,-8],light,1.75)
			star(0,-9,5,7,accent)
		"quill":
			face([-9,7,-9,0,-5,-8,3,-13,14,-15,12,-7,7,-6,10,-4,4,1,1,1,1,4,-7,6],light)
			ink([-12,14,-4,2,9,-11],edge,2.3)
			ink([-4,11,11,11],edge,1.6)
		"heart":
			face([-12,-6,-8,-10,-4,-10,0,-6,4,-10,8,-10,12,-6,12,-1,0,11,-12,-1],light)
			ink([-10,-4,-7,-7,-5,-7],Color.WHITE,1.4)
		"wand":
			ink([-10,11,5,-4],edge,5.)
			ink([-10,11,5,-4],light,2.8)
			ink([-7,4,-3,8,-1,6,-5,2],accent,1.8)
			gem(6,-6,5.,7.,light)
			face([6,-12,6,-1,2,-6],Color.WHITE)
			star(-7,-7,3.2,5.,accent)
			star(9,6,2.4,3.6,light)
		"crystal":
			gem(0,0,9.5,13.,light)
			face([0,-10,0,9,6,0],accent)
			face([0,-10,0,0,-6,0],Color.WHITE)
		"check":
			ink([-10,1,-3,9,11,-8],shade,5.2)
			ink([-10,1,-3,9,11,-8],light,2.8)
		"close":
			ink([-8,-8,8,8],shade,4.8)
			ink([8,-8,-8,8],shade,4.8)
			ink([-8,-8,8,8],light,2.5)
			ink([8,-8,-8,8],light,2.5)
		_:
			star(0,0,13.,15.,light)
			gem(0,0,3.,5.,accent)
	c.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)

