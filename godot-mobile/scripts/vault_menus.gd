extends RefCounted
## Presentation of native DCSS menus. Menu items and shortcuts are issued
## by the dungeon client and remain owned by playable_dungeon.gd.
const Art=preload("res://scripts/vault_gallery.gd")
const Icons=preload("res://scripts/moon_icons.gd")
const Potions=preload("res://scripts/ember_potions.gd")
const Portraits=preload("res://scripts/vault_hud.gd")
const Catalog=preload("res://scripts/hero_weapon_catalog.gd")
const MapKey=preload("res://scripts/atlas_key.gd")
const Dawn=Color("ffdd9a")
const Steel=Color("93d3f3")
const Ink=Color("070f1a")
const Verdigris=Color("92dfc1")

static func trim(panel:PanelContainer,pad_x:=14.,pad_y:=12.,large:=false)->void:
	Art.box(panel,pad_x,pad_y,pad_x,pad_y)
	panel.draw.connect(_trim.bind(panel,large))

static func _trim(panel:Control,large:bool)->void:
	var r:=Rect2(Vector2.ZERO,panel.size)
	if panel.size.x<48. or panel.size.y<36.:return
	var rad:=20. if large else 12.
	Art._metal(panel,Rect2(0,7,r.size.x,r.size.y).grow(4.),rad+2.,Color("0509157f"),Color("01050abf"))
	Art._metal(panel,r,rad,Color("e6bf80"),Color("835534"))
	Art._metal(panel,r.grow(-2.5 if large else -2.),rad-1.,Color("182c41"),Color("070d18"))
	Art._border(panel,r.grow(-7. if large else -5.),rad-3.,Color("dfb67270"),1.1)
	var center:=r.size*.5
	for i in [-1,1]:
		for j in [-1,1]:
			var p:=center+Vector2(i,j)*(center-Vector2.ONE*(rad*.704))
			Art._star(panel,p,5.4 if large else 3.,9. if large else 5.,Dawn)
			Art._star(panel,p,2.4 if large else 1.,5. if large else 2.,Color("97613d"))
			if large:
				panel.draw_line(p-Vector2(11.*i,6.*j),p-Vector2(78.*i,6.*j),Color("ffe5afce"),1.21,true)
	if large:
		var line_y:=94.
		panel.draw_line(Vector2(42.,line_y),Vector2(r.size.x-42.,line_y),Color("a9936b99"),1.2,true)
		Art._star(panel,Vector2(center.x,line_y),11.,4.,Dawn)
		Art._star(panel,Vector2(center.x,line_y),5.,2.,Ink)

static func badge(icon:String,sz:float,tint:Color=Dawn)->Control:
	var b:=Control.new()
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.custom_minimum_size=Vector2.ONE*sz
	b.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	b.draw.connect(_emblem.bind(b,icon,tint))
	return b

static func _emblem(owner:Control,icon:String,col:Color)->void:
	var radius:=minf(owner.size.x,owner.size.y)*.489
	var pos:=owner.size*.5
	owner.draw_circle(pos,radius,Color("0c1a29"),true,-1.,true)
	owner.draw_arc(pos,radius,0.,TAU,40,Color(col,.77),1.4,true)
	owner.draw_arc(pos,radius-3.9,0.,TAU,40,Color(col,.29),1.,true)
	Icons.new(owner).draw_symbol(icon,pos,radius*1.16,col)

static func decorate_row(button:Button,glyph:String,mark:Color,side:String="",key:String="",liquid:Color=Color("d7505a"))->void:
	var art:=Control.new()
	art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	art.show_behind_parent=true
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.draw.connect(_row.bind(art,button,glyph,mark,side,key,liquid))
	button.add_child(art)
	for sig in [button.mouse_entered,button.mouse_exited,button.button_down,button.button_up]:
		sig.connect(art.queue_redraw)
	var space:=StyleBoxEmpty.new()
	var small:=key.is_empty()
	space.content_margin_left=(13. if glyph.is_empty() else (53. if small else 113.))
	space.content_margin_right=120. if side!="" else (16. if small else 33.)
	space.content_margin_top=5.
	space.content_margin_bottom=5.
	for state in ["normal","pressed","hover","focus","hover_pressed","disabled"]:button.add_theme_stylebox_override(state,space)
	button.focus_mode=Control.FOCUS_NONE
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_override("font",Art.Semi if small else Art.Bold)
	button.add_theme_font_size_override("font_size",17 if small else 22)
	button.add_theme_constant_override("outline_size",2)
	button.add_theme_color_override("font_outline_color",Color("050b15"))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		button.add_theme_color_override(state,Color("fff1d6") if mark!=Color("f58465") else Color("ffd5be"))
	button.custom_minimum_size.y=maxf(button.custom_minimum_size.y,45. if small else 70.)

static func _row(o:Control,b:Button,icon:String,col:Color,side:String,key:String,liquid:Color=Color("d7505a"))->void:
	var s:=o.size
	if s.x<24. or s.y<21.:return
	var small:=key.is_empty()
	var r:=Rect2(Vector2.ZERO,s).grow(-1.)
	var c:=s*.5
	var hot:=b.button_pressed or b.is_hovered()
	var base:=Color("152839").lerp(col,.235 if hot else (.072 if side!="" or col==Color("f58465") else .015))
	Art._metal(o,r,8.,base,Color("0c1725"))
	Art._border(o,r,8.,Color(col,.94 if hot else .48),1.6 if hot else 1.09)
	if icon!="":
		if not small:
			var p:=Vector2(76.,c.y)
			o.draw_circle(p,27.,Color("0b1b29"),true,-1.,true)
			o.draw_arc(p,27.,0.,TAU,40,Color(col,.68),1.3,true)
			o.draw_string(Art.Bold,Vector2(6.,c.y+7.),key,HORIZONTAL_ALIGNMENT_CENTER,39.,21,col)
			o.draw_line(Vector2(43.,13.),Vector2(43.,s.y-13.),Color(col,.33),1.,true)
		if icon.begins_with("face/"):
			var face:Texture2D=Portraits.HEROES.get(icon.trim_prefix("face/"))
			if face:
				o.draw_texture_rect(face,Rect2(44.,c.y-33.,66.,66.),false)
				Art._metal(o,Rect2(44.,c.y+15.,66.,18.),1.,Color(Ink,0.),Color(Ink,.91))
		else:
			Icons.new(o).draw_symbol(icon,Vector2(25. if small else 76.,c.y),24. if small else 34.,col,liquid)
	if side!="":
		var pill:=Rect2(s.x-114,c.y-16.,96.,32.)
		Art._metal(o,pill,7.,Color("1c453e"),Color("103337"))
		Art._border(o,pill,7.,Color(Verdigris,.51))
		o.draw_string(Art.Bold,pill.position+Vector2(0.,22.),side,HORIZONTAL_ALIGNMENT_CENTER,pill.size.x,17,Verdigris)
	elif not small:
		Art._star(o,Vector2(s.x-21,c.y),3.7,7.,col)

static func classify(category:String,item:String)->String:
	if "盾" in item:return "shield"
	if "斧" in item:return "axe"
	if "弓" in item or "弩" in item:return "bow"
	for word in ["袍","护甲","衣物","防具","盔甲"]:
		if word in category or word in item:return "armor"
	if "武器" in category:return "sword"
	if "药" in category:return "vial"
	if "卷" in category or "书" in category:return "scroll"
	if "饰" in category or "珠" in category:return "crystal"
	return "bag"

static func item(button:Button,group:String,hotkey:int)->void:
	var key:=String.chr(hotkey) if hotkey>32 and hotkey<127 else "·"
	var label:=button.text
	var state:=""
	if label.begins_with(key+" - "):label=label.trim_prefix(key+" - ")
	for pair in [["（已穿戴）","已穿戴"],["（已装备）","已装备"],["（武器）","已手持"],["（左手）","左手"],["（右手）","右手"]]:
		if label.ends_with(pair[0]):
			state=pair[1]
			label=label.trim_suffix(pair[0])
			break
	var icon:=classify(group,label)
	var tint:=Dawn
	var liquid:=Color("d7505a")
	if icon in ["armor","shield"]:tint=Steel
	elif icon=="crystal":tint=Verdigris
	elif icon=="vial":
		var pspec:=Potions.color_for(label)
		tint=pspec.get("accent",Color("ffd0b4"))
		liquid=pspec.get("col",Color("d7505a"))
	button.text=label
	decorate_row(button,icon,tint,state,key,liquid)

static func portrait(card:Control,game:Node)->void:
	var s:=card.size
	if minf(s.x,s.y)<128.:return
	var head:=Vector2(s.x*.5,s.y*.5-35.)
	var key:=Portraits.face_for(str(game._world._hero_species_key))
	var state:Dictionary=game._p_state
	var idx:=Art.KINDS.find(key)
	var accent:Color=Art.TINT[idx] if idx>=0 else Dawn
	var rim:=Rect2(Vector2.ZERO,s).grow(-1.5)
	Art._metal(card,rim,17.,Color("111e2d").lerp(accent,.10),Ink)
	Art._border(card,rim,17.,Color(accent,.59))
	var rad:=minf(103.,s.y*.282)
	head.y=s.y*.5-38.
	for radius in [rad*.84,rad-5.,rad,rad+7.]:
		card.draw_arc(head,radius,0.,TAU,88,Color(accent,.58 if radius==rad else .28),1.33,true)
	for j in 24:
		var n:=Vector2.from_angle(float(j)*TAU/24.)
		card.draw_line(head+n*(rad-5.),head+n*(rad+10. if j%3==0 else rad+4.),Color(accent,.61),1.2,true)
		if j%3==0:Art._star(card,head+n*(rad+11.),3.,5.,accent)
	if Portraits.HEROES.has(key):
		var rect:=Rect2(head-Vector2(rad*.94,rad*1.14),Vector2(rad*1.88,rad*2.3))
		card.draw_texture_rect(Portraits.HEROES[key],rect,false)
		var fade:=Rect2(rect.position+Vector2(0.,rect.size.y-54.),Vector2(rect.size.x,54.))
		Art._metal(card,fade,1.,Color(Ink,.0),Color(Ink,.97))
	else:
		Icons.new(card).draw_symbol("compass",head,rad*1.31,accent)
	var y:=head.y+rad+8.
	var seal:=Rect2(35.,y-22.,s.x-70.,39.)
	Art._metal(card,seal,11.,Color("2b3845"),Color("101621"))
	Art._border(card,seal,11.,Color(accent,.74))
	var species:=str(state.get("species",""))
	var xl:=int(state.get("xl",1))
	var name0:="%s · %d 级" % [species,xl]
	card.draw_string(Art.Bold,Vector2(13.,y+4.),name0,HORIZONTAL_ALIGNMENT_CENTER,s.x-26.,19,Art.RICE)
	var row:=head.y+rad+43.
	for i in 3:
		var x:=s.x*i/3.
		card.draw_string(Art.Semi,Vector2(x,row),["护甲","闪避","格挡"][i],HORIZONTAL_ALIGNMENT_CENTER,s.x/3.,16,Color("b7c5db"))
		card.draw_string(Art.Bold,Vector2(x,row+27.),str(int(state.get(["ac","ev","sh"][i],0))),HORIZONTAL_ALIGNMENT_CENTER,s.x/3.,23,Dawn)
	if s.y>=450.:
		var tag:=str(state.get("title",""))
		card.draw_string(Art.Bold,Vector2(9.,39.),tag,HORIZONTAL_ALIGNMENT_CENTER,s.x-18.,21,Dawn)
		card.draw_string(Art.Semi,Vector2(4.,s.y-32.),"金币  %d" % int(state.get("gold",0)),HORIZONTAL_ALIGNMENT_CENTER,s.x-8.,19,Dawn)


static func action_menu(game:Node, kind:String, title:String)->void:
	var cast:=kind=="spell"
	var learn:=title.to_lower().contains("memoris") or "记忆" in title
	var items:Array=game._active_menu_items
	var slots:Array=game._p_state.get("haoke_spells",[])
	var mp:=int(game._p_state.get("mp",0))
	game._menu_title_lbl.text=("记忆法术" if learn else ("施放法术" if "cast" in title.to_lower() else "法术书")) if cast else "选择预备动作"
	game._menu_more_lbl.text=("点选法术，按原版提示完成施放　·　关闭返回可取消" if cast and not learn else ("点选需要记忆的法术" if learn else "选中后用「预备」瞄准，也可在「更多」中直接使用"))
	game._menu_shell.custom_minimum_size=Vector2(913.,clampf(279.+items.size()*86.,390.,739.))
	var hb:=HBoxContainer.new()
	hb.add_theme_constant_override("separation",20)
	hb.add_child(badge("crystal" if cast else "bow",54.,Steel))
	hb.add_child(Art.tag("魔力  %d / %d"%[mp,int(game._p_state.get("mp_max",0))] if cast else "法术、弹药与物品",22,Steel,true))
	game._menu_vbox.add_child(hb)
	for it in items:
		var codes:Array=it.get("hotkeys",[])
		var hk:=int(codes[0]) if not codes.is_empty() else 0
		var raw:String=game._client._strip_dcss_tags(str(it.get("text",""))).strip_edges()
		if raw=="":continue
		var s:String=game._localize_hero_ids(raw)
		var ribbon:=""
		var symbol:="quill" if cast else "reticle"
		var tint:=Steel if cast else Dawn
		for spell:Dictionary in slots:
			var en:=str(spell.get("en",""))
			var zh:=str(spell.get("zh",en))
			if (not en.is_empty() and en in raw) or (not zh.is_empty() and zh in raw):
				var cost:=int(spell.get("mp",0))
				var fail:=int(spell.get("fail",0))
				var elem:=int(spell.get("el",0))
				s=zh+"     ·     消耗 %d 魔力"%cost
				ribbon="失败 %d%%"%fail
				tint=Color("ffa060") if elem==1 else Steel
				symbol="fire" if elem==1 else "crystal"
				if cost>mp:tint=Color("f58465")
				break
		if hk==0 or int(it.get("level",2))<=1:
			game._menu_vbox.add_child(Art.tag(s,18,Dawn))
			continue
		var b:=Button.new()
		if s.length()>4 and s.substr(1,3) in [" - "," + "," # "]:s=s.substr(4)
		b.text=s.replace("Abil: ","能力　").replace("（已备箭）","（已预备）").replace("Cast: ","施放　").replace("Throw: ","投掷　").replace("Evoke: ","唤起　").replace("Fire: ","发射　")
		decorate_row(b,symbol,tint,ribbon,String.chr(hk) if hk>=32 and hk<127 else "·")
		b.custom_minimum_size.y=78
		b.pressed.connect(func():game._client.send_key(hk))
		game._menu_vbox.add_child(b)
	if not cast:
		var clear:=Button.new()
		clear.text="清空预备栏"
		decorate_row(clear,"bag",Dawn,"","–")
		clear.pressed.connect(func():game._client.send_char("-"))
		game._menu_vbox.add_child(clear)
	game._menu_overlay.show()

# The native colour on a background is the game's own recommendation.
# Keep all selectable rows and their case-sensitive letters, including 'A'.
static func origin_choice(game:Node,menu:Dictionary,buttons:Array,title:String)->void:
	var species:bool="species" in title or "种族" in title
	var career:bool="background" in title or "职业" in title
	var equip:bool="初始武器" in str(menu.get("prompt","")) or "weapon" in str(menu.get("prompt","")).to_lower()
	var popup:PanelContainer=game._menu_shell
	game._menu_backdrop.show()
	var groups:=4 if species or career else 3
	popup.custom_minimum_size=Vector2(1344.,735.) if groups==4 else Vector2(1192.,clampf(198.+ceilf(buttons.size()/3.)*95.,371.,727.))
	if species:
		game._chosen_ancestry=""
		game._menu_title_lbl.text="出身　·　选择种族"
		game._menu_more_lbl.text="种族影响属性、天赋和技能成长。轻触头像继续选择职业。"
	elif career:
		game._menu_title_lbl.text="职业　·　"+(game._chosen_ancestry if game._chosen_ancestry!="" else "选择初始职业")
		game._menu_more_lbl.text="金色标记为推荐搭配。职业决定初始装备和技能，入场后仍可自由发展。"
	elif equip:
		game._menu_title_lbl.text="初始武器　·　"+title.get_slice("·",1).strip_edges().trim_suffix("。")
		game._menu_more_lbl.text="资质越高，训练对应技能需要的经验越少。轻触武器开始冒险。"
	else:
		game._menu_title_lbl.text="选择出身" if "Welcome" in title else title
	var grid:=GridContainer.new()
	grid.columns=groups
	grid.add_theme_constant_override("h_separation",10)
	grid.add_theme_constant_override("v_separation",9)
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.set_meta("picked",false)
	game._menu_vbox.add_child(grid)
	var items:=buttons.duplicate()
	if species or career:
		items.sort_custom(func(a,b):
			var x:=int(a.get("hotkey",0))
			var y:=int(b.get("hotkey",0))
			return x+(64 if x<97 else 0)<y+(64 if y<97 else 0))
	for b:Dictionary in items:
		if bool(b.get("disabled",false)):continue
		var code:=int(b.get("hotkey",0))
		if code<=0:continue
		var text:String=game._extract_btn_text(b)
		if text=="":continue
		var hk:=String.chr(code)
		var btn:=Button.new()
		btn.text=text.trim_prefix(hk+" - ").strip_edges()
		btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y=70. if groups==4 else 80.
		var accent:=Steel
		var icon:="compass"
		var badge0:=""
		if species:
			var key:=Portraits.face_for(Catalog.pick_hero_spec("",btn.text).key)
			icon="face/"+key
			var idx:=Art.KINDS.find(key)
			accent=Art.TINT[idx] if idx>=0 else Color("caa46e")
		elif career:
			var hot:bool="<yellow>" in str(b.get("labels",[]))
			accent=Dawn if hot else Color("8faabb")
			icon=_calling(btn.text)
		elif equip:
			accent=Dawn
			icon=_calling(btn.text)
			if btn.text.contains("资质"):
				badge0="资质 "+btn.text.get_slice("资质",1).strip_edges()
				btn.text=btn.text.get_slice("资质",0).strip_edges()
		decorate_row(btn,icon,accent,badge0,hk)
		if career and accent==Dawn:
			btn.add_theme_color_override("font_color",Color("ffcd6f"))
		btn.pressed.connect(func():
			if bool(grid.get_meta("picked",false)):return
			grid.set_meta("picked",true)
			for ch in grid.get_children():
				if ch is BaseButton:ch.disabled=true
			if species:game._chosen_ancestry=btn.text
			game._world.play_ui_click()
			if species:
				game._menu_more_lbl.text=MapKey.say("已选种族，正在展开职业列表…","Loading backgrounds…")
			elif career:
				game._menu_more_lbl.text=MapKey.say("已选职业，正在准备开局…","Preparing starting gear…")
			elif equip:
				game._menu_more_lbl.text=MapKey.say("正在生成地牢，请稍候…","Generating dungeon, please wait…")
			else:
				game._menu_more_lbl.text=MapKey.say("正在进入下一项…","Continuing…")
			game._client.send_key(code))
		grid.add_child(btn)
	game._menu_overlay.show()

static func _calling(label:String)->String:
	for group in [["ice","冰"],["rapier","细剑"],["trident","三叉戟","长枪"],["flail","连枷"],["fist","徒手","武僧","拳"],["bow","弓","猎人","射手","弩"],["axe","斧","狂战","锻造","锤"],["armor","战士","骑士"],["fire","火","灰烬"],["compass","荒野","流浪","空间"],["reticle","潜探","强盗"],["quill","巧匠","附魔","召唤","咒术"],["crystal","死灵","变形","冰","风","土元"],["vial","炼金"]]:
		for i in range(1,group.size()):
			if label.contains(group[i]):return group[0]
	return "sword"

static func question_menu(game:Node,prompt:String)->bool:
	var yes:Dictionary={}
	var no:Dictionary={}
	var total:=0
	for item:Dictionary in game._active_menu_items:
		var keys:=Array(item.get("hotkeys",[]))
		if keys.is_empty():continue
		total+=1
		var key:=int(keys[0])
		if key in [89,121]:yes={"key":key}
		if key in [78,110]:no={"key":key}
	if total!=2 or yes.is_empty() or no.is_empty():return false
	var faith:bool="背弃信仰" in prompt or "renounce your" in prompt.to_lower()
	var danger:bool=faith or "离开地牢" in prompt or "放弃" in prompt or "失败" in prompt
	game._menu_shell.custom_minimum_size=Vector2(894.,324. if prompt.length()<38 else 373.)
	var ends:bool="离开地牢" in prompt
	game._menu_title_lbl.text="离开地牢" if ends else ("背弃信仰" if faith else "确认选择")
	var note:=Art.tag(prompt,23,Color("fac4a2") if danger else Color("fff3dc"),true)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.y=58.
	note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	game._menu_vbox.add_child(note)
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",22)
	game._menu_vbox.add_child(row)
	for reply in [no,yes]:
		var positive:bool=reply==yes
		var b:=Button.new()
		b.text=(("确认离开" if positive else "继续探索") if ends else ("确定" if positive else "取消"))
		if faith:b.text="确认背弃" if positive else "保留信仰"
		b.custom_minimum_size=Vector2(287.,66.)
		var col:=Color("f78365") if danger and positive else (Dawn if positive else Verdigris)
		Art.keyface(b,col,positive!=danger,"up" if positive and ends else ("mark" if positive else "shield"))
		# In particular a prompt may open another yes/no prompt immediately.
		# Never let the old button confirm the following question.
		b.pressed.connect(func():
			if row.is_queued_for_deletion() or not row.is_visible_in_tree() or row.has_meta("sent"):return
			if not game._in_game or game._is_dead or game._returning_to_lobby or not game._client.is_core_connected():return
			if game._active_menu.get("tag","")!="prompt":return
			row.set_meta("sent",true)
			for other in row.get_children():other.disabled=true
			game._client.send_key(int(reply.key))
		)
		row.add_child(b)
	game._menu_more_lbl.text="按返回键或点右上角，可取消本次选择。"
	game._menu_overlay.show()
	return true


static func record_seal(layer:Control,game:Node)->void:
	var center:=layer.size*.5
	var won:bool=game._last_death_won
	var edge:=Dawn if won else Color("dba26d")
	var back:=Color("3e3031") if not won else Color("0d3a42")
	var key:=Portraits.face_for(str(game._world._hero_species_key))
	for side in [-1.,1.]:
		var p:=center+Vector2(69.*side,0.)
		layer.draw_line(p,p+Vector2(193.*side,0.),Color(edge,.7),1.3,true)
		for i in 11:
			var d:=Vector2(43.+i*9.,39.-pow(float(i),1.7)*.74)
			var tangent:=Vector2(9.,-1.26*pow(maxf(.1,float(i)),.7))
			var leaf:=tangent.rotated(-.71)*(1.77-.054*i)
			for s in [-1,1]:
				var axis:Vector2=leaf if s==1 else tangent.rotated(.55)*(1.56-.056*i)
				var w:=axis.orthogonal()*.18
				var poly:=PackedVector2Array()
				for v:Vector2 in [d,d+axis*.44+w,d+axis,d+axis*.42-w]:
					poly.append(center+Vector2(v.x*side,v.y))
				layer.draw_colored_polygon(poly,Color(edge,.52+i*.044))
		Art._star(layer,center+Vector2(268.*side,0.),4.5,8.6,edge)
		Art._star(layer,center+Vector2(243.*side,0.),3.4,5.4,edge)
	layer.draw_circle(center,63.,Ink,true,-1.,true)
	layer.draw_circle(center,55.,back,true,-1.,true)
	for r in [55.,59.,62.]:layer.draw_arc(center,r,0.,TAU,96,Color(edge,1. if r==59. else .56),1.74,true)
	if Portraits.HEROES.has(key):
		layer.draw_texture_rect(Portraits.HEROES[key],Rect2(center-Vector2(56.,61.),Vector2(112.,112.)),false)
		Art._metal(layer,Rect2(center+Vector2(-56.,18.),Vector2(112.,33.)),1.,Color(Ink,0.),Color(Ink,.98))
	Art._star(layer,center+Vector2(0.,52.),13.,17.,edge)
	Art._star(layer,center+Vector2(0.,52.),6.,9.,Color("fff5da"))
