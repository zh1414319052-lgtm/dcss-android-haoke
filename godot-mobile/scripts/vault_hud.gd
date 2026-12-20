extends Control
## Retained-mode drawing for the playable HUD. Every input stays on its original
## Godot Button / Panel. Only that control's visible layers are replaced.
const Sigils=preload("res://scripts/ember_sigils.gd")
const Icons:=preload("res://scripts/moon_icons.gd")
const SERIF:=preload("res://assets/fonts/NotoSerifSC-Bold.ttf")
const PALE:=Color("ffeac0")
const SUN:=Color("fbca74")
const GOLD:=Color("d2a058")
const BRASS:=Color("815333")
const MID:=Color("9b7851")
const NIGHT:=Color("091321")
const INK:=Color("040a10")
const TEAL:=Color("62e7ee")
const GLASS:=Color("1c3946")
const HEROES:={
	"dryad":preload("res://assets/moonvault/heroes/char_dryad.png"),
	"spriggan":preload("res://assets/moonvault/heroes/char_dryad.png"),
	"barbarian":preload("res://assets/moonvault/heroes/char_barbarian.png"),
	"orc_hero":preload("res://assets/moonvault/heroes/mon_orc_warrior.png"),
	"aurelian":preload("res://assets/moonvault/heroes/char_aurelian.png"),
	"gargoyle":preload("res://assets/moonvault/heroes/char_aurelian.png"),
	"starkeeper_dj":preload("res://assets/moonvault/heroes/char_starkeeper.png"),
	"starkeeper_pg":preload("res://assets/moonvault/heroes/char_starkeeper.png"),
	"dark_knight_ds":preload("res://assets/moonvault/heroes/char_dark_knight.png"),
	"dark_knight_vp":preload("res://assets/moonvault/heroes/char_dark_knight.png"),
	"mummy":preload("res://assets/moonvault/heroes/char_morbex.png"),
	"skeleton_hero":preload("res://assets/moonvault/heroes/mon_skeleton.png"),
	"ghoul_hero":preload("res://assets/moonvault/heroes/mon_zombie_fiend.png"),
	"sea_occ_aq":preload("res://assets/moonvault/heroes/char_sea_occultist.png"),
	"sea_occ_np":preload("res://assets/moonvault/heroes/char_sea_occultist.png"),
	"kobold_hero":preload("res://assets/moonvault/heroes/mon_kobold.png"),
	"gnoll_hero":preload("res://assets/moonvault/heroes/mon_goblin_berserker.png"),
	"forge_knight":preload("res://assets/moonvault/heroes/char_forge_knight.png"),
	"deep_dweller":preload("res://assets/moonvault/heroes/char_deep_dweller.png"),
	"dwarf":preload("res://assets/moonvault/heroes/hero_dwarf_knight.png"),
	"elf":preload("res://assets/moonvault/heroes/char_elf_mage.png"),
	"human":preload("res://assets/moonvault/heroes/char_human_knight.png"),
	"minotaur":preload("res://assets/moonvault/heroes/char_minotaur.png"),
	"drac":preload("res://assets/moonvault/heroes/char_dragonborn.png"),
	"tengu":preload("res://assets/moonvault/heroes/char_beak_priest.png")
}
## Export using assets/blender/moonvault/forge_icons.gd. Each static face is
## drawn once in a transparent viewport. Numbers, actions, rewards and target
## names stay live and use the original UI font at the device pixel density.
const SHEET:="res://assets/moonvault/brass.png"
const STAMPS:={
	"dial":172, "thumb":64, "strike_sword":124, "strike_bow":124,
	"strike_reticle":124, "strike_fire":124, "strike_empty":124,
	"hour":74, "grab":74, "up":74, "down":74, "crystal":74,
	"reticle":74, "mark":74, "bag":74, "more":66, "atlas":218,
	"camera":86,"unlock":102,"locked":102,"compass":98,"rest":98,"menu":52,
	"spell":101,"spell_hot":101
}
const PITCH:=388
const BORDER:=8.
static var sheet:Texture2D
# Action titles are short and recur whenever targeting opens or closes.
# Shape a line once at its real width. Draw both passes at the device's
# native canvas resolution so glyphs stay sharp on long phone screens.
static var _captions:Dictionary={}
var tracing:=false

static func stamp_size(id:String)->Vector2:
	var x:float=STAMPS[id]
	if id=="atlas":return Vector2(x,158.)
	if id in ["camera","unlock","locked","menu"]:return Vector2(x,48.)
	if id in ["compass","rest"]:return Vector2(x,50.)
	if id.begins_with("spell"):return Vector2(x,44.)
	return Vector2(x,x)

static func sample_rect(id:String)->Rect2:
	var index:=STAMPS.keys().find(id)
	var sz:=stamp_size(id)+Vector2.ONE*BORDER*2.
	var sc:=minf(2.0,floorf(PITCH*10./sz.x)*.1)
	return Rect2(Vector2((index%5)*PITCH,floori(index/5.)*PITCH),sz*sc)

func _stamp(id:String,sz:Vector2)->bool:
	if tracing or not STAMPS.has(id):return false
	if not sheet:
		if not ResourceLoader.exists(SHEET):return false
		sheet=load(SHEET)
	var ratio:=sz/stamp_size(id)
	var r:=Rect2(-Vector2.ONE*BORDER*ratio,sz+Vector2.ONE*BORDER*2.*ratio)
	if held:r=r.grow(-2.)
	draw_texture_rect_region(sheet,r,sample_rect(id),Color(1.25,1.18,.96,1.) if held else Color.WHITE)
	if held:
		if sz.x==sz.y and kind!="menu":_dim(sz*.5,sz.x*.5-5.,Color(SUN,.24))
		else:_wash(Rect2(Vector2.ZERO,sz).grow(-4.),5.,Color(SUN,.21),Color(SUN,.34))
	return true

var host:Control
var kind:String
var icon:=Icons.new(self)
var primary:=false
var lit:=false
const Roster=preload("res://scripts/ember_roster.gd")
const EMBER_FACES=preload("res://assets/ember/roster.png")
var _face:=-1
var _experience:=-1
var _hero:Texture2D
var _level:="1"
var _last:=""
var held:=false

func attach(widget:Control,key:String,active:=false) -> void:
	host=widget
	kind=key
	lit=active
	primary=kind=="strike"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	focus_mode=Control.FOCUS_NONE
	host.set_meta("ornament",self)
	host.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.resized.connect(queue_redraw)
	var empty:=StyleBoxEmpty.new()
	if host is Button:
		var b:=host as Button
		for k in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
			b.add_theme_stylebox_override(k,empty)
		for k in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_focus_color","font_disabled_color","font_outline_color"]:
			b.add_theme_color_override(k,Color.TRANSPARENT)
		b.clip_text=true
		b.focus_mode=Control.FOCUS_NONE
		b.draw.connect(_sync)
		b.button_down.connect(_set_hold.bind(true))
		b.button_up.connect(_set_hold.bind(false))
		b.hidden.connect(_set_hold.bind(false))
	else:
		host.move_child(self,0)
		if host is Panel or host is PanelContainer:
			if kind=="status":
				empty.content_margin_left=116
				empty.content_margin_right=19
				empty.content_margin_top=9
				empty.content_margin_bottom=10
			elif kind=="log":
				empty.content_margin_left=52
				empty.content_margin_right=20
				empty.content_margin_top=7
				empty.content_margin_bottom=6
			elif kind=="atlas":
				empty.set_content_margin_all(9)
			host.add_theme_stylebox_override("panel",empty)
		elif host is ProgressBar:
			var pb:=host as ProgressBar
			pb.add_theme_stylebox_override("background",empty)
			pb.add_theme_stylebox_override("fill",empty)
			pb.value_changed.connect(func(_x):queue_redraw())
			pb.changed.connect(queue_redraw)
	queue_redraw()

func _set_hold(value:bool)->void:
	if value==held:return
	held=value
	queue_redraw()

func _sync()->void:
	var s:=(host as Button).text
	if s!=_last:
		_last=s
		queue_redraw()

func set_lit(value:bool)->void:
	if value!=lit:
		lit=value
		queue_redraw()

static func face_for(key:String)->String:
	return "drac" if key.begins_with("drac_") else key

func set_hero(key:String,level:int,experience:=-1,role:=-1)->void:
	var face:=role if Roster.valid(role) else -1
	var tex:Texture2D=EMBER_FACES if face>=0 else HEROES.get(face_for(key))
	var xp:=clampi(experience,-1,100)
	if tex!=_hero or _level!=str(level) or _experience!=xp or _face!=face:
		_face=face
		_experience=xp
		_hero=tex
		_level=str(level)
		queue_redraw()

func _line(a:Vector2,b:Vector2,col:Color,w:=1.)->void:
	draw_line(a,b,col,w,true)

func _ring(c:Vector2,r:float,col:Color,w:=1.,start:=0.,end:=TAU)->void:
	draw_arc(c,r,start,end,80,col,w,true)

func _dim(c:Vector2,r:float,col:Color)->void:
	draw_circle(c,r,col,true,-1.,true)

func _kite(c:Vector2,w:float,h:float,col:Color)->void:
	draw_colored_polygon(PackedVector2Array([c-Vector2(w,0.),c-Vector2(0.,h),c+Vector2(w,0.),c+Vector2(0.,h)]),col)

func _cut(r:Rect2,cut:float)->PackedVector2Array:
	var a:=r.position
	var b:=r.end
	var d:=minf(minf(r.size.x,r.size.y)*.49,cut)
	return PackedVector2Array([a+Vector2(d,0),Vector2(b.x-d,a.y),Vector2(b.x,a.y+d),b-Vector2(0,d),b-Vector2(d,0),Vector2(a.x+d,b.y),Vector2(a.x,b.y-d),a+Vector2(0,d)])

func _wash(r:Rect2,cut:float,a:Color,b:Color,horizontal:=false)->void:
	if r.size.x<=.1 or r.size.y<=.1:return
	var pts:=_cut(r,cut)
	var cols:=PackedColorArray()
	for p in pts:cols.append(a.lerp(b,(p.x-r.position.x)/r.size.x if horizontal else (p.y-r.position.y)/r.size.y))
	draw_polygon(pts,cols)

func _rim(r:Rect2,cut:float,col:Color,w:=1.)->void:
	var pts:=_cut(r,cut)
	pts.append(pts[0])
	draw_polyline(pts,col,w,true)

func _portrait(center:Vector2,r:float)->void:
	_dim(center+Vector2.DOWN*4.,r+7.,Color(INK,.68))
	_dim(center,r+5.,INK)
	_ring(center,r+5.,BRASS,2.)
	_ring(center,r+3.1,SUN,2.,-2.69,-.43)
	_ring(center,r+2.2,MID,2.,-.43,3.58)
	_dim(center,r,Color("254151"))
	for i in 8:
		var a:=i*TAU/8.
		var v:=Vector2.from_angle(a)
		var t:=v.orthogonal()
		draw_colored_polygon(PackedVector2Array([center+v*11.,center+v*r+t*6.,center+v*(r-6.)-t*9.]),Color("38616a"))
	if _hero:
		var pts:=PackedVector2Array()
		var uv:=PackedVector2Array()
		var region:=Roster.uv(_face) if _face>=0 else Rect2(0.,0.,1.,1.)
		for i in 56:
			var dir:=Vector2.from_angle(i*TAU/56.)
			pts.append(center+dir*r)
			var coord:=Vector2(.5,.5)+dir*.494
			uv.append(region.position+coord*region.size)
		draw_polygon(pts,PackedColorArray([Color.WHITE]),uv,_hero)
	else:
		_kite(center,23.,34.,SUN)
		_kite(center,13.,21.,GLASS)
		_kite(center,7.,13.,TEAL)
	_ring(center,r,PALE,1.45,3.5,5.9)
	_ring(center,r,GOLD,1.4,5.9,9.79)
	if _experience>0:
		var from:=2.042
		var to:=from+5.344*float(_experience)*.01
		_ring(center,r+3.26,Color("092128"),4.67,from,from+5.344)
		_ring(center,r+3.26,Color("51ded0"),3.11,from,to)
		var tip:=center+Vector2.from_angle(to)*(r+3.26)
		_dim(tip,4.74,Color("7effee64"))
		_dim(tip,2.77,Color("d5ffda"))
	for k in [0,1,2]:
		var a:float=-2.76+k*1.19
		var p:=center+Vector2.from_angle(a)*(r+4.)
		_kite(p,4.,6.5,BRASS)
		_kite(p,2.6,4.9,PALE)
	var box:=Rect2(center+Vector2(-19,r-12),Vector2(38,26))
	_wash(box.grow(1.),9.,SUN,BRASS)
	_wash(box.grow(-1.),8.,Color("285064"),NIGHT)
	for s in [-1.,1.]:_kite(box.get_center()+Vector2(s*17.,0),2.8,3.9,SUN)
	_type(_level,box.get_center()+Vector2(0,-1),18,PALE,29.)

func _status(size0:Vector2)->void:
	var r:=Rect2(12,0,size0.x-12,size0.y)
	var y:=minf(58.,r.size.y*.5)
	_wash(Rect2(r.position+Vector2(0,4),r.size),14.,Color(INK,.61),Color(INK,.31))
	_wash(r,13.,Color("ba9057"),Color("543d2b"))
	_wash(r.grow(-2),12.,Color("172635"),Color("060f19"))
	_rim(r.grow(-4.),11.,Color(GOLD,.36))
	_wash(r.grow(-5.),9.,Color("20394a"),Color(NIGHT,.18),true)
	_line(Vector2(108,1.),Vector2(size0.x-71,1),Color(PALE,.71),1.1)
	_line(Vector2(117,40),Vector2(size0.x-18,40),Color(GOLD,.24))
	_line(Vector2(111,r.end.y-4.),Vector2(size0.x-81.,r.end.y-4.),Color(GOLD,.37))
	for s in [1,-1]:
		var yy:=float(8 if s==1 else size0.y-8.)
		var p:=Vector2(size0.x-9.,yy+1.*s)
		_kite(p,3.3,5.,SUN)
		_line(p-Vector2(6.,s*3.),p-Vector2(46.,s*3.),Color(SUN,.57))
	_portrait(Vector2(55.,y),46.)

func _bar(sz:Vector2,is_red:bool)->void:
	var r:=Rect2(Vector2.ZERO,sz)
	var fill:=clampf((host as ProgressBar).ratio,0.,1.)
	var bright:=Color("ff5e49") if is_red else Color("50d6fe")
	var top:=Color("de4035") if is_red else Color("247ed4")
	var deep:=Color("740f26") if is_red else Color("113687")
	_wash(r,6.,GOLD,BRASS)
	_wash(r.grow(-1),5.,Color("210f15") if is_red else Color("071126"),NIGHT)
	var area:=r.grow(-2)
	area.size.x*=fill
	if area.size.x>.05:
		_wash(area,5.,top,deep)
		if area.size.x>3.:
			var sheen:=area.grow(-1.)
			sheen.size.y*=.36
			_wash(sheen,2.5,Color(bright,.93),Color(bright,.075))
		_line(Vector2(area.position.x+1,area.end.y-2.),Vector2(area.end.x-1,area.end.y-2.),Color(bright,.55))
	var count:=10 if is_red else 6
	for i in range(1,count):
		var x:=sz.x*i/count
		_line(Vector2(x,3.),Vector2(x,7.),Color(PALE,.48))
		_line(Vector2(x,sz.y-6.),Vector2(x,sz.y-3.),Color(INK,.53))
	icon.draw_symbol("heart" if is_red else "crystal",Vector2(16,sz.y*.5),19.,Color("ffeddc") if is_red else Color("e3fbff"))

func _atlas(sz:Vector2)->void:
	if _stamp("atlas",sz):return
	var r:=Rect2(Vector2.ZERO,sz)
	_wash(Rect2(r.position+Vector2(0,4),r.size),15.,Color(INK,.71),Color(INK,.43))
	_wash(r,15.,GOLD,MID)
	_wash(r.grow(-1.6),13.,Color("13293a"),Color("081120"))
	_rim(r.grow(-5),11.,Color(SUN,.41))
	for i in 4:
		var c:=Vector2(10.5 if i%2==0 else sz.x-10.5,10.5 if i<2 else sz.y-10.5)
		_kite(c,4.,5.,BRASS)
		_kite(c,2.6,3.6,PALE)
	var o:=sz*.5
	for rad in [22.,48.,65.]:
		_ring(o,rad,Color(TEAL,.095),1.)
	for i in 10:
		var a:=Vector2.from_angle(PI*i/10.)
		_line(o-a*65.,o+a*65.,Color(GOLD,.078))
	var point:=Vector2(24.,28.)
	_ring(point,9.7,Color(SUN,.5))
	_kite(point,4.,14.,GOLD)
	_kite(point,2.5,8.,NIGHT)
	_line(point-Vector2(8.,0.),point+Vector2(8.,0.),SUN)

func _log(sz:Vector2)->void:
	var r:=Rect2(Vector2.ZERO,sz)
	_wash(r,12.,Color(INK,.95),Color(NIGHT,.53),true)
	_wash(Rect2(5.,0.,sz.x-10,1.4),.49,Color(SUN,.65),Color(SUN,.07),true)
	_wash(Rect2(5.,sz.y-1.,sz.x-10,1.),.46,Color(GOLD,.55),Color(SUN,.03),true)
	_line(Vector2(4,13.),Vector2(4,sz.y-13.),Color(GOLD,.72),2.)
	_kite(Vector2(4,sz.y*.5),3.,6.,PALE)
	_line(Vector2(41.,14.),Vector2(41.,sz.y-14.),Color(GOLD,.38))
	icon.draw_symbol("quill",Vector2(23.,sz.y*.5)-position,24.,Color(SUN,.81))

func _dial(c:Vector2,r:float)->void:
	if _stamp("dial",c*2.):return
	_dim(c,r+1,Color(INK,.54))
	_ring(c,r+1,Color(MID,.69),2.)
	_ring(c,r-5,Color(PALE,.74),1.4)
	_ring(c,r-19,Color(SUN,.28))
	for i in 56:
		var v:=Vector2.from_angle(i*TAU/56.)
		if i%7==0:
			var t:=v.orthogonal()
			var s:=r-26. if i%14==0 else r-21.
			var pt:=c+v*(r-4.)
			draw_colored_polygon(PackedVector2Array([pt,c+v*s+t*6.,c+v*(s+4.),c+v*s-t*6.]),Color(PALE,.83))
			_line(c+v*(r-5.),c+v*(s+4.),Color(BRASS,.73),1.7)
			_kite(c+v*r,2.7,3.8,SUN)
		else:
			_line(c+v*(r-9.),c+v*(r-(14 if i%2==0 else 12)),Color(GOLD,.57))
	_ring(c,r-2.,SUN,1.9,-2.78,-1.93)
	_ring(c,r-2.,SUN,1.9,.28,1.11)
	_ring(c,39.,Color(SUN,.21))

func _thumb(c:Vector2,r:float)->void:
	if _stamp("thumb",c*2.):return
	_dim(c+Vector2(1.,3.),r+3.,Color(INK,.52))
	_dim(c,r+1.,INK)
	_dim(c,r-1.,BRASS)
	_ring(c,r-1.,PALE,2.,-2.85,-.35)
	_ring(c,r-1.,GOLD,1.5,-.35,3.44)
	_dim(c,r-4.,Color("102439"))
	_ring(c,r-6.,Color(GOLD,.68))
	_dim(c,r-8.,GLASS)
	_ring(c,r-10.,Color(TEAL,.4),1.38,-2.95,-.4)
	for i in 4:
		var v:=Vector2.from_angle(i*PI*.5)
		var side:=v.orthogonal()*4.1
		draw_colored_polygon(PackedVector2Array([c+v*20.,c+side+v*4.,c,c-side+v*4.]),GOLD)
		draw_colored_polygon(PackedVector2Array([c+v*20.,c+side+v*4.,c]),PALE)
	_kite(c,6.,6.,BRASS)
	_kite(c,4.5,4.5,TEAL)

static func warm_titles(canvas:RID)->void:
	if not sheet and ResourceLoader.exists(SHEET):sheet=load(SHEET)
	for sample in [[17,"取消下一上一详情终点备选帮助预备主手背包更多施法卷轴投掷药水能力标枪投网石子拾取层回等待"],
			[18,"探索休息地图"],[22,"迎战射击确认停步停止应对继续"]]:
		SERIF.draw_string(canvas,Vector2.ZERO,sample[1],HORIZONTAL_ALIGNMENT_LEFT,-1,sample[0])


static func _caption(s:String,fs:int,span:float)->Array:
	var key:="%d/%s/%s"%[fs,span,s]
	if _captions.has(key):return _captions[key]
	while fs>12 and SERIF.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>span:
		fs-=1
	var line:=TextLine.new()
	line.add_string(s,SERIF,fs)
	line.alignment=HORIZONTAL_ALIGNMENT_CENTER
	line.width=span
	var result:=[line,(SERIF.get_ascent(fs)-SERIF.get_descent(fs))*.5,line.get_line_ascent()]
	if _captions.size()>=128:
		_captions.erase(_captions.keys()[0])
	_captions[key]=result
	return result


func _type(s:String,c:Vector2,fs:int,col:Color,span:float)->void:
	if tracing or s.is_empty():return
	var row:=_caption(s,fs,span)
	var line:TextLine=row[0]
	var p:=Vector2(roundf(c.x-span*.5),roundf(c.y+row[1])-row[2])
	var canvas:=get_canvas_item()
	line.draw(canvas,p+Vector2(0.,1.5),Color(INK,.96))
	line.draw(canvas,p,col)


func _square(sz:Vector2,key:String,s:String)->void:
	var r:=Rect2(Vector2.ZERO,sz).grow(-1.)
	var c:=sz*.5
	var face:=key
	if lit and key=="unlock":face="locked"
	if lit and key=="spell":face="spell_hot"
	if _stamp(face,sz):
		if key=="spell":_type(s,c,17,SUN if lit else PALE,sz.x-12)
		elif key!="menu":_type(s,c+Vector2(14.,-.3),18 if key in ["compass","rest"] else 17,Color("ffebc2") if lit else Color("ffefd6"),sz.x-38.)
		return
	var bg:=Color("234150") if not lit else Color("57321b")
	if held:bg=Color("70522c")
	_wash(Rect2(r.position+Vector2(0,3.),r.size),9.,Color(INK,.74),Color(INK,.42))
	_wash(r,8.,SUN if lit else Color("b18a5b"),BRASS)
	_wash(r.grow(-1.5),7.,bg,Color("0b1523") if not lit else Color("351d18"))
	_rim(r.grow(-4.),6.,Color(GOLD,.29))
	_line(Vector2(15.,2),Vector2(sz.x-15.,2),Color(PALE,.5))
	if key=="menu":
		icon.draw_symbol(key,c,31.,PALE)
	elif key=="spell":
		_type(s,c,17,SUN if lit else PALE,sz.x-12)
	else:
		var is_big:=key in ["compass","rest"]
		var icon_width:=29. if is_big else 24.
		var glyph:=key if key!="unlock" or not lit else "locked"
		var center:=c-Vector2(minf(sz.x*.25,26.),0.)
		icon.draw_symbol(glyph,center,icon_width)
		_type(s,c+Vector2(14.,-.3),18 if is_big else 17,Color("ffebc2") if lit else Color("ffefd6"),sz.x-38.)

func _quick_cast(c:Vector2,r:float,n:int,label:String)->void:
	if held:r-=2.
	var accent:Color=Sigils.TINT[n] if n>=0 else TEAL
	if not lit:accent=Color("92a8bf")
	_dim(c,r+2.,Color(INK,.82))
	_dim(c,r,accent if held else BRASS)
	_dim(c,r-2.,NIGHT)
	_ring(c,r-4.,Color(accent,.83),1.6)
	var box:=Rect2(c.x-20.,c.y-31.,40.,38.)
	if n>=0:
		draw_texture_rect_region(Sigils.picture(n),box,Sigils.region(n),Color.WHITE if lit else Color(.52,.61,.63))
	else:icon.draw_symbol("crystal",box.get_center(),37.,accent)
	_type(label,c+Vector2(0,17.),18,Color("fff5dc") if lit else accent,r*1.49)
	for side in [-1.,1.]:
		_kite(c+Vector2(side*(r-2.),0.),4.4,5.7,accent)

func _round(sz:Vector2,key:String,s:String)->void:
	var c:=sz*.5
	var r:=minf(c.x,c.y)-1.
	var label:=s.replace("\n","")
	if key.begins_with("sigil"):
		_quick_cast(c,r,int(key.trim_prefix("sigil")),label)
		return
	var action:=key
	var disabled_cast:=false
	if key=="context":
		action="hour"
		match s:
			"拾取","商店":action="grab"
			"下层","分支","深渊":action="down"
			"逃离","离开","主线","上层","离渊":action="up"
			"祈祷","传送","神庙":action="crystal"
	if primary:
		action="sword"
		if s=="应对":action="heart"
		elif s.begins_with("施") or s.begins_with("缺魔"):
			action="fire"
			disabled_cast=s.begins_with("缺魔")
		elif s.begins_with("射") or s.begins_with("拉弓"):
			action="bow"
		elif s.begins_with("确认"):
			action="reticle"
		if label=="攻击目标":label="攻击"
		if label=="拉弓射击":label="射击"
		if label=="确认发射":label="确认"
	var face:=("strike_empty" if disabled_cast else "strike_"+action) if primary else action
	if _stamp(face,sz):
		if primary:_type(label,c+Vector2(0,24),22,Color("fff7d4"),r*1.41)
		else:_type(label,c+Vector2(0,13 if kind=="more" else 14),17 if label.length()<3 else 16,Color("fff1d9"),r*1.58)
		return
	if held:
		r-=2.
		c.y+=1.4
	_dim(c+Vector2.DOWN*3,r+3.,Color(INK,.67))
	_dim(c,r+1.,Color(INK,.94))
	if primary:
		_dim(c,r+2.,Color("4b2518"))
		_ring(c,r+1.,BRASS,2.)
		_dim(c,r-2.,GOLD)
		_ring(c,r-1.,PALE,2.,-2.94,-.18)
		_dim(c,r-5.,INK)
		_dim(c,r-7.,Color("502120") if not disabled_cast else NIGHT)
		_ring(c,r-7.5,SUN,1.5)
		var bright:=Color("ff872d") if not disabled_cast else Color("47728e")
		if action=="heart":bright=Color("ed344e")
		if held:bright=Color("ffe17c")
		for i in 7:
			_dim(c-Vector2(0.,i*1.63),r-9.-i*4.1,Color(bright,.133+i*.019))
		for i in 32:
			var v:=Vector2.from_angle(i*TAU/32.)
			var t:=v.orthogonal()
			var rad:=r-12.-(6. if i%2==0 else 0.)
			draw_colored_polygon(PackedVector2Array([c+v*8.,c+v*rad+t*1.72,c+v*(rad-1)-t*1.72]),Color(SUN,.133))
		_ring(c,r-11.,Color(PALE,.61),1.6,-2.73,-.4)
		for i in 4:
			var p:=c+Vector2.from_angle(i*PI*.5)*(r-2.)
			_kite(p,6.4,7.7,BRASS)
			_kite(p,4.55,5.6,PALE)
			_kite(p,2.6,3.4,TEAL if action=="fire" else Color("e97d2e"))
		icon.draw_symbol(action,c+Vector2(0,-12),51.,Color("fff4ca"))
		_type(label,c+Vector2(0,24),22,Color("fff7d4"),r*1.41)
	else:
		_dim(c,r,Color("e6ae61") if lit else MID)
		_dim(c,r-2.,NIGHT)
		_dim(c,r-4.,Color("6c3820") if lit else Color("193243"))
		_dim(c+Vector2(0,4.),r-8.,Color("482011") if lit else Color("0d1b2a"))
		_ring(c,r-1.,PALE if lit else Color("e4c28a"),1.5,-2.94,-.21)
		_ring(c,r-4.,Color(GOLD,.6),1.)
		_ring(c,r-6.,Color(SUN if lit else TEAL,.26),1.4,-2.88,-.28)
		if held:_dim(c,r-2.,Color(GOLD,.38))
		icon.draw_symbol(action,c+Vector2(0.,-10.),26. if kind=="more" else 29.,PALE if lit else Color("ffe3aa"))
		_type(label,c+Vector2(0,13 if kind=="more" else 14),17 if label.length()<3 else 16,Color("fff1d9"),r*1.58)

func _draw()->void:
	if not is_instance_valid(host):return
	var sz:=host.size
	if sz.x<4. or sz.y<4.:return
	draw_set_transform(-position,0.,Vector2.ONE)
	match kind:
		"status":_status(sz)
		"life","mana":_bar(sz,kind=="life")
		"atlas":_atlas(sz)
		"log":_log(sz)
		"dial":_dial(sz*.5,minf(sz.x,sz.y)*.5)
		"thumb":_thumb(sz*.5,minf(sz.x,sz.y)*.5)
		"rest","compass","menu","camera","unlock","spell":_square(sz,kind,(host as Button).text)
		_:
			if host is Button:_round(sz,kind,(host as Button).text)

