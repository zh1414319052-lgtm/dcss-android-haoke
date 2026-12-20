extends Control

## Entrance to the same room seen in play. The background is the Cycles
## illustration from threshold.py. Cards, names, progress and saves are live.
# The welcome screen needs strokes and type only. Combat loads the HUD and
# its portraits with the 3D scene, independently of the six starting faces.
static func portrait_library()->Script:
	return load("res://scripts/vault_hud.gd") as Script
const Semi=preload("res://assets/fonts/NotoSerifSC-SemiBold.ttf")
const Bold=preload("res://assets/fonts/NotoSerifSC-Bold.ttf")
const Backdrop:="res://assets/moonvault/gallery.jpg"
const Icons=preload("res://scripts/moon_icons.gd")
const KINDS:=["dwarf","minotaur","elf","human","drac","tengu"]
const GOLD:=Color("eac381")
const BRONZE:=Color("8e623d")
const RICE:=Color("fff0ce")
const INK:=Color("060b14")
const JEWEL:=Color("73eaf9")
const TINT:=[Color("efba68"),Color("f37a47"),Color("d7a0ff"),Color("76d9aa"),Color("8bbcff"),Color("71e1f8")]
const WIDTH:=464.
const HEIGHT:=217.
const GAP:=17.
const SLOT:=238.
var _left:VBoxContainer
var _right:VBoxContainer
var _middle:Control
var _titles:Control
var _loading:ProgressBar
var _status:Label
var _choices:Array[Control]=[]
var _busy:=false
var _saves:VBoxContainer
var _slots:GridContainer
var _save_title:Control
var _prev:Button
var _next:Button
var _save_caption:="继续冒险"
var _vow:Label

static func box(host:Control,left:float=0.,top:float=0.,right:float=0.,bottom:float=0.)->void:
	var f:=StyleBoxEmpty.new()
	f.content_margin_left=left
	f.content_margin_top=top
	f.content_margin_right=right
	f.content_margin_bottom=bottom
	host.add_theme_stylebox_override("panel",f)

static func tag(text0:String,size0:int,col:Color,heavy:=false)->Label:
	var l:=Label.new()
	l.text=text0
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font",Bold if heavy else Semi)
	l.add_theme_font_size_override("font_size",size0)
	l.add_theme_color_override("font_color",col)
	l.add_theme_color_override("font_shadow_color",Color(INK,.95))
	l.add_theme_constant_override("shadow_offset_y",2)
	l.add_theme_constant_override("shadow_offset_x",1)
	return l

static func _outline(rect:Rect2,g:float)->PackedVector2Array:
	# During a container reflow a clipped corner can cross the opposite
	# edge. Maintain a convex outline shared by the fill and its border.
	g=clampf(g,0.,minf(rect.size.x,rect.size.y)*.484)
	var a:=rect.position
	var b:=rect.end
	return PackedVector2Array([Vector2(a.x+g,a.y),Vector2(b.x-g,a.y),Vector2(b.x,a.y+g),Vector2(b.x,b.y-g),
		Vector2(b.x-g,b.y),Vector2(a.x+g,b.y),Vector2(a.x,b.y-g),Vector2(a.x,a.y+g)])

static func _border(o:CanvasItem,rect:Rect2,g:float,color:Color,w:=1.)->void:
	if minf(rect.size.x,rect.size.y)<1.:return
	var pts:=_outline(rect,g)
	pts.append(pts[0])
	o.draw_polyline(pts,color,w,true)

static func _metal(o:CanvasItem,rect:Rect2,g:float,a:Color,b:Color,horizontal:=false)->void:
	if minf(rect.size.x,rect.size.y)<1.:return
	var pts:=_outline(rect,g)
	var t:=PackedColorArray()
	for p in pts:
		t.append(a.lerp(b,(p.x-rect.position.x)/rect.size.x if horizontal else (p.y-rect.position.y)/rect.size.y))
	o.draw_polygon(pts,t)

static func _star(o:CanvasItem,p:Vector2,w:float,h:float,col:Color)->void:
	o.draw_colored_polygon(PackedVector2Array([p+Vector2(w,0.),p+Vector2(0.,-h),p-Vector2(w,0.),p+Vector2(0.,h)]),col)

static func _key_face(b:Button,tint:Color,main:bool,icon:String)->void:
	var s:=b.size
	if s.x<15. or s.y<15.:return
	var r:=Rect2(Vector2.ZERO,s).grow(-1.)
	var hot:=b.is_hovered() or b.button_pressed
	var accent:=RICE if hot else tint
	var v0:=Color("ac6727") if main else Color("1e3345").lerp(tint,.09)
	var v1:=Color("603114") if main else Color("0c1622")
	_metal(b,r,9.,accent,BRONZE)
	_metal(b,r.grow(-1.6),8.,v0.lightened(.21) if hot else v0,v1)
	_border(b,r.grow(-4.),6.,Color(accent,.37))
	for side in [-1,1]:
		var p:=s*.5+Vector2((s.x*.5-11)*side,0)
		_star(b,p,3.5,6.,accent)
		_star(b,p,1.3,3.,INK)
	var width:=s.x-(58 if icon!="" else 36)
	var x:float=(s.x-width)*.5+(12 if icon!="" else 0)
	var font_size:=22 if main else 19
	while font_size>15 and Bold.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:font_size-=1
	if icon!="":
		Icons.new(b).draw_symbol(icon,Vector2(30,s.y*.5),24.,RICE)
	var txt:=b.text
	while txt.length()>3 and Bold.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
		txt=txt.left(txt.length()-2)+"…"
	var pt:=Vector2(x,roundf((s.y+Bold.get_ascent(font_size)-Bold.get_descent(font_size))*.5))
	b.draw_string(Bold,pt+Vector2(0.,2.),txt,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,INK)
	b.draw_string(Bold,pt,txt,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,RICE)

static func keyface(b:Button,tint:Color,main:=false,symbol:="")->void:
	var empty:=StyleBoxEmpty.new()
	for state in ["normal","pressed","hover","hover_pressed","focus","disabled"]:
		b.add_theme_stylebox_override(state,empty)
	for state in ["font_color","font_focus_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_disabled_color","font_outline_color"]:
		b.add_theme_color_override(state,Color.TRANSPARENT)
	b.focus_mode=Control.FOCUS_NONE
	b.clip_text=true
	b.draw.connect(_key_face.bind(b,tint,main,symbol))

static func save_button(b:Button,first:bool)->void:
	b.custom_minimum_size=Vector2(SLOT,49)
	keyface(b,GOLD if first else Color("a6bfd8"),first)

static func _panel_art(panel:Control,i:int)->void:
	var r:=Rect2(Vector2.ZERO,panel.size)
	if r.size.x<200.:return
	var c:Color=TINT[i]
	var flip:=i>=3
	var w:=r.size.x
	var h:=r.size.y
	_metal(panel,Rect2(0,4,w,h),18,Color(INK,.81),Color(INK,.45))
	_metal(panel,r,16,Color("c5a36b"),Color("735239"))
	_metal(panel,r.grow(-2.),15,Color("152332"),Color("060e18"),true)
	_border(panel,r.grow(-5.),13.,Color(GOLD,.32))
	var area:=Rect2(w-173 if flip else 7,7,166,h-14)
	_metal(panel,area,13.,INK.lightened(.08).lerp(c,.24),Color("0d1825"))
	var center:=area.get_center()-Vector2(0.,10.)
	panel.draw_circle(center,74.,Color(c,.174),true,-1.,true)
	for r0 in [56.,68.,74.]:
		panel.draw_arc(center,r0,.0,TAU,60,Color(c,.42),1.25,true)
	for j in 16:
		var a:=j*TAU/16.
		var v:=Vector2.from_angle(a)
		panel.draw_line(center+v*41.,center+v*72.,Color(c,.35),1.,true)
		_star(panel,center+v*72.,2.,4.,c)
	var p:=_outline(area,12.)
	var uv:=PackedVector2Array()
	for vert in p:
		var f:Vector2=(vert-area.position)/area.size
		uv.append(Vector2(.5+(f.x-.5)*(-.91 if flip else .91),f.y))
	panel.draw_polygon(p,PackedColorArray([Color.WHITE]),uv,portrait_library().HEROES[KINDS[i]])
	_metal(panel,Rect2(area.position.x,area.end.y-71,area.size.x,71),9.,Color(INK,0.),Color(INK,.89))
	_metal(panel,Rect2(area.position.x+1,area.end.y-38,area.size.x-2,36),9.,Color(INK,.58),Color(INK,.71))
	_border(panel,area,12.,Color(GOLD,.53),1.1)
	var edge:float=area.position.x if flip else area.end.x
	var move:=1 if flip else -1
	var point:=Vector2(edge,h*.5)
	_star(panel,point,9.,17.,BRONZE)
	_star(panel,point,6.,13.,GOLD)
	_star(panel,point,3.8,8.5,c.darkened(.21))
	for s in [-1.,1.]:
		var y:float=h*.5+s*(h*.5-12.)
		var anchor:=Vector2(16 if flip else w-16,y)
		panel.draw_line(anchor,anchor+Vector2(43*move,0),Color(c,.64),1.1,true)
		_star(panel,anchor,3.,4.,c)

func _role(game:Node,bank:VBoxContainer,role:Dictionary,i:int)->void:
	var row:=PanelContainer.new()
	row.custom_minimum_size=Vector2(WIDTH,HEIGHT)
	if i<3:box(row,190,17,17,15)
	else:box(row,17,17,190,15)
	row.draw.connect(_panel_art.bind(row,i))
	bank.add_child(row)
	var text:=VBoxContainer.new()
	text.add_theme_constant_override("separation",4)
	row.add_child(text)
	var name0:=tag(str(role.title),23,RICE,true)
	name0.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(name0)
	var spec:=tag(str(role.tag),17,TINT[i],true)
	spec.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	text.add_child(spec)
	var details:=tag(str(role.desc),16,Color("d0d4d9"))
	details.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	details.size_flags_vertical=Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("line_spacing",-1)
	text.add_child(details)
	var action:=Button.new()
	action.text="开始冒险"
	action.custom_minimum_size=Vector2(0.,46.)
	keyface(action,TINT[i],false,["sword","mark","fire","bow","sword","crystal"][i])
	action.pressed.connect(game._start_quick_role.bind(role))
	text.add_child(action)
	var kit:=tag(str(role.loadout),15,RICE,true)
	kit.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var overlay:=Control.new()
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.add_child(overlay)
	overlay.add_child(kit)
	kit.size=Vector2(164.,28.)
	kit.position=Vector2(277. if i>=3 else -182.,HEIGHT-59.)

func _heading()->void:
	lettering(_titles)

static func lettering(o:Control)->void:
	var x:=floorf(o.size.x*.5)
	var title:="地牢爬行石汤"
	var span:=468.
	var origin:=Vector2(x-span*.5,100.)
	for layer in [6,4,2,0]:
		var col:=Color("060c1b") if layer==6 else (BRONZE if layer==2 else (Color("633f23") if layer==4 else Color("ffdf9b")))
		for i in title.length():
			var p:=origin+Vector2(i*78,layer)
			if layer==6:o.draw_string_outline(Bold,p,title[i],HORIZONTAL_ALIGNMENT_CENTER,78.,68,7,INK)
			o.draw_string(Bold,p,title[i],HORIZONTAL_ALIGNMENT_CENTER,78.,68,col)
	for s in [-1,1]:
		var p:=Vector2(x+s*209.,130.)
		_star(o,p,4.5,7.,GOLD)
		o.draw_line(p,p+Vector2(66*s,0.),GOLD,1.3,true)
		o.draw_line(p+Vector2(8*s,4.),p+Vector2(37*s,4.),Color(GOLD,.66),1.,true)
	o.draw_string(Bold,Vector2(x-216.,137.),"D U N G E O N   C R A W L   ·   S T O N E   S O U P",HORIZONTAL_ALIGNMENT_CENTER,432.,16,RICE)
	_star(o,Vector2(x,165.),6.,10.,GOLD)
	_star(o,Vector2(x,165.),2.2,5.,JEWEL)

func _margins()->void:
	if _left==null:return
	var margin:=clampf(size.x*.027,34.,69.)
	var height:float=HEIGHT*3+2*GAP
	var y:=roundf((size.y-height)*.5)-10
	_left.position=Vector2(margin,y)
	_right.position=Vector2(size.x-margin-WIDTH,y)
	_middle.position=Vector2(roundf(size.x*.5-270.),roundf(size.y*.5-450.))
	_titles.queue_redraw()

func _saved_heading(label:Control)->void:
	var center:=label.size*.5
	var edge:=Vector2(77.,0.)
	var banner:=Rect2(center-Vector2(78.,19.),Vector2(156.,38.))
	_metal(label,banner,16.,Color("835e38"),Color("dcb576"))
	_metal(label,banner.grow(-1.4),15.,Color("192c42"),Color("071321"))
	for s in [-1.,1.]:
		var p:Vector2=center+edge*s
		label.draw_line(p,p+Vector2(41*s,0.),Color("e8c784"),1.4,true)
		_star(label,p,4.,7.,GOLD)
		_star(label,p,2.,4.,INK)
		_star(label,p+Vector2(43*s,0.),2.,4.,GOLD)
	label.draw_string(Bold,center+Vector2(-69.,8.),_save_caption,HORIZONTAL_ALIGNMENT_CENTER,138.,23 if _save_caption.length()<9 else 18,RICE)

func set_save_page(page:int,total:int)->void:
	_save_caption="继续冒险" if total<=1 else "继续 %d/%d" % [page+1,total]
	_prev.visible=page>0
	_next.visible=page+1<total
	_save_title.queue_redraw()
	call_deferred("_refresh_saves")

func _page_button(game:Node,dir:int)->Button:
	var b:=Button.new()
	b.text="上一页" if dir<0 else "下一页"
	b.position=Vector2(10 if dir<0 else 416,-6.)
	b.size=Vector2(114,50)
	b.visible=false
	keyface(b,GOLD)
	b.pressed.connect(func():
		if not _busy:game._change_save_page(dir))
	_save_title.add_child(b)
	return b

func _refresh_saves()->void:
	if not is_instance_valid(_saves):return
	_vow.visible=not _saves.visible
	if _saves.visible:
		var n:=0
		for entry in _slots.get_children():
			if not entry.is_queued_for_deletion():n+=1
		var rows:=clampi(ceili(n*.5),1,3)
		_saves.position=Vector2(0.,719.-float(rows*57+43))
		_saves.size=Vector2(540.,rows*57+43.)

func _preparing(value:bool)->void:
	if _busy==value:return
	_busy=value
	for choice in _choices:
		choice.modulate=Color(.58,.64,.74,.74) if value else Color.WHITE
	_status.add_theme_font_size_override("font_size",21 if value else 18)

func loading(done:int,total:int)->void:
	_preparing(true)
	_loading.visible=total>0 and done<total
	_loading.max_value=maxi(1,total)
	_loading.value=done

func ready_to_play()->void:
	_preparing(false)
	_loading.visible=false
	_status.text="选择角色开启冒险，或自定义种族与职业"
	_status.add_theme_color_override("font_color",Color("ffe6b4"))
	call_deferred("_refresh_saves")

func setup(game:Node)->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pic:=TextureRect.new()
	if ResourceLoader.exists(Backdrop):pic.texture=load(Backdrop)
	pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/threshold.gdshader")
	pic.material=mat
	add_child(pic)
	_left=VBoxContainer.new()
	_right=VBoxContainer.new()
	for bank in [_left,_right]:
		bank.size=Vector2(WIDTH,HEIGHT*3.+GAP*2.)
		bank.add_theme_constant_override("separation",int(GAP))
		add_child(bank)
	for i in game.QUICK_ROLES.size():
		_role(game,_left if i<3 else _right,game.QUICK_ROLES[i],i)
	_middle=Control.new()
	_middle.size=Vector2(540.,900.)
	_middle.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_middle)
	_titles=Control.new()
	_titles.size=Vector2(540.,186.)
	_titles.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_titles.draw.connect(_heading)
	_middle.add_child(_titles)
	_vow=tag("深入地牢，夺回佐特宝珠",24,Color("ffe1a4"),true)
	_vow.position=Vector2(0,638.)
	_vow.size=Vector2(540,47)
	_middle.add_child(_vow)
	_saves=VBoxContainer.new()
	_saves.add_theme_constant_override("separation",7)
	_saves.position=Vector2(0.,529.)
	_saves.size=Vector2(540,191)
	_saves.visible=false
	_middle.add_child(_saves)
	game._saves_row=_saves
	var slbl:=Control.new()
	slbl.custom_minimum_size.y=38.
	slbl.mouse_filter=Control.MOUSE_FILTER_IGNORE
	slbl.draw.connect(_saved_heading.bind(slbl))
	_saves.add_child(slbl)
	_save_title=slbl
	_prev=_page_button(game,-1)
	_next=_page_button(game,1)
	var center:=CenterContainer.new()
	_saves.add_child(center)
	var list:=GridContainer.new()
	_slots=list
	list.columns=2
	list.add_theme_constant_override("h_separation",10)
	list.add_theme_constant_override("v_separation",8)
	center.add_child(list)
	game._saves_hbox=list
	_saves.visibility_changed.connect(_refresh_saves)
	list.child_order_changed.connect(_refresh_saves,CONNECT_DEFERRED)
	var resume:=Button.new()
	resume.visible=false
	resume.text="继续上次冒险"
	resume.pressed.connect(game._on_continue_save_pressed)
	_middle.add_child(resume)
	game._continue_btn=resume
	var custom:=Button.new()
	custom.text="自定义种族与职业"
	custom.size=Vector2(285,56)
	custom.position=Vector2(128.,738.)
	keyface(custom,GOLD,true,"compass")
	custom.pressed.connect(game._on_custom_newgame_pressed)
	_middle.add_child(custom)
	_status=tag("正在点亮地牢的火把…",18,Color("9be6f2"))
	_status.position=Vector2(-21,799.)
	_status.size=Vector2(582.,54.)
	_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_middle.add_child(_status)
	game._title_status_lbl=_status
	_loading=ProgressBar.new()
	_loading.show_percentage=false
	_loading.visible=false
	_loading.size=Vector2(393.,8.)
	_loading.position=Vector2(74.,856.)
	_loading.add_theme_stylebox_override("background",game._make_box(Color(INK,.94),BRONZE,1,2,0,0))
	_loading.add_theme_stylebox_override("fill",game._make_box(JEWEL,Color("edfffb"),1,2,0,0))
	_middle.add_child(_loading)
	_choices=[_left,_right,_saves,custom,_vow]
	_preparing(true)
	var hint:=tag("左手移动   ·   点地寻路   ·   滑动转动视角",17,Color("b4c2d3"))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left=41
	hint.offset_top=-62
	hint.offset_right=520
	hint.offset_bottom=-19
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	add_child(hint)
	var info:=tag("石汤 0.34.1    /    安卓 3D 视觉预览",16,Color("c5bea9"))
	info.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	info.offset_left=-396
	info.offset_top=-62
	info.offset_right=-41
	info.offset_bottom=-19
	info.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	add_child(info)
	resized.connect(_margins)
	_margins()

