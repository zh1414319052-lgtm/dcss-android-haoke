extends RefCounted
## Rendering vocabulary only. Keys and charges come from the active native
## prompt, never from a presumed slot, save name or hidden item subtype.
const Art = preload("res://scripts/ember_art.gd")
const Atlas = preload("res://assets/ember/wands.png")
const ORDER := ["flame","iceblast","charm","acid","paralyse","roots","light","quicksilver","dig","mindburst","morph","warp"]
const SPEC := {
	"flame":["火焰","flame","ff9b4d","单体","向目标射出火束。","越过水面时可激起蒸汽。"],
	"iceblast":["冰爆","iceblast","83e3ff","范围","寒冰在落点炸开。","离爆点太近会伤到自己。"],
	"charm":["魅惑","charming","ff97c6","控制","让一名敌人暂时倒戈。","意志坚定的敌人能抵抗。"],
	"acid":["酸液","acid","c1f36a","腐蚀","射出一道腐蚀酸液。","腐蚀可暂时削弱护甲。"],
	"paralyse":["麻痹","paralysis","ffcb69","定身","令目标暂时无法行动。","意志坚定的敌人能抵抗。"],
	"roots":["缠绕","roots","b0ea75","束缚","根须只从实地破土而出。","缠住并挤压附近的敌人。"],
	"light":["圣光","light","ffe08d","光束","发出一道炽烈的光束。","可令目标短暂失明。"],
	"quicksilver":["水银","quicksilver","caedff","驱散","用银色能量贯穿敌人。","消去可驱散的魔法效果。"],
	"dig":["挖掘","digging","f2bc85","开路","沿所指方向开凿通道。","只能穿透可挖掘的墙壁。"],
	"mindburst":["心灵冲击","mindburst","df96ff","心智","越过护甲，冲击心智。","对没有心智的目标无效。"],
	"morph":["变形","polymorph","61f4d4","变化","尝试改变目标的形态。","新形态有可能更危险。"],
	"warp":["扭曲","warping","d69bff","空间","空间裂隙撕扯周围目标。","有时会将它们移到别处。"]
}

static func title(key:String)->String:
	return str(SPEC[key][0])+"魔杖" if key in SPEC else ""

static func color(key:String)->Color:
	return Color(SPEC[key][2]) if key in SPEC else Art.STRAW

static func identify(label:String)->String:
	if not ("魔杖" in label or "wand" in label.to_lower()):return ""
	var s:=label.strip_edges().to_lower()
	for id:String in ORDER:
		var t:String=SPEC[id][1]
		if title(id) in s or "wand of "+t in s or (s.begins_with(t+" (") and "之魔杖" in s):return id
	return ""

# Some inventory updates arrive localized as, for example, "iceblast (5)之魔杖".
# Leave mysterious names, stack sizes, inscriptions and inventory hotkeys intact.
static func normalize(s:String)->String:
	if "之魔杖" not in s:return s
	for id:String in ORDER:
		var word:String=SPEC[id][1]+" ("
		var a:=s.find(word)
		if a<0:continue
		var b:=s.find(")之魔杖",a+word.length())
		if b<0:continue
		var n:=s.substr(a+word.length(),b-a-word.length())
		if n.is_valid_int():return s.left(a)+title(id)+" ("+n+")"+s.substr(b+4)
	return s

static func held(state:Dictionary)->bool:
	for row:Dictionary in state.get("inv",{}).values():
		if int(row.get("base_type",-1))==3 and int(row.get("quantity",0))>0:return true
	return false

static func source(key:String,proportion:=1.)->Rect2:
	var i:=ORDER.find(key)
	if i<0:return Rect2()
	var w:=Atlas.get_width()*.25
	var h:=Atlas.get_height()/3.
	var mid:=Vector2((i%4+.5)*w,(floorf(i/4.)+.5)*h)
	var dx:=minf(w-12.,(h-28.)*proportion)
	var size:=Vector2(dx,dx/proportion)
	return Rect2(mid-size*.5,size)

static func paint_icon(o:CanvasItem,label:String,rect:Rect2)->bool:
	var key:=identify(label)
	if key=="":return false
	o.draw_texture_rect_region(Atlas,rect,source(key,rect.size.x/rect.size.y))
	Art.Frame._border(o,rect.grow(.5),4.,Color(color(key),.58),1.65)
	return true

static func classify(row:Dictionary)->void:
	row.label=normalize(row.label)
	var id:=identify(row.label)
	row["wand"]=id
	if id=="":return
	var spec:Array=SPEC[id]
	row.hint=str(spec[4])+" "+str(spec[5])
	var text:=str(row.label).trim_prefix(title(id)).strip_edges()
	var left:=text.rfind("(")
	var right:=text.rfind(")")
	if left<0 or right<=left:return
	var count:=text.substr(left+1,right-left-1)
	if not count.is_valid_int() or int(count)<0:return
	if text==("("+count+")"):
		row["charges"]=count
		row["fine"]=true

static func panel(rows:Array)->bool:
	if rows.is_empty() or rows.size()>4:return false
	for row:Dictionary in rows:
		if not row.get("fine",false):return false
	return true

static func cards(host:Node,group:VBoxContainer,rows:Array,on_choice:Callable)->void:
	var holder:=CenterContainer.new()
	group.add_child(holder)
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",21)
	holder.add_child(line)
	for row:Dictionary in rows:
		var b:=Art.blank(line,str(row.label),Callable())
		b.set_meta("choice",row.key)
		b.set_meta("power",row.wand)
		b.custom_minimum_size=Vector2(302.,476.)
		b.draw.connect(card.bind(b,row))
		b.pressed.connect(on_choice.bind(host,b,"evoke",int(row.key)))

static func card(b:Button,row:Dictionary)->void:
	var key:=str(row.wand)
	var ink:=color(key)
	var hot:=b.button_pressed
	var spec:Array=SPEC[key]
	var r:=Rect2(Vector2.ZERO,b.size).grow(-4.)
	var w:=r.size.x
	var x:=r.get_center().x
	var frame:=Art.Frame
	frame._metal(b,r,14.,Color(ink,.92 if hot else .67),Color(ink,.35))
	frame._metal(b,r.grow(-2.),12.,Color("0a1422"),Color("07111e"))
	var face:=Rect2(9.,11.,w-10.,245.)
	b.draw_texture_rect_region(Atlas,face,source(key,face.size.x/face.size.y),Color.WHITE.lightened(.08) if hot else Color.WHITE)
	Art.gradient(b,Rect2(9.,186.,w-10.,71.),Color(Art.NIGHT,0.),Art.NIGHT)
	Art.gradient(b,Rect2(10.,257.,w-12.,206.),Color(Art.NIGHT,.9),Color(ink,.16 if hot else .06))
	var cat:=Rect2(16.,18.,72.,36.)
	frame._metal(b,cat,6.,Color("0b1b2a"),Color("07131e"))
	frame._border(b,cat,6.,Color(ink,.48),1.35)
	Art.middle(b,str(spec[3]),cat,20,ink)
	if row.cost=="当前预备":
		var tag:=Rect2(w-72.,18.,66.,36.)
		frame._metal(b,tag,5.,Color("61422c"),Color("442518"))
		Art.middle(b,"预备",tag,19,Art.GOLD)
	Art.middle(b,title(key),Rect2(10.,237.,w-12.,56.),32,Art.PALE)
	for side in [-1,1]:
		b.draw_line(Vector2(x+side*72.,300.),Vector2(x+side*12.,300.),Color(ink,.57),1.5,true)
	frame._star(b,Vector2(x,300.),6.,5.,ink)
	Art.middle(b,str(spec[4]),Rect2(10.,313.,w-12.,38.),22,Art.STRAW,false)
	Art.middle(b,str(spec[5]),Rect2(10.,349.,w-12.,38.),21,Art.MUTE,false)
	var foot:=Rect2(24.,399.,w-40.,54.)
	frame._metal(b,foot,8.,Color(ink,.36 if hot else .2),Color(ink,.11))
	frame._border(b,foot,8.,Color(ink,.67),1.4)
	var look:=bool(b.get_meta("inspect",false))
	Art.Icons.new(b).draw_symbol("scroll" if look else "reticle",Vector2(58.,426.),28.,ink)
	Art.middle(b,"详情" if look else "瞄准",Rect2(77.,399.,70.,54.),24,Art.PALE)
	b.draw_line(Vector2(153,410.),Vector2(153,442.),Color(ink,.47),1.6,true)
	Art.middle(b,"余 "+str(row.charges)+" 次",Rect2(158.,399.,105.,54.),21,ink)
	if hot:frame._border(b,r,14.,ink,3.8)
