extends RefCounted
## Single-select native menus. The desktop can still use the exact hotkeys.
## No new key is derived from item order, ability name or inventory letters.
const Art=preload("res://scripts/ember_art.gd")
const Wands=preload("res://scripts/ember_wands.gd")
const Potions=preload("res://scripts/ember_potions.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Frame=Art.Frame
const NAMES:={
	"Berserk":"狂暴","Trog's Hand":"特罗格之手","Brothers in Arms":"并肩作战",
	"Renounce Religion":"背弃信仰","Renounce religion":"背弃信仰","Convert to Beogh":"皈依比奥格",
	"Breathe Fire":"喷吐火焰","Breathe Frost":"喷吐寒霜","Breathe Steam":"喷吐蒸汽",
	"Breathe Acid":"喷吐酸液","Breathe Lightning":"喷吐闪电","Breathe Poison Gas":"喷吐毒气",
	"Spit Poison":"喷毒","Blink":"闪现","Evoke Blink":"唤起闪现","Evoke Invisibility":"唤起隐形",
	"End Transformation":"结束变身","Fly":"飞行","Stop Flying":"停止飞行","Dig":"挖掘","Shaft Self":"挖掘竖井",
	"Heroism":"英雄气概","Finesse":"精妙","Lesser Servant of Makhleb":"召唤次等仆从","Greater Servant of Makhleb":"召唤高等仆从",
	"Recall Ancestor":"召回先祖","Heal Other":"治疗他人","Purification":"净化","Divine Vigour":"神圣活力",
	"Recite":"诵读","Vitalisation":"活力","Imprison":"囚禁","Sanctuary":"圣域",
	"Divine Shield":"神圣护盾","Cleansing Flame":"净化烈焰","Summon Divine Warrior":"召来神圣战士"
}
const HINTS:={
	"狂暴":"提高生命、速度和近战威力。结束后会减速。",
	"特罗格之手":"加快生命恢复，提高抵抗魔法的意志力。",
	"并肩作战":"召来强大的狂暴盟友助战。",
	"背弃信仰":"放弃神明的恩惠，可能招致惩罚。",
	"投网":"命中后有机会困住敌人，方便拉开距离或贴身。",
	"标枪":"可以贯穿目标。等敌人排成一线再投。",
	"回旋镖":"通常飞回手中，仍有损坏的可能。",
	"石子":"远处就能出手，也能引起敌人的注意。"
}
const DEFAULT:={"evoke":"选中后按道具的规则激发","drink":"选中后饮用","read":"选中后阅读","throw":"选中后按地牢提示操作","wield":"选中后更换手中武器"}
const TITLES:={"evoke":"激发道具","drink":"饮用药水","read":"阅读卷轴","throw":"投掷与使用","wield":"切换主手"}

static func topic(kind:String,title:String)->String:
	var s:=title.strip_edges()
	if kind=="ability":
		if s.begins_with("Ability - do what?"):return "invoke"
		if s.begins_with("Ability - describe what?"):return "explain"
	if kind=="inventory" and s=="Fire/throw/use which item?":return "throw"
	if kind=="use_item":
		if s in ["激发哪件物品？","Evoke which item?"]:return "evoke"
		if s in ["饮用哪瓶药水？","Quaff which potion?"]:return "drink"
		if s in ["阅读哪张卷轴？","Read which scroll?"]:return "read"
		if s=="Wield or unwield which item (- for none)?":return "wield"
	return ""

static func ability_name(raw:String)->String:
	return NAMES.get(raw,raw)

static func cost_label(raw:String)->String:
	if raw in ["None","none","无"]:return "无消耗"
	# Each dash is a native scale mark, not one point of piety.
	if raw.begins_with("Piety") and raw.trim_prefix("Piety").replace("-","")=="":
		var n:=raw.count("-")
		if n>0:return "虔诚 "+"◆".repeat(mini(n,12))+("…" if n>12 else "")
	return raw.replace("Piety","虔诚").replace("Instant","瞬发").replace("Health","生命").replace(" MP"," 魔力").replace(" HP"," 生命").replace("Exhaustion","力竭").replace("Breath","吐息").replace("Gold","金币").replace("None","无")

static func description(raw:String)->String:
	var text:=raw.replace("射程：N/A","").replace("This ability costs: nothing.","发动无需消耗。").replace("This ability costs:","发动消耗").replace("of your maximum possible piety","最大虔诚值").replace("less than ","不足 ").replace("about ","约 ")
	var rows:=text.split("\n")
	for i in rows.size():
		var s:=rows[i].strip_edges()
		if s.begins_with("Piety") and ":" in s:
			var bars:=s.get_slice(":",1).strip_edges().get_slice(" ",0)
			if bars!="" and bars.replace("-","")=="":rows[i]=cost_label("Piety"+bars)+s.substr(s.find(bars)+bars.length())
		elif s.begins_with("MP ") or s.begins_with("HP "):rows[i]=s.replace("MP","魔力").replace("HP","生命")
	return "\n".join(rows).replace(" (约 ","　约为 ").replace(" (不足 ","　不足 ").replace("% 最大虔诚值)","% 最大虔诚值").replace("\n\n\n\n","\n\n")

static func choices(items:Array,mode:String)->Array:
	var ability:=mode in ["invoke","explain"]
	var answers:=[]
	var vows:=[]
	var used:={}
	var group:=""
	var re:=RegEx.new()
	if ability:re.compile("^(.+?)\\s{2,}(.+?)\\s{2,}([0-9]+%|<1%|>|--|N/A)$")
	for slot in items.size():
		var raw:Variant=items[slot]
		if not raw is Dictionary:return []
		var text:=DcssClient._strip_dcss_tags(str(raw.get("text",""))).strip_edges()
		if int(raw.get("level",2))<2:
			group=text.get_slice("（",0).get_slice("(",0).strip_edges().trim_suffix("-").strip_edges()
			continue
		var keys=raw.get("hotkeys",[])
		if not keys is Array or keys.is_empty():return []
		var key:=int(keys[0])
		if key<33 or key>126 or used.has(key):return []
		if text.length()<5 or text.substr(1,3) not in [" - "," + "," # "] or text.unicode_at(0)!=key:return []
		used[key]=true
		var label:=text.substr(4).strip_edges()
		var row:={"key":key,"slot":slot,"label":label,"group":group,"hint":"","cost":"","fail":"","icon":-1,"col":int(raw.get("colour",-1)),"vow":false,"unavailable":false,"mode":mode}
		if ability:
			var data:=re.search(label)
			if data==null:return []
			row.label=ability_name(data.get_string(1))
			row.cost=cost_label(data.get_string(2))
			row.fail=data.get_string(3)
			row.vow=row.label in ["背弃信仰","皈依比奥格"]
			row.unavailable=int(raw.get("colour",-1))==8 and raw.get("tiles",[]).size()>1
			row.hint=HINTS.get(row.label,"点「查看说明」了解效果和限制。")
		else:
			if label=="Unarmed":row.label="空手"
			if label=="Unarmed" and key!=45:return []
			row.icon=Gear.by_text(label)
			row.label=str(row.label).replace("（已备箭）","").replace("(quivered)","").strip_edges()
			var prepped:bool=row.label!=label and label!="Unarmed"
			row.cost="当前预备" if prepped else group
			if mode=="evoke":
				Wands.classify(row)
			elif mode=="wield" and key==45:
				row.cost="收起"
				row.hint="放下手中的武器，保留在背包里。"
			elif mode=="throw":
				for kind:String in ["投网","标枪","回旋镖","石子"]:
					if kind in label:row.hint=HINTS[kind]
			if row.hint=="":row.hint=DEFAULT.get(mode,"")
		if row.vow:vows.append(row)
		else:answers.append(row)
	return answers+vows


static func present(game:Node,kind:String,title:String)->bool:
	var mode:=topic(kind,title)
	if mode=="":return false
	var rows:=choices(game._active_menu_items,mode)
	if rows.is_empty():return false
	var group:VBoxContainer=game._menu_vbox
	var shell:PanelContainer=game._menu_shell
	var ability:=mode in ["invoke","explain"]
	var details:=mode=="explain"
	var title0:=str(TITLES.get(mode,""))
	if ability:
		var god:=str(game._p_state.god)
		title0=("能力说明" if details else "使用能力")+("   ·   "+god if not god.is_empty() else "")
		game._menu_more_lbl.text="选择一项阅读说明，不会发动能力。" if details else "点选能力发动　·　菱形表示虔诚消耗的相对高低"
	else:
		game._menu_more_lbl.text="按右上角返回可取消。"
		if mode=="throw":game._menu_more_lbl.text="先选物品，再按提示操作。瞄准时可取消。"
		if mode=="drink":game._menu_more_lbl.text="点选即饮用。未知药水请谨慎选择。"
		if mode=="read":game._menu_more_lbl.text="点选即阅读。未知卷轴请谨慎选择。"
	game._menu_title_lbl.text=title0
	var box_height:=191.
	var book:=mode=="evoke" and Wands.panel(rows)
	var bar:=(ability or mode=="evoke") and "[?]" in DcssClient._strip_dcss_tags(str(game._active_menu.get("more","")))
	group.set_meta("sent_choice",false)
	group.set_meta("evoke_reader",false)
	if bar:
		var h:=HBoxContainer.new()
		group.add_child(h)
		var note:=Label.new()
		note.text="   阅读模式　·　选择能力查看详情" if details else "   根据当下状态选择能力"
		if mode=="evoke":note.text="   选一根魔杖，再瞄准目标" if book else "   部分道具点选后会立刻生效"
		note.add_theme_font_override("font",Art.Semi)
		note.add_theme_font_size_override("font_size",22)
		note.add_theme_color_override("font_color",Art.JADE if details else Art.STRAW)
		note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		h.add_child(note)
		var switch:=Art.action(h,"返回发动" if details else "查看说明",Callable(),"scroll",false,21)
		switch.custom_minimum_size=Vector2(209.,58.)
		if mode=="evoke":
			switch.set_meta("inspect_items",true)
			switch.pressed.connect(_read_evokers.bind(game,switch,note,book))
		else:switch.pressed.connect(answer.bind(game,switch,mode,63))
		box_height+=66.
	if mode=="evoke":
		game._menu_more_lbl.text="瞄准后再确认。取消瞄准不消耗次数或回合。" if book else "先查看说明，部分道具会直接激发。"
		if book:
			game._menu_title_lbl.text="选择魔杖"
			Wands.cards(game,group,rows,answer)
			shell.custom_minimum_size=Vector2(maxf(878.,rows.size()*323.+72.),732.)
			game._menu_overlay.show()
			return true
	for row:Dictionary in rows:
		var b:=Art.blank(group,str(row.label),Callable())
		b.custom_minimum_size=Vector2(0.,82. if row.vow else 109.)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.set_meta("choice",row.key)
		row.label=game._localize_hero_ids(row.label)
		b.draw.connect(paint.bind(b,row))
		b.pressed.connect(answer.bind(game,b,mode,int(row.key)))
		box_height+=b.custom_minimum_size.y+8.
	shell.custom_minimum_size=Vector2(1052.,clampf(box_height,348.,749.))
	game._menu_overlay.show()
	return true

static func _read_evokers(g:Node,toggle:Button,note:Label,book:bool)->void:
	var group:VBoxContainer=g._menu_vbox
	if not is_instance_valid(toggle) or not toggle.is_visible_in_tree() or not group.is_ancestor_of(toggle):return
	if not g._active_ui_stack.is_empty() or group.get_meta("sent_choice",true):return
	var show:bool=not group.get_meta("evoke_reader",false)
	group.set_meta("evoke_reader",show)
	toggle.text="返回激发" if show else "查看说明"
	note.text="   选择一件查看详情，不会使用。" if show else ("   选一根魔杖，再瞄准目标" if book else "   部分道具点选后会立刻生效")
	g._menu_title_lbl.text="道具说明" if show else ("选择魔杖" if book else "激发道具")
	g._menu_more_lbl.text="读完说明后会回到选择界面。" if show else ("瞄准后再确认。取消瞄准不消耗次数或回合。" if book else "先查看说明，部分道具会直接激发。")
	for b:Button in group.find_children("*","Button",true,false):
		if b.has_meta("choice"):
			b.set_meta("inspect",show)
			b.queue_redraw()
	g._world.play_ui_click()

static func answer(game:Node,button:Button,mode:String,key:int)->void:
	if not is_instance_valid(button) or button.is_queued_for_deletion() or not button.is_visible_in_tree():return
	if not game._in_game or game._is_dead or game._returning_to_lobby or not game._menu_overlay.visible:return
	if not game._client.is_core_connected() or not game._active_ui_stack.is_empty():return
	var group:VBoxContainer=game._menu_vbox
	if not group.is_ancestor_of(button) or bool(group.get_meta("sent_choice",true)):return
	var tag:=str(game._active_menu.get("tag",""))
	var txt:Variant=game._active_menu.get("title","")
	var title:=DcssClient._strip_dcss_tags(str(txt.get("text","") if txt is Dictionary else txt))
	if topic(tag,title)!=mode:return
	var allowed:=key==63 and mode in ["invoke","explain"] and "[?]" in DcssClient._strip_dcss_tags(str(game._active_menu.get("more","")))
	if not allowed:
		for r:Dictionary in choices(game._active_menu_items,mode):
			if r.key!=key:continue
			if mode=="evoke" and group.get_meta("evoke_reader",false):
				if not button.get_meta("inspect",false) or "[?]" not in DcssClient._strip_dcss_tags(str(game._active_menu.get("more",""))):return
				if int(game._active_menu.get("chunk_start",0))!=0:return
				# Same pair of events the upstream web client uses. A failed
				# description can never turn into use of the item.
				group.set_meta("sent_choice",true)
				game._client.send_raw({"msg":"menu_hover","hover":int(r.slot),"mouse":true})
				game._client.send_key(63)
				return
			allowed=true
	if not allowed:return
	group.set_meta("sent_choice",true)
	note_key(game,key)
	game._client.send_key(key)

static func note_key(game:Node,key:int)->void:
	if not game._active_ui_stack.is_empty() or not game._in_game or game._is_dead:return
	var raw:Variant=game._active_menu.get("title","")
	var title:=DcssClient._strip_dcss_tags(str(raw.get("text","") if raw is Dictionary else raw))
	var mode:=topic(str(game._active_menu.get("tag","")),title)
	var verb:String={"invoke":"发动","wield":"换上武器","drink":"饮用","read":"阅读","evoke":"唤起"}.get(mode,"")
	if verb=="":return
	for row:Dictionary in choices(game._active_menu_items,mode):
		if row.key!=key or row.vow:continue
		if mode=="wield" and key==45:return
		if mode=="evoke":game._turns.wand_hint=str(row.get("wand",""))
		game._journal.note_choice(verb,str(game._localize_hero_ids(str(row.label))),int(game._p_state.turn))
		return

static func paint(b:Button,row:Dictionary)->void:
	var r:=Rect2(Vector2.ZERO,b.size).grow(-2.)
	if r.size.x<425.:return
	var ability:bool=row.mode in ["invoke","explain"]
	var rage:bool=ability and row.label=="狂暴"
	var accent:=Art.GOLD
	if row.vow:accent=Art.ROSE
	elif row.unavailable:accent=Art.MUTE
	elif row.mode=="explain":accent=Art.JADE
	elif rage:accent=Color("ffc192")
	elif row.get("wand","")!="":accent=Wands.color(row.wand)
	elif row.mode=="drink" or int(row.icon)==30:accent=Potions.accent_for(str(row.label),accent,int(row.get("col",-1)))
	var a:=.78 if b.button_pressed else (.54 if b.is_hovered() else .33)
	Frame._metal(b,r,10.,Color(accent,a),Color(accent,a*.61))
	var base:=Color("28191f") if row.vow else (Color("352027") if rage else Color("142c43"))
	Frame._metal(b,r.grow(-1.6),9.,base.lightened(.09 if b.button_pressed else .0),Color("09111f"))
	var center:=r.get_center()
	var y:=center.y
	var icon:=Rect2(Vector2(58.,y-35.),Vector2(70.,70.))
	Art.middle(b,String.chr(row.key),Rect2(7.,y-18.,47.,36.),20,Art.MUTE,false)
	if row.vow:
		Art.Icons.new(b).draw_symbol("star",Vector2(89.,y),39.,Color(accent,.78))
	elif rage:
		Art.portrait(b,1,icon,"minotaur")
		b.draw_rect(icon,accent,false,1.8)
	elif ability:
		Art.Icons.new(b).draw_symbol("shield" if row.label=="特罗格之手" else "star",icon.get_center(),48.,accent)
	else:
		if not Wands.paint_icon(b,str(row.label),icon):
			if not Potions.paint_icon(b,str(row.label),icon,accent,int(row.get("col",-1)),row.mode=="drink" or int(row.icon)==30):
				Gear.icon(b,int(row.icon),icon,accent)
	var left:=142.
	if row.vow:
		Art.write(b,row.label,Vector2(left,y+9.),24,accent,214.,HORIZONTAL_ALIGNMENT_LEFT,true)
		Art.write(b,row.hint,Vector2(left+215.,y+8.),20,Art.MUTE,r.size.x-left-310.)
		Art.middle(b,"详情" if row.mode=="explain" else "选择…",Rect2(r.end.x-95.,y-22.,78.,44.),20,accent)
		return
	var width:=r.size.x-left-238.
	Art.write(b,row.label,Vector2(left,y-6.),26,Art.PALE,width,HORIZONTAL_ALIGNMENT_LEFT,true)
	var hint:=str(row.hint)
	if row.unavailable and row.mode=="invoke":hint="当前不可用　·　轻触可查看原版提示"
	Art.write(b,hint,Vector2(left,y+29.),20,Art.MUTE,width)
	var tag:=Rect2(r.end.x-222.,y-40.,207.,80.)
	b.draw_line(Vector2(tag.position.x,y-27.),Vector2(tag.position.x,y+27.),Color(accent,.29),1.5,true)
	if ability:
		Art.middle(b,row.cost,Rect2(tag.position,Vector2(tag.size.x,38.)),21,accent)
		var rate:="失败 "+str(row.fail)
		if row.unavailable and row.mode=="invoke":rate="暂不可用"
		Art.middle(b,rate,Rect2(tag.position+Vector2(0.,39.),Vector2(tag.size.x,37.)),21,Art.MUTE,false)
	else:
		Art.middle(b,"查看说明" if b.get_meta("inspect",false) else row.cost,tag,21,accent)
