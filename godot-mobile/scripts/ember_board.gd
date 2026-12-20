extends RefCounted
## Same nine by nine, north-up memory in both the compact and enlarged views.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Index=preload("res://scripts/ember_bestiary.gd")
const FloorTexture=preload("res://assets/pbr_kit/textures/floor_pbr_albedo.png")
const WallTexture=preload("res://assets/pbr_kit/textures/wall_pbr_albedo.png")

static var _foot:GradientTexture2D
static var _patina:GradientTexture2D
static var _shadow:GradientTexture2D

static func _wash(start:Color,end:Color)->GradientTexture2D:
	var g:=Gradient.new()
	g.colors=PackedColorArray([start,end])
	var tex:=GradientTexture2D.new()
	tex.width=4
	tex.height=32
	tex.fill_to=Vector2.DOWN
	tex.gradient=g
	return tex

static func warm()->void:
	if _foot:return
	_foot=_wash(Color("584738"),Color("2f3039"))
	_patina=_wash(Color("dca96267"),Color("7e624911"))
	_shadow=_wash(Color("070d21bf"),Color("070d2100"))

static func paint(o:Control,page:Dictionary,index:int,base:Vector2,length:float,book:Dictionary)->bool:
	var state:Dictionary=page.tape[index]
	var cell:=length/9.
	var large:=length>490.
	var outer:=Rect2(base,Vector2(length,length))
	var hero:=outer.get_center()
	Frame._metal(o,outer.grow(6.),5.,Color("ae8d61"),Color("664831"))
	o.draw_rect(outer.grow(4.),Color("050c18"))
	var ox:=int(state.x)
	var oy:=int(state.y)
	var fs:=FloorTexture.get_size()/5.
	var ws:=WallTexture.get_size()/4.
	# Group quads by texture. Never fill in unseen squares.
	if not _foot:warm()
	var walls:Array[Rect2]=[]
	var cuts:Array[Rect2]=[]
	var stone:=PackedColorArray()
	var floors:Array[Rect2]=[]
	var details:=PackedInt32Array()
	var shade_edges:Array[Rect2]=[]
	var ledge:=floorf(cell*.17)
	for i in 81:
		var key:String=state.cells[i]
		if key==" ":continue
		var col:=i%9
		var row:=floori(i/9.)
		var pos:=base+Vector2(col,row)*cell
		var r:=Rect2((pos+Vector2.ONE*.62).round(),(pos+Vector2.ONE*(cell-.62)).round()-(pos+Vector2.ONE*.62).round())
		var u:=col+ox
		var v:=row+oy
		var shift:=Vector2(posmod(u,5),posmod(v,5))
		var shade:=Vector2(col-4.,row-4.).length()*.053
		var tint:=Color(1.-shade,1.-shade,1.-shade)
		if key=="#":
			walls.append(Rect2(r.position,r.size-Vector2(0.,ledge)))
			cuts.append(Rect2(Vector2(posmod(u,4),posmod(v,4))*ws,ws))
			stone.append(tint)
			continue
		var rough:=Color(.78,1.04,1.21) if (u+v)%2==0 else Color(.71,.91,1.09)
		o.draw_texture_rect_region(FloorTexture,r,Rect2(shift*fs,fs),tint*rough)
		floors.append(r)
		if key in ["+","~","v","="]:
			details.append(floors.size()-1)
			details.append(i)
		elif i>8 and state.cells[i-9]=="#":
			shade_edges.append(Rect2(r.position,r.size*Vector2(1.,.43)))
	for r in floors:
		o.draw_rect(r,Color("0b347337"))
		o.draw_rect(r,Color("7bbed935"),false,1.)
	for r in shade_edges:o.draw_texture_rect(_shadow,r,false)
	for i in walls.size():
		o.draw_texture_rect_region(WallTexture,walls[i],cuts[i],Color(1.65,1.42,1.25)*stone[i])
	for i in walls.size():
		var cap:=walls[i]
		o.draw_texture_rect(_foot,Rect2(Vector2(cap.position.x,cap.end.y),Vector2(cap.size.x,ledge)),false,stone[i])
	for i in walls.size():o.draw_texture_rect(_patina,walls[i],false,stone[i])
	for i in walls.size():
		var cap:=walls[i]
		o.draw_rect(Rect2(cap.position,Vector2(cap.size.x,2.)),Color("d8bc8d")*stone[i])
		o.draw_rect(Rect2(cap.position,Vector2(1.5,cap.size.y)),Color("baa380")*stone[i])
		o.draw_rect(Rect2(cap.end-Vector2(1.7,cap.size.y),Vector2(1.7,cap.size.y)),Color("372819"))
		if large:o.draw_rect(cap.grow(-5.),Color("271e204f"),false,1.8)
	if large:
		for cap in walls:Art.Brush.spark(o,cap.get_center(),3.3,Color("f1d48d74"),1.39)
	for j in range(0,details.size(),2):
		var r:=floors[details[j]]
		var key:String=state.cells[details[j+1]]
		match key:
			"+":
				Frame._metal(o,r.grow(-1.5),4.,Color("b5642e"),Color("6c321e"))
				Art.middle(o,"门",r,roundi(cell*.47),Art.GOLD)
			"~","v":
				var lav:=key=="v"
				Art.gradient(o,r,Color("822b1d") if lav else Color("135776"),Color("e86121") if lav else Color("0c3347"))
				for b in 3:
					var p:=r.position+Vector2(.18,.33+b*.17)*r.size
					o.draw_line(p,p+Vector2(cell*.48,0.),Art.GOLD if lav else Art.JADE,1.65,true)
			"=":
				var step:=cell*.145
				for n in 3:
					var stair:=Rect2(r.position+Vector2(cell*.21,(n+1)*step*1.37),Vector2(cell*(.24+.145*n),step))
					Art.gradient(o,stair,Color("ffe7a7"),Color("9d5d2a"))
	var radius:=cell*.47
	if index>0:
		var previous:Dictionary=page.tape[index-1]
		var from:=Vector2(int(previous.x)-ox,int(previous.y)-oy)
		if previous.at==state.at and from.length()>0. and from.length()<1.5 and int(state.turn)-int(previous.turn)==1:
			o.draw_line(hero+from*cell,hero,Art.GOLD,4.,true)
			o.draw_arc(hero+from*cell,cell*.21,0,TAU,32,Art.GOLD,2.4,true)
			Frame._star(o,hero+from*cell,cell*.095,cell*.14,Art.GOLD)
	var readable:=false
	for foe in state.foes:
		var d:=Vector2(float(foe[0]),float(foe[1]))
		if absf(d.x)>4. or absf(d.y)>4.:continue
		var p:=hero+d*cell
		var near:=maxf(absf(d.x),absf(d.y))<=1.
		var face:=Index.foe_id(str(foe[2]))
		var red:=Color("ff6652") if near else Color("d89b6b")
		if near:
			Art.Brush.glow(o,p,radius*1.58,Color("fa34294a"))
			o.draw_line(hero,p,Art.ROSE,4.,true)
		if face>=0:
			readable=readable or book.has(str(face))
			var rect:=Rect2((p-Vector2.ONE*cell*.409).round(),Vector2.ONE*roundf(cell*.818))
			Frame._metal(o,rect.grow(3.),6.,Color("501920"),Art.INK)
			Index.paint(o,face,rect,1.34 if large else 1.23)
			Frame._border(o,rect.grow(.7),3.,red,2.5)
			if near:Frame._star(o,p-Vector2(0.,radius*.95),.14*cell,.1*cell,Art.ROSE)
		else:
			Art.Brush.dot(o,p,radius,Color("9a3036") if near else Color("662633"))
			o.draw_arc(p,cell*.43,.0,TAU,30,red,1.7,true)
			var initial:=str(foe[2]).left(1) if str(foe[2])!="" else "敌"
			Art.middle(o,initial,Rect2(p-Vector2.ONE*.5*cell,Vector2.ONE*cell),roundi(cell*.49),Art.PALE)
	var token:=Rect2((hero-Vector2.ONE*cell*.43).round(),Vector2.ONE*roundf(cell*.86))
	Frame._metal(o,token.grow(3.3),5.,Color("ffe793"),Color("a8672f"))
	Art.portrait(o,int(page.role),token,str(page.get("look","")))
	o.draw_rect(token,Art.GOLD,false,2.05)
	if large:o.draw_rect(token.grow(-3.2),Color("fff8d99a"),false,1.3)
	Frame._star(o,Vector2(hero.x,token.position.y),cell*.17,cell*.21,Art.INK)
	Frame._star(o,Vector2(hero.x,token.position.y),cell*.12,cell*.165,Color("fff4a8"))
	return readable
