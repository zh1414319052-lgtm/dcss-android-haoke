extends RefCounted
## Shared drawing and touch helpers for the roster, appraisal and chronicle.
## Everything that takes a turn is owned by the game controller, never by Art.
const Brush=preload("res://scripts/ember_brush.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Icons=preload("res://scripts/moon_icons.gd")
const Bold=preload("res://assets/fonts/NotoSerifSC-Bold.ttf")
const Semi=preload("res://assets/fonts/NotoSerifSC-SemiBold.ttf")
const Faces=preload("res://assets/ember/roster.png")
const Roster=preload("res://scripts/ember_roster.gd")
const PAINTINGS:=Roster.NAMES
const CREST:=["shield","axe","fire","bow","trident","crystal","wand"]
const COLORS:=[Color("ffcd77"),Color("ff885f"),Color("ffc197"),Color("a1e9bc"),Color("92d1ff"),Color("81ecff"),Color("ffb992")]
const GOLD:=Color("f5cd87")
const PALE:=Color("fff3db")
const MUTE:=Color("bfcddb")
const BRASS:=Color("aa7746")
const NIGHT:=Color("071120")
const INK:=Color("030912")
const JADE:=Color("71ecce")
const ROSE:=Color("ff9283")
const STRAW:=Color("fae6bb")

static func paint(index:int)->Texture2D:
	if index<0 or index>=PAINTINGS.size():return null
	return load("res://assets/ember/"+PAINTINGS[index]+".png") as Texture2D

static func fill(parent:Control,dialog:=false)->Control:
	var layer:=Control.new()
	parent.add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter=Control.MOUSE_FILTER_STOP if dialog else Control.MOUSE_FILTER_IGNORE
	return layer

static func pos(node:Control,x:float,y:float,w:float,h:float)->void:
	node.position=Vector2(roundf(x),roundf(y))
	node.size=Vector2(roundf(w),roundf(h))

static func blank(parent:Control,title:String,cb:Callable)->Button:
	var b:=Button.new()
	b.text=title
	b.focus_mode=Control.FOCUS_NONE
	b.clip_text=true
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var empty:=StyleBoxEmpty.new()
	for kind in ["normal","pressed","hover","hover_pressed","focus","disabled"]:
		b.add_theme_stylebox_override(kind,empty)
	for state in ["font_color","font_focus_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_disabled_color","font_outline_color"]:
		b.add_theme_color_override(state,Color.TRANSPARENT)
	b.add_theme_font_override("font",Semi)
	b.add_theme_font_size_override("font_size",17)
	if cb.is_valid():b.pressed.connect(cb)
	parent.add_child(b)
	return b

static func action(parent:Control,title:String,cb:Callable,icon:="",main:=false,px:=25,col:=GOLD)->Button:
	var b:=blank(parent,title,cb)
	b.draw.connect(key.bind(b,icon,main,px,col))
	return b

static func trim(text:String,w:float,px:int,font:Font=Semi)->String:
	var t:=text
	if font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=w:return t
	t=t.left(maxi(0,ceili(w*2./px)))
	while t.length()>0 and font.get_string_size(t+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>w:t=t.left(-1)
	return t+"…"

static func write(o:CanvasItem,s:String,pt:Vector2,px:int,col:Color=PALE,width:float=-1.,align:HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT,bold:=false,shadow:=true)->void:
	var font:Font=Bold if bold else Semi
	var t:=trim(s,width,px,font) if width>0 else s
	var p:Vector2=pt.round()
	if shadow:o.draw_string(font,p+Vector2(1,2),t,align,width,px,Color(INK,.81))
	o.draw_string(font,p,t,align,width,px,col)

static func middle(o:CanvasItem,s:String,r:Rect2,px:int,col:Color=PALE,bold:=true,shadow:=true)->void:
	var font:Font=Bold if bold else Semi
	write(o,s,Vector2(r.position.x,r.get_center().y+(font.get_ascent(px)-font.get_descent(px))*.5),px,col,r.size.x,HORIZONTAL_ALIGNMENT_CENTER,bold,shadow)

static func gradient(o:CanvasItem,r:Rect2,c0:Color,c1:Color,horizontal:=false)->void:
	if r.size.x<=0. or r.size.y<=0.:return
	var a:=r.position
	var b:=r.end
	o.draw_polygon(PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]),
		PackedColorArray([c0,c1 if horizontal else c0,c1,c0 if horizontal else c1]))

static func face(o:CanvasItem,index:int,r:Rect2,mod:=Color.WHITE)->void:
	if index<0 or index>=PAINTINGS.size():
		Frame._metal(o,r,5.,Color("294360"),NIGHT)
		Icons.new(o).draw_symbol("compass",r.get_center(),minf(r.size.x,r.size.y)*.65,GOLD)
		return
	var tile:=Rect2(Roster.cell(index))
	var k:=maxf(r.size.x,r.size.y)/(tile.size.x-2.)
	var src_size:=r.size/k
	o.draw_texture_rect_region(Faces,r,Rect2(tile.get_center()-src_size*.5,src_size),mod)

# Self-created characters retain their actual in-world portrait.
static func portrait(o:CanvasItem,role:int,r:Rect2,look:String)->void:
	var tex:Texture2D
	if role<0:
		var portraits:=Frame.portrait_library()
		tex=portraits.HEROES.get(portraits.face_for(look))
	if not tex:
		face(o,role,r)
		return
	var radius:=minf(r.size.x,r.size.y)*.45
	var center:=r.get_center()
	if radius<24.:
		o.draw_texture_rect(tex,r,false)
		return
	if radius>70.:center.y-=radius*.13
	Frame._metal(o,r,5.,Color("294563"),NIGHT)
	o.draw_circle(center,radius,Color("091827"),true,-1.,true)
	if radius>70.:
		for i in 24:
			var a:=Vector2.from_angle(TAU*i/24.)
			o.draw_line(center+a*radius*.89,center+a*radius*1.035,Color(BRASS,.77),1.65,true)
	o.draw_arc(center,radius,.0,TAU,60,Color(GOLD,.7),1.3,true)
	var points:=PackedVector2Array()
	var uv:=PackedVector2Array()
	for i in 48:
		var v:=Vector2.from_angle(TAU*i/48.)
		points.append(center+v*radius*.92)
		uv.append(Vector2(.5,.5)+v*.492)
	o.draw_polygon(points,PackedColorArray([Color.WHITE]),uv,tex)
	o.draw_arc(center,radius*.92,.0,TAU,60,Color(GOLD,.61),1.6,true)
	Frame._star(o,center-Vector2(0.,radius*.965),radius*.055,radius*.089,GOLD)

static func thread(o:CanvasItem,a:Vector2,span:float,col:=GOLD)->void:
	Frame._star(o,a,4.,6.,col)
	gradient(o,Rect2(a.x+6.,a.y-.8,span-6.,1.5),col,Color(col,.0),true)

static func panel(o:Control,r:Rect2,c:=GOLD)->void:
	Frame._metal(o,r.grow(4.),21.,Color(INK,.88),Color(INK,.96))
	Frame._metal(o,r,19.,Color(c,.95),Color(BRASS,.86))
	Frame._metal(o,r.grow(-2.),18.,Color("142438"),Color("060e1b"))
	Frame._border(o,r.grow(-9.),13.,Color(c,.26),1.1)
	for dx in [-1,1]:
		for dy in [-1,1]:
			var p:=r.get_center()+Vector2(dx,dy)*(r.size*.5-Vector2(19,19))
			Frame._star(o,p,3.5,6.2,c)
			Frame._star(o,p,1.7,3.5,NIGHT)

static func key(b:Button,icon:String,main:bool,px:int,col:Color)->void:
	var r:=Rect2(Vector2.ZERO,b.size).grow(-2.)
	if minf(r.size.x,r.size.y)<18.:return
	var held:=b.button_pressed and not b.disabled
	var hot:=b.is_hovered() and not b.disabled
	var shine:=PALE if hot else col
	var shade:=Color("452409") if main else Color(INK,.95)
	Frame._metal(b,r.grow(2.),12.,Color("0f0d0bec"),INK)
	Frame._metal(b,r,11.,Color("fff3bb") if main else shine,BRASS)
	var a:=Color("fff0b0") if main else Color("1d3047")
	var z:=Color("e29845") if main else Color("091320")
	if held:
		a=a.darkened(.2)
		z=z.darkened(.1)
	elif hot:
		a=a.lightened(.12)
		z=z.lightened(.11)
	Frame._metal(b,r.grow(-2.),10.,a,z)
	Frame._border(b,r.grow(-5.5),7.,Color(shade if main else shine,.46))
	var center:=r.get_center()+Vector2(0,2 if held else 0)
	var ink:=INK if main else PALE
	var w:=r.size.x-32.
	var first:=icon!=""
	var dim:=float(px)*1.26
	var pad:=dim+11. if first else 0.
	var room:=minf(w-pad,Bold.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+3.)
	if first:Icons.new(b).draw_symbol(icon,Vector2(center.x-(room+pad)*.5+dim*.5,center.y),dim,shade if main else shine)
	if main and w>230.:
		for side in [-1,1]:
			var p:=center+Vector2(side*(r.size.x*.5-24),0)
			Frame._star(b,p,5.5,9.,Color(shade,.87))
			Frame._star(b,p,2.6,5.,GOLD)
	var origin:=center+Vector2((pad-room)*.5,-r.size.y*.5)
	middle(b,b.text,Rect2(origin,Vector2(room,r.size.y)),px,ink,true,not main)
	if b.disabled:Frame._metal(b,r,11.,Color(INK,.47),Color(INK,.52))
