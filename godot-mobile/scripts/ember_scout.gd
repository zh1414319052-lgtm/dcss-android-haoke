extends Control
## One native creature reader. The summary and the original description
## share a scroll container. Only an explicit spell button can send a key.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Catalog=preload("res://scripts/ember_bestiary.gd")
const Readout=preload("res://scripts/ember_opponent.gd")
const Sigil=preload("res://scripts/ember_sigils.gd")
const RISKS:=[Color("8ce1bc"),Color("f6d590"),Color("ffac75"),Color("ff826d")]
const MAGIC:=Color("c4b0ff")
const ICE:=Color("93d8ff")
var game:Node
var packet:Dictionary
var page:Dictionary
var list:VBoxContainer
var source:Label
var toggle:Button
var _sent:=false
var _unlocked:=false

func _copy(s:String)->String:
	return game._localize_hero_ids(s)

func _label(text:String,color:Color,px:=23,bold:=false)->Label:
	var l:=Label.new()
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font",Art.Bold if bold else Art.Semi)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.add_theme_constant_override("line_spacing",6)
	l.text=text
	list.add_child(l)
	return l

func _row(h:float,cb:Callable)->Control:
	var row:=Control.new()
	row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.y=h
	row.draw.connect(_render_row.bind(cb,row))
	list.add_child(row)
	return row

func _render_row(cb:Callable,o:Control)->void:
	if o.size.x>380. and o.size.y>12.:cb.call(o)

func _heading(t:String,body:String="",accent:=Art.GOLD)->void:
	_row(45.,func(o):
		var r:=Rect2(Vector2.ZERO,o.size)
		Art.gradient(o,r,Color(accent,.103),Color(accent,.0),true)
		Frame._star(o,Vector2(17.,22.5),6.,11.,accent)
		Art.write(o,t,Vector2(38.,31.),24,accent,294.,HORIZONTAL_ALIGNMENT_LEFT,true)
		if not body.is_empty():Art.write(o,body,Vector2(291.,30.),21,Art.MUTE,r.size.x-309.,HORIZONTAL_ALIGNMENT_RIGHT)
	)

func _attack(o:Control,entry:Array)->void:
	var r:=Rect2(Vector2.ZERO,o.size)
	var left:float=r.size.x*.36
	Frame._metal(o,r,8.,Color("14283c"),Color("101c2b"))
	Art.Icons.new(o).draw_symbol("strike",Vector2(31.,r.size.y*.5),34.,Art.GOLD)
	Art.write(o,_copy(entry[0]),Vector2(59.,38.),24,Art.PALE,left-69.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var fx:=str(entry[2])
	var amount:=str(entry[1])
	var width:=r.size.x-left-15.
	if not fx.is_empty():
		var space_for_effect:=minf(width*.71,Art.Semi.get_string_size(fx,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+15.)
		Art.write(o,fx,Vector2(left+width-space_for_effect,37.),22,Art.STRAW,space_for_effect,HORIZONTAL_ALIGNMENT_RIGHT)
		width-=space_for_effect+9.
	var hit_text:="起手无伤" if amount=="0" and str(entry[0])=="缠绕" and "持续缠绕" in fx else "最高 "+amount
	Art.write(o,hit_text,Vector2(left,38.),25,Art.ROSE,width,HORIZONTAL_ALIGNMENT_LEFT,true)

func _spell(sp:Dictionary)->void:
	if _sent or not is_visible_in_tree() or not game._menu_overlay.visible:return
	if game._active_ui_stack.is_empty() or not is_same(game._active_ui_stack.back(),packet):return
	if game._is_dead or game._returning_to_lobby or not game._in_game or not game._client.is_core_connected():return
	if sp.key.is_empty():return
	# Server-provided key mapped by the reader to describe_spell(). The next
	# menu is a child of this panel, never a player cast or menu shortcut.
	_sent=true
	game._client.send_key(sp.key.unicode_at(0))

func _book_row(sp:Dictionary,b:Button)->void:
	if b.size.x<380. or b.size.y<24.:return
	var r:=Rect2(Vector2.ZERO,b.size)
	var accent:=Art.ROSE if sp.near else MAGIC
	var pressed:=b.button_pressed
	Frame._metal(b,r,10.,Color("3c3753") if pressed else Color("202b45"),Color("0c1526"))
	Frame._border(b,r,10.,Color(accent,.88 if pressed else .37),1.5)
	var icon:=Sigil.n_of(str(sp.raw))
	if icon>=0:
		b.draw_texture_rect_region(Sigil.picture(icon),Rect2(9.,5.,58.,58.),Sigil.region(icon))
	else:
		Art.Icons.new(b).draw_symbol("crystal",Vector2(38.,34.),39.,accent)
	Art.write(b,sp.name,Vector2(79.,43.),25,Art.PALE,r.size.x*.32-87.,HORIZONTAL_ALIGNMENT_LEFT,true)
	if sp.effect!="":Art.write(b,sp.effect,Vector2(r.size.x*.32,42.),22,Art.STRAW,r.size.x*.364)
	if sp.range!="":Art.write(b,"射程 "+str(sp.range)+" 格",Vector2(r.size.x*.70,42.),22,accent,r.size.x*.169,HORIZONTAL_ALIGNMENT_LEFT,true)
	if not b.disabled:
		Art.write(b,"详情  ›",Vector2(r.size.x-121.,42.),22,Art.GOLD,98.,HORIZONTAL_ALIGNMENT_RIGHT)

func _abilities()->void:
	for section:Dictionary in page.books:
		_heading("法术与能力",section.heading if section.heading!="法术与能力" else "",MAGIC)
		for sp:Dictionary in section.spells:
			var b:=Art.blank(list,str(sp.name),_spell.bind(sp))
			b.set_meta("native_spell",sp.key)
			b.disabled=sp.key.is_empty()
			b.custom_minimum_size=Vector2(0.,68.)
			b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			b.draw.connect(_book_row.bind(sp,b))
	if not page.books.is_empty():
		_label("射程标红时，你在法术范围内。伤害中的 d 表示掷骰，前面是次数，后面是每颗骰子的面数。",Art.MUTE,20)

func _reveal()->void:
	if not is_visible_in_tree() or not is_instance_valid(source):return
	source.visible=not source.visible
	toggle.text="收起原版资料" if source.visible else "查看原版资料"
	toggle.queue_redraw()

func _full_text(m:Dictionary)->String:
	var body:=str(m.get("body",m.get("text","")))
	var spell_lines:=PackedStringArray()
	for group:Dictionary in page.books:
		if group.label!="":spell_lines.append(group.label)
		for sp:Dictionary in group.spells:
			spell_lines.append(str(sp.raw)+"   "+str(sp.original))
	var spell_text:="\n".join(spell_lines)
	if "SPELLSET_PLACEHOLDER" in body:body=body.replace("SPELLSET_PLACEHOLDER",spell_text+"\n")
	elif not spell_text.is_empty():body+="\n"+spell_text
	for token in ["status","quote"]:
		var extra:=str(m.get(token,"")).strip_edges()
		if extra!="":body+="\n\n"+extra
	return DcssClient._strip_dcss_tags(body).strip_edges()

func present(controller:Node,m:Dictionary,info:Dictionary)->void:
	game=controller
	packet=m
	page=info
	_unlocked=int(page.id)>=0 and game._journal.book.has(str(int(page.id)))
	list=game._menu_vbox
	name="Opponent"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y=265.
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	list.add_child(self)
	var s:Dictionary=page.values
	var profile:=PackedStringArray()
	if s.has("Class"):profile.append(Readout.CLASS.get(s.Class,s.Class))
	if s.has("Size"):profile.append(Readout.SIZE.get(s.Size,s.Size))
	if s.has("Int"):profile.append(Readout.INTEL.get(s.Int,s.Int))
	game._menu_title_lbl.text=page.title+("     ·     "+"   ".join(profile) if not profile.is_empty() else "")
	game._menu_more_lbl.text="上下滑动查看更多资料"+("    ·    轻触法术查看详情" if not page.books.is_empty() else "")
	if not page.attacks.is_empty():
		_heading("攻击方式","每种攻击的伤害上限   ·   实际伤害会受防御等因素影响")
		for entry:Array in page.attacks:_row(58.,_attack.bind(entry))
	if not page.books.is_empty():_abilities()
	var facts:=PackedStringArray()
	if page.strikes.size()>1 or (page.strikes.size()==1 and page.strikes[0][0]!=""):
		var a:=PackedStringArray()
		for item in page.strikes:a.append(_copy(item[0])+"  "+item[1])
		facts.append("你的命中率    "+"   ·   ".join(a))
	if page.notice!="":facts.append("每回合察觉你的概率    "+page.notice)
	if page.speed!="":facts.append("速度    "+page.speed)
	if s.has("Regen"):facts.append("生命恢复    "+str(s.Regen))
	for k:String in Readout.WARDS:
		if s.get(k,"") not in ["","...","..","."]:facts.append(Readout.WARDS[k]+"抗性    "+str(s[k]))
	if not facts.is_empty() or not page.traits.is_empty() or page.status!="":
		_heading("行动与状态","命中率为当前条件下的估计值",ICE)
		if not facts.is_empty():_label("\n".join(facts),Art.PALE)
		if not page.traits.is_empty():_label("，".join(page.traits)+"。",Art.STRAW,22)
		if page.status!="":_label(_copy(page.status),Art.STRAW,22)
	if not page.lore.is_empty() or page.quote!="":
		_heading("地牢见闻")
		if not page.lore.is_empty():_label(_copy("\n".join(page.lore)),Art.PALE,23)
		if page.quote!="":_label(page.quote,Art.MUTE,21)
	if not page.unclear.is_empty():
		_heading("补充资料")
		_label(_copy("\n".join(page.unclear)),Art.MUTE,22)
	toggle=Art.action(list,"查看原版资料",_reveal,"scroll",false,23)
	toggle.name="Native"
	toggle.custom_minimum_size.y=72.
	source=_label(_full_text(m),Art.MUTE,22)
	source.name="Source"
	source.hide()
	(list.get_parent() as ScrollContainer).scroll_vertical=0


func _art_face(r:Rect2)->void:
	var t:=str(page.values.get("Threat",""))
	var idx:=int(Readout.LEVEL.get(t,-1))
	var color:Color=RISKS[idx] if idx>=0 else Art.GOLD
	Frame._metal(self,r,12.,color,Art.BRASS)
	var pic:=r.grow(-3.)
	if _unlocked:
		Catalog.paint(self,int(page.id),pic)
	elif page.title=="狐火":
		draw_texture_rect_region(Sigil.picture(0),pic,Sigil.region(0))
	else:
		Frame._metal(self,pic,10.,Color("25384c"),Color("071321"))
		for i in 3:
			draw_arc(pic.get_center(),65.+8.*i,0.,TAU,68,Color(color,.33),1.25,true)
		Art.Icons.new(self).draw_symbol("compass",pic.get_center(),115.,color)
	Art.gradient(self,Rect2(pic.position.x,pic.end.y-109.,pic.size.x,109.),Color(Art.INK,0.),Color(Art.INK,.96))
	Frame._border(self,r.grow(-8.),8.,Color(color,.39),1.4)
	var cp:=r.get_center()
	var hp:=r.end.y-41.
	for i in [-1,1]:
		Frame._star(self,Vector2(cp.x+i*92.,hp+6.),5.,8.,color)
	var title:="威胁   "+str(Readout.THREAT[t]) if idx>=0 else str(page.title)
	Art.middle(self,title,Rect2(cp.x-86.,hp-14.,172.,42.),25,color)

func _figures(r:Rect2)->void:
	var figures:Dictionary=page.values
	var mine:="—" if page.strikes.is_empty() else str(page.strikes[0][1])
	var theirs:="—" if page.theirs=="" else str(page.theirs)
	var hp:=str(figures.get("Max HP","—")).replace("~","约 ")
	var label:="你的命中率" if page.strikes.size()<2 else "主攻击命中率"
	var chips:=[[label,mine,Art.JADE],["对方命中率",theirs,Art.ROSE],["生命上限",hp,Art.GOLD]]
	var span:=r.size.x/3.
	for i in 3:
		var chip:Array=chips[i]
		var rect:=Rect2(r.position.x+i*span+2.,r.position.y,span-4.,108.)
		var tone:Color=chip[2]
		Frame._metal(self,rect,9.,Color("1d3146"),Color("0b1729"))
		Frame._border(self,rect,9.,Color(tone,.42),1.32)
		Art.gradient(self,rect.grow(-5.),Color(tone,.078),Color(tone,.0))
		Art.middle(self,chip[0],Rect2(rect.position.x,rect.position.y+5.,rect.size.x,35.),23,Art.PALE,false)
		Art.middle(self,chip[1],Rect2(rect.position.x+14.,rect.position.y+35.,rect.size.x-28.,61.),43 if str(chip[1]).length()<=6 else 32,tone)
		var p:=rect.get_center()+Vector2.DOWN*51.
		Frame._star(self,p,4.,5.5,tone)
	var found:=PackedStringArray()
	for key in ["AC","EV","Will","SH"]:
		if figures.has(key):found.append(Readout.PIPS[key]+"  "+str(figures[key]))
	if not found.is_empty():
		for i in found.size():
			var width:=r.size.x/found.size()
			Art.middle(self,found[i],Rect2(r.position.x+i*width,r.position.y+111.,width,43.),22,Art.STRAW)
			if i>0:Frame._star(self,Vector2(r.position.x+i*width,r.position.y+132.),3.,5.,Art.BRASS)

func _draw()->void:
	if page.is_empty() or size.x<425.:return
	var portrait:=Rect2(4.,5.,251.,251.)
	_art_face(portrait)
	var rect:=Rect2(portrait.end.x+18.,5.,size.x-278.,251.)
	_figures(rect)
	var width:=rect.size.x-55.
	var header:="交战前"
	var body:="留意地形、状态和本回合的距离。命中率不代表射线畅通。"
	if _unlocked:
		header=Catalog.FOES[page.id][0]
		body=Catalog.FOES[page.id][1]
	elif page.title=="狐火":
		header="狐火"
		body="火焰会自行追踪目标。墙壁和狭窄的过道容易堵住它的路径。"
	elif not page.traits.is_empty():
		header="特性"
		body="，".join(page.traits.slice(0,2))+"。"
	var base:=Rect2(rect.position.x+2.,163.,rect.size.x-4.,94.)
	Frame._metal(self,base,10.,Color("272837"),Color("111c2b"))
	Art.gradient(self,base.grow(-5.),Color("bb824023"),Color("86461e00"),true)
	Frame._star(self,Vector2(base.position.x+18.,base.position.y+20.),5.,8.,Art.GOLD)
	Art.write(self,header,Vector2(base.position.x+36.,base.position.y+29.),22,Art.GOLD,width,HORIZONTAL_ALIGNMENT_LEFT,true)
	var lines:=Art.Semi.get_string_size(body,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x>width
	if lines:
		draw_multiline_string(Art.Semi,Vector2(base.position.x+21.,base.position.y+53.),body,HORIZONTAL_ALIGNMENT_LEFT,width,20,2,Art.PALE,TextServer.BREAK_MANDATORY|TextServer.BREAK_GRAPHEME_BOUND)
	else:Art.write(self,body,Vector2(base.position.x+21.,base.position.y+66.),22,Art.PALE,width)
