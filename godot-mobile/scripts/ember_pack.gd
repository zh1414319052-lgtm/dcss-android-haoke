extends Control
const Wands=preload("res://scripts/ember_wands.gd")
const Potions=preload("res://scripts/ember_potions.gd")
## A touch front-end to the two original DCSS menu layers. No action is
## allowed unless its actual, current popup advertised that key.
const Art=preload("res://scripts/ember_art.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Origins=preload("res://scripts/ember_origins.gd")
const Turntable=preload("res://scripts/ember_turntable.gd")
const WIDTH:=1220.
const HEIGHT:=766.
const KEY_DELAY:=860
var game:Node
var popup:Control
var back:Button
var flip:Button
const FAMILIES:=["装备","药水","卷轴","唤起"]
const ICONS:=["shield","vial","scroll","crystal"]
var tabs:Array[Button]=[]
var _family:=-1
var _route:Dictionary={}
var _counts:=[0,0,0,0]
var take:Button
var table:ScrollContainer
var list:VBoxContainer
var rows:Array=[]
var topic:=""
var title:=""
var _count:=""
var _hot_since:=-10000
var _pending:=false
var _epoch:=0
var _selected:=0
var _resume_y:=0
var _extra:=false
var _detail:={}
var _focus:={}
var _other:={}
var _body:=""
var _source:=""
var _estimates:=""
var _trait:=""
var _compare:Array=[]
var _choices:Array=[]
var _footer:HBoxContainer
var _read:ScrollContainer
var _readout:Label
var _drop_armed:=false
var _requested:={}
var _picked_id:=""
var _expected:={}
var _browsing_item:=false
var look:Button
var _picture:Button
var exhibit:Turntable

func install(controller:Node)->void:
	game=controller
	name="EquipmentDesk"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	popup=Control.new()
	popup.custom_minimum_size=Vector2(WIDTH,HEIGHT)
	popup.size=popup.custom_minimum_size
	add_child(popup)
	popup.draw.connect(_paint)
	back=Art.action(popup,"返回",_back,"",false,24)
	Art.pos(back,1008.,36.,160.,69.)
	table=ScrollContainer.new()
	table.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	popup.add_child(table)
	Art.pos(table,350.,130.,813.,575.)
	list=VBoxContainer.new()
	list.add_theme_constant_override("separation",9)
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	table.add_child(list)
	look=Art.action(popup,"实物检视",_inspect,"compass",false,23,Art.JADE)
	Art.pos(look,778.,36.,207.,69.)
	_picture=Art.blank(popup,"检视",_inspect)
	Art.pos(_picture,95.,167.,236.,236.)
	look.hide()
	_picture.hide()
	flip=Art.action(popup,"下一类",_tab,"bag",false,23)
	Art.pos(flip,777.,36.,209.,69.)
	for i in 4:
		var key:=Art.blank(popup,FAMILIES[i],to_family.bind(i))
		Art.pos(key,410.+146.*i,36.,137.,69.)
		key.draw.connect(_paint_tab.bind(key,i))
		tabs.append(key)
	take=Art.action(popup,"确认拾取",_confirm,"",true,24)
	Art.pos(take,46.,608.,260.,92.)
	_read=ScrollContainer.new()
	_read.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	popup.add_child(_read)
	Art.pos(_read,427.,149.,736.,449.)
	_readout=Label.new()
	_readout.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_readout.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_readout.add_theme_font_override("font",Art.Semi)
	_readout.add_theme_font_size_override("font_size",23)
	_readout.add_theme_constant_override("line_spacing",7)
	_readout.add_theme_color_override("font_color",Art.PALE)
	_readout.mouse_filter=MOUSE_FILTER_IGNORE
	_read.add_child(_readout)
	_footer=HBoxContainer.new()
	_footer.add_theme_constant_override("separation",15)
	_footer.alignment=BoxContainer.ALIGNMENT_END
	popup.add_child(_footer)
	Art.pos(_footer,44.,637.,1124.,85.)
	resized.connect(_layout)
	_layout()
	hide()

func _layout()->void:
	if is_instance_valid(popup):popup.position=((size-popup.size)*.5).round()

func _clear(container:Control)->void:
	for ch in container.get_children():
		ch.hide()
		ch.queue_free()

func _can_answer()->bool:
	if inspecting() or navigating():return false
	if not is_visible_in_tree() or not game._menu_overlay.visible or not game._in_game or game._is_dead or game._returning_to_lobby or not game._client.is_core_connected():return false
	if _pending and Time.get_ticks_msec()-_hot_since<KEY_DELAY:return false
	return true

func _send(n:int)->void:
	_pending=true
	_hot_since=Time.get_ticks_msec()
	game._world.play_ui_click()
	game._client.send_key(n)

func _active_item()->bool:
	if _detail.is_empty() or game._active_ui_stack.is_empty():return false
	var top:Dictionary=game._active_ui_stack.back()
	return is_same(top,_detail) and top.get("type","")=="describe-item"

func _active_list()->bool:
	return not _browsing_item and not topic.is_empty() and str(game._active_menu.get("tag",""))==topic

func inspecting()->bool:
	return is_instance_valid(exhibit) and exhibit.visible

func _close_inspection()->void:
	if is_instance_valid(exhibit):
		exhibit.retire()
		exhibit=null

func _clear_model()->void:
	_close_inspection()
	look.hide()
	_picture.hide()

func _inspect()->void:
	if not _can_answer() or not _active_item() or _drop_armed:return
	exhibit=Turntable.new()
	if not exhibit.prepare(popup,self,_focus,_other,_compare,game._world.reduced_motion,_close_inspection):
		_clear_model()
		return
	game._world.play_ui_click()

func _back()->void:
	_route={}
	if inspecting():
		_close_inspection()
		return
	if not _can_answer():return
	if _browsing_item and _drop_armed:
		_drop_armed=false
		_buttons()
		popup.queue_redraw()
		return
	if _active_list() or _active_item():_send(27)

func close_or_cancel()->bool:
	if not visible:return false
	_back()
	return true

func _row_key(k:int,epoch:int)->void:
	if not _can_answer() or _epoch!=epoch or not _active_list() or k<=0:return
	_resume_y=table.scroll_vertical
	_send(k)

func _confirm()->void:
	if _active_list() and topic in ["pickup","drop"] and _selected>0 and _can_answer():_send(13)

func _tab()->void:
	if _active_list() and topic=="inventory" and flip.visible and _can_answer():
		_resume_y=0
		_send(9)

func _show()->void:
	game._menu_shell.hide()
	game._menu_backdrop.hide()
	game._menu_overlay.show()
	_pending=false
	show()
	popup.queue_redraw()

func dismiss()->void:
	_route={}
	_family=-1
	_clear_model()
	hide()
	_pending=false
	_browsing_item=false
	_epoch+=1
	_detail={}
	_focus={}
	_other={}
	rows=[]
	topic=""
	_body=""
	_requested={}
	_resume_y=0
	_clear(list)
	_clear(_footer)
	game._menu_shell.show()

func reset()->void:
	dismiss()
	_picked_id=""
	_expected={}

func focus_found(ident:String)->void:
	if game._input_mode!=1 or not game._turns.open() or game._turns.forced or game._turns.guide.visible:return
	_requested={"id":ident,"name":game._p_state.name,"turn":game._p_state.turn,"until":Time.get_ticks_msec()+2400}
	game._turns.command("i")

static func family_counts(inv:Dictionary,names:Array=[])->Array:
	# Public stack names only. Optional single-stack captions for the emergency
	# panel use exactly what a player can already read in the inventory.
	var counts:=[0,0,0,0]
	if not names.is_empty():names.fill("")
	for item:Dictionary in inv.values():
		if int(item.get("quantity",1))<=0 or str(item.get("name",""))=="":continue
		var family:=-1
		match int(item.get("base_type",-1)):
			0,1,2,6,9,16,18:family=0
			7:family=1
			5:family=2
			3,11,19:family=3
		if family<0:continue
		counts[family]+=1
		if family>0 and names.size()==4:
			names[family]=Gear.name_only(str(item.name)) if counts[family]==1 else ""
	return counts

func _paint_tab(b:Button,i:int)->void:
	var current:=i==_family
	var r:=Rect2(Vector2.ZERO,b.size).grow(-1.5)
	var c:=Art.GOLD if current else (Art.MUTE if not b.disabled else Color("8993a2"))
	Frame._metal(b,r,10.,Color("674425") if current else (Color("2a4661") if b.button_pressed else Color("19293d")),Color("121323") if current else Art.NIGHT)
	Frame._border(b,r,10.,c if not b.disabled else Color("404b5e"),1.8)
	if current:
		b.draw_line(Vector2(30.,r.end.y-5.),Vector2(r.end.x-30.,r.end.y-5.),Art.GOLD,2.1,true)
	Art.Icons.new(b).draw_symbol(ICONS[i],Vector2(23.,33.),26.,c)
	var tag:=str(FAMILIES[i])+" "+str(_counts[i])
	Art.middle(b,tag,Rect2(41.,0.,87.,66.),21 if int(_counts[i])<10 else 19,Art.PALE if current else c)

func _show_tabs(show_bar:bool)->void:
	flip.visible=show_bar and _family<0
	for i in tabs.size():
		var b:=tabs[i]
		b.visible=show_bar and _family>=0
		b.disabled=i!=_family and _counts[i]<=0
		b.queue_redraw()

func navigating()->bool:
	if _route.is_empty():return false
	if Time.get_ticks_msec()>int(_route.until) or game._p_state.name!=_route.name or int(game._p_state.turn)!=int(_route.turn):
		_route={}
		return false
	return true

func cancel_route()->void:
	_route={}
	_requested={}

func _want(fam:int)->void:
	_requested={}
	_route={"to":fam,"seen":[],"name":game._p_state.name,"turn":int(game._p_state.turn),"until":Time.get_ticks_msec()+2100}

func focus_family(fam:int)->void:
	if fam<0 or fam>=4 or game._input_mode!=1 or not game._turns.open() or game._turns.forced or game._turns.guide.visible:return
	if family_counts(game._p_state.inv)[fam]==0:return
	_want(fam)
	game._turns.command("i")

func to_family(fam:int)->void:
	if fam<0 or fam>=4 or fam==_family or _counts[fam]<=0:return
	if _active_list() and topic=="inventory" and _can_answer():
		_want(fam)
		_follow(_route)

func _follow(request:Dictionary)->void:
	if not is_same(request,_route) or not navigating():return
	if not visible or topic!="inventory" or not _active_list() or _family<0 or _family==int(request.to) or request.seen.has(_family) or request.seen.size()>=3:
		_route={}
		return
	if game._is_dead or not game._in_game or not game._menu_overlay.visible or game._returning_to_lobby or not game._client.is_core_connected() or inspecting() or not game._active_ui_stack.is_empty():
		_route={}
		return
	request.seen.append(_family)
	_resume_y=0
	table.scroll_vertical=0
	_pending=true
	_hot_since=Time.get_ticks_msec()
	# Each next Tab is gated on a complete menu title reply. Never queue a stream of keys.
	game._client.send_key(9)

func _get_title()->String:
	var raw=game._active_menu.get("title",{})
	var main:=str(raw.get("text","")) if raw is Dictionary else str(raw)
	return DcssClient._strip_dcss_tags(main).strip_edges()

func open_list(first:=false,title_reply:=false)->bool:
	var group:=str(game._active_menu.get("tag",""))
	var flags:=int(game._active_menu.get("flags",0))
	if not game._in_game or game._is_dead:return false
	if not ((group=="inventory" and flags&2) or (group in ["pickup","drop"] and flags&4)):return false
	var main:=_get_title()
	if group=="inventory" and (flags&0x200000)==0:return false
	_clear_model()
	if first:
		_resume_y=0
		table.scroll_vertical=0
	_epoch+=1
	_browsing_item=false
	_drop_armed=false
	_detail={}
	topic=group
	title="随身装备"
	_count=""
	if "Potion" in main or main.begins_with("药水"):title="药水"
	elif "Scroll" in main or main.begins_with("卷轴"):title="卷轴"
	elif "Evocable" in main or "唤起" in main:title="可唤起物品"
	elif topic=="pickup":title="选择拾取"
	elif topic=="drop":title="选择放下"
	if "/52" in main:
		var cut:=main.get_slice("/52",0)
		var n:=""
		for i in range(cut.length()-1,-1,-1):
			if not cut[i].is_valid_int():break
			n=cut[i]+n
		if not n.is_empty():_count=n+" / 52  装备格"
	_family=-1
	if topic=="inventory":
		if title=="随身装备" and ("/52" in main or main.begins_with("Gear")):_family=0
		elif title=="药水":_family=1
		elif title=="卷轴":_family=2
		elif title=="可唤起物品":_family=3
		_counts=family_counts(game._p_state.inv)
	else:_route={}
	rows=Gear.menu_rows(game._active_menu_items,game._p_state.inv,topic=="pickup")
	back.text="返回地牢" if topic=="inventory" else "取消"
	_show_tabs(topic=="inventory")
	take.visible=topic!="inventory"
	_footer.hide()
	_read.hide()
	table.show()
	_clear(list)
	var last:=""
	_selected=0
	for row:Dictionary in rows:
		if row.group!=last:
			last=row.group
			var head:=Frame.tag(last,20,Art.GOLD,true)
			head.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
			head.custom_minimum_size.y=32.
			list.add_child(head)
		var b:=Art.blank(list,row.name,_row_key.bind(row.key,_epoch))
		b.custom_minimum_size=Vector2(0.,85.)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.disabled=row.key<=0
		b.draw.connect(_paint_row.bind(b,row))
		if row.chosen:_selected+=1
	take.disabled=_selected==0
	take.text=("确认拾取" if topic=="pickup" else "确认放下")+"  %d" % _selected
	_show()
	if _resume_y>0:call_deferred("_restore_scroll",_epoch,_resume_y)
	if (first or title_reply) and navigating():call_deferred("_follow",_route)
	var request:=_requested
	_requested={}
	if first and group=="inventory" and not request.is_empty() and Time.get_ticks_msec()<=request.until and request.name==game._p_state.name and request.turn==game._p_state.turn:
		# One user-initiated inspection: turn the *current* inventory row into
		# its own describe key. Nothing else is queued after this selection.
		var hits:=rows.filter(func(row):return row.item_id==request.id and not row.worn and row.key>0)
		if hits.size()==1:call_deferred("_row_key",int(hits[0].key),_epoch)
	return true

func _restore_scroll(id:int,y:int)->void:
	await get_tree().process_frame
	if is_inside_tree() and id==_epoch and table.visible:table.scroll_vertical=y

func _paint_row(b:Button,row:Dictionary)->void:
	var r:=Rect2(Vector2.ZERO,b.size).grow(-1.)
	if r.size.x<200.:return
	var active:bool=row.worn or row.chosen
	var fresh:bool=not active and row.item_id!="" and row.item_id==_picked_id and topic=="inventory"
	var c:=Art.JADE if active else (Art.GOLD if fresh else Color("9bb5d1"))
	var bg:=Color("204047") if active else (Color("3c2d23") if fresh else Color("15253a"))
	Frame._metal(b,r,9.,bg.lightened(.08) if b.button_pressed else bg,Color("0a1421"))
	Frame._border(b,r,9.,Color(c,.64 if active or fresh else .32),1.5)
	var y:=r.get_center().y
	if row.key>0:Art.middle(b,String.chr(row.key),Rect2(6.,0.,43.,b.size.y),22,c)
	var tile:=Rect2(53.,y-32.,64.,64.)
	var row_name:=str(row.name)
	var msg:=game._localize_hero_ids(row_name) as String
	if not Wands.paint_icon(b,row_name,tile):
		if not Potions.paint_icon(b,msg,tile,c,int(row.get("col",-1)),int(row.icon)==30):
			Gear.icon(b,row.icon,tile,c)
	Art.write(b,msg,Vector2(137.,y+8.),25,Art.MUTE if b.disabled else Art.PALE,r.size.x-310.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var state:="查看"
	if row.key<=0:state="不可选"
	elif topic!="inventory":state="已选" if row.chosen else "选择"
	elif row.worn:state="已装备"
	elif fresh:state="新入手"
	elif not Gear.equipped(rows,row).is_empty():state="对比"
	Art.middle(b,state,Rect2(r.end.x-135.,y-22.,123.,44.),21,c)
	if not b.disabled:Frame._star(b,Vector2(r.end.x-19.,y),4.,6.,c)

func _paint()->void:
	var o:=popup
	var r:=Rect2(Vector2.ZERO,o.size)
	Art.panel(o,r)
	if _browsing_item:
		_paint_item(o)
		return
	Art.write(o,title,Vector2(50.,84.),36,Art.GOLD,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(o,_count,Vector2(252.,81.),23,Art.MUTE)
	Art.thread(o,Vector2(53.,112.),1055.)
	var p:Dictionary=game._p_state
	var idx:=int(game._journal.run.get("role",Origins.index(str(p.name))))
	Art.portrait(o,idx,Rect2(53.,141.,248.,248.),game._world._hero_species_key)
	o.draw_rect(Rect2(53.,141.,248.,248.),Color(Art.GOLD,.68),false,2.)
	Art.gradient(o,Rect2(53.,310.,248.,79.),Color(Art.INK,.0),Color(Art.INK,.98))
	Art.middle(o,Origins.caption(p.name),Rect2(61.,325.,232.,59.),26)
	Art.middle(o,"%s  ·  %d 级" % [p.species,int(p.xl)],Rect2(37.,405.,280.,44.),23,Art.GOLD)
	for i in 3:
		var x:=45.+i*89.
		Art.middle(o,["护甲","闪避","格挡"][i],Rect2(x,467.,87.,32.),20,Art.MUTE,false)
		Art.middle(o,str(int(p[["ac","ev","sh"][i]])),Rect2(x,504.,87.,46.),28,Art.PALE)
	Art.thread(o,Vector2(51.,569.),254.,Art.BRASS)
	if int(p.progress)>0:
		o.draw_rect(Rect2(55.,566.,248.,5.),Color("263f4b"))
		o.draw_rect(Rect2(55.,566.,clampf(float(p.progress),0.,100.)*2.48,5.),Art.JADE)
		var sigil:=Rect2(57.,148.,105.,33.)
		Frame._metal(o,sigil,5.,Color("182e3de8"),Color("061121f2"))
		Art.middle(o,"经验 %d%%" % int(p.progress),sigil,17,Art.JADE)
	if topic=="inventory":
		for i in 3:
			var id:String=["str","int","dex"][i]
			var x:=45.+i*89.
			Art.middle(o,["力量","智力","敏捷"][i],Rect2(x,592.,87.,32.),20,Art.MUTE,false)
			Art.middle(o,str(int(p[id])) if p.get(id)!=null else "—",Rect2(x,628.,87.,44.),27,Art.STRAW)
		Art.middle(o,"轻触物品查看详情",Rect2(36.,680.,280.,44.),20,Art.GOLD,false)
	else:
		Art.write(o,"轻触选中，再次轻触取消",Vector2(51.,735.),18,Art.MUTE)
	if rows.is_empty():Art.middle(o,"这里暂时没有物品",Rect2(357.,273.,790.,153.),26,Art.MUTE)

func open_item(msg:Dictionary)->bool:
	if not game._in_game or game._is_dead or topic!="inventory" or game._active_menu.get("tag","")!="inventory":return false
	var head:=DcssClient._strip_dcss_tags(str(msg.get("title",""))).strip_edges()
	if head.length()<5 or head.substr(1,3)!=" - ":return false
	var key:=head.unicode_at(0)
	var hits:=rows.filter(func(row):return row.key==key)
	if hits.size()!=1:return false
	_route={}
	_clear_model()
	_epoch+=1
	_detail=msg
	_focus=hits[0]
	_other=Gear.equipped(rows,_focus)
	_body=Gear.text_plain(Gear.item_description(str(msg.get("body",""))))
	_source=Gear.source_note(_body)
	_estimates=Gear.insight(_body,_focus)
	_trait=Gear.trait_text(_focus,_other,not str(game._p_state.haoke_shield).is_empty(),_body)
	_choices=Gear.options(str(msg.get("actions","")))
	_compare=Gear.metrics(_focus,_other)
	_browsing_item=true
	_drop_armed=false
	_extra=_compare.is_empty()
	table.hide()
	_show_tabs(false)
	take.hide()
	back.text="回到背包"
	_footer.show()
	_readout.text=game._localize_hero_ids(Gear.readable_origin(_body))
	_read.scroll_vertical=0
	_buttons()
	_show()
	return true

func _buttons()->void:
	_clear(_footer)
	look.visible=not _drop_armed and not Turntable.Case.for_row(_focus).is_empty()
	_picture.visible=look.visible
	_read.visible=_extra
	if _drop_armed:
		_footer_button("取消",_back,false,212.)
		_footer_button("确定放下",_item_action.bind("d",_epoch),true,237.)
		return
	if not _compare.is_empty():_footer_button("属性对比" if _extra else "完整说明",_toggle,false,202.)
	var n:=_choices.size()
	for i in range(n-1,-1,-1):
		var choice:Array=_choices[i]
		var hot:bool=i==0 and choice[1]!="d"
		_footer_button(choice[2],_item_action.bind(choice[1],_epoch),hot,(230. if hot else 186.) if n<=4 else 160.)

func _footer_button(text:String,action:Callable,hot:bool,w:float)->void:
	var b:=Art.action(_footer,text,action,"",hot,24 if hot else 22)
	b.custom_minimum_size=Vector2(w,80.)

func _toggle()->void:
	if not _can_answer() or not _active_item():return
	_extra=not _extra
	_buttons()
	popup.queue_redraw()

func note_key(key:int)->void:
	if not _active_item() or not _browsing_item or inspecting() or navigating():return
	for entry in Gear.options(str(_detail.get("actions",""))):
		if entry[1].unicode_at(0)==key:
			if entry[2]=="唤起":game._turns.wand_hint=Wands.identify(str(_focus.get("name","")))
			game._journal.note_choice(entry[2],str(_focus.get("name","")),int(game._p_state.turn))
			return

func _item_action(k:String,epoch:int)->void:
	if epoch!=_epoch or not _can_answer() or not _active_item():return
	var allowed:=false
	for pair in Gear.options(str(_detail.get("actions",""))):
		if pair[1]==k:allowed=true
	if not allowed:return
	if k=="d" and not _drop_armed:
		_drop_armed=true
		_buttons()
		popup.queue_redraw()
		return
	if k in ["w","p"]:
		var p:Dictionary=game._p_state
		_expected={"item":_focus.duplicate(true),"actor":p.name,"since":Time.get_ticks_msec(),"turn":int(p.turn),"ac":p.ac,"ev":p.ev,"sh":p.sh}
	note_key(k.unicode_at(0))
	_send(k.unicode_at(0))

# Crawl keeps the parent inventory alive until a nested target/prompt ends.
# Yield only its presentation. Do not send ESC, throw away the core menu or
# dispatch another action. A returned menu will be rebuilt from its own reply.
func yield_to_prompt(mode:int)->void:
	if mode not in [2,3,4,5,7,8] or not visible or topic!="inventory":return
	if not _active_list() or not game._active_ui_stack.is_empty():return
	dismiss()
	game._menu_overlay.hide()

func item_popped()->bool:
	if not _browsing_item:return false
	_clear_model()
	_detail={}
	_pending=false
	if game._active_menu.get("tag","")=="inventory" and game._in_game and not game._is_dead:
		_browsing_item=false
		_footer.hide()
		_read.hide()
		table.show()
		_show_tabs(true)
		back.text="返回地牢"
		popup.queue_redraw()
		game._menu_overlay.show()
		yield_to_prompt(game._input_mode)
		return true
	dismiss()
	return false

func _paint_item(o:Control)->void:
	var comparing:=not _other.is_empty()
	var tag:="物品说明" if _extra else ("换装对比" if comparing else "装备详情")
	Art.write(o,tag,Vector2(48,83),36,Art.GOLD,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var slot:=str(Gear.Slots.get(_focus.slot,_focus.group))
	var info:=str(Gear.Skills.get(_focus.skill,""))
	if info!="":slot+="    ·    "+info
	Art.write(o,slot,Vector2(250,81),23,Art.MUTE,620.)
	Art.thread(o,Vector2(51,112),1095.)
	var color:=Art.JADE if _focus.worn else Art.GOLD
	var bright:=Gear.lustre(_focus)
	if bright:
		color=Gear.GLEAM
		Art.Brush.glow(o,Vector2(213.,285.),171.,Color(color,.28))
	var title0:=str(game._localize_hero_ids(str(_focus.name)))
	var poster:=Rect2(96.,168.,234.,234.)
	if not Wands.paint_icon(o,str(_focus.name),poster):
		if not Potions.paint_icon(o,title0,poster,color,int(_focus.get("col",-1)),int(_focus.icon)==30):
			Gear.icon(o,_focus.icon,poster,color)
	if bright:
		for vertex:Vector2 in [Vector2(96.,168.),Vector2(330.,402.)]:
			Art.Brush.glow(o,vertex,41.,Color(color,.36))
			Frame._star(o,vertex,8.,17.,color)
	var px:=30
	while Art.Bold.get_string_size(title0,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>354. and px>20:px-=1
	Art.middle(o,title0,Rect2(33.,419.,363.,60.),px,Art.PALE)
	Art.middle(o,"已装备" if _focus.worn else ("新入手" if _focus.item_id!="" and _focus.item_id==_picked_id else "背包中"),Rect2(35.,485.,359.,43.),23,color)
	if _source!="":Art.middle(o,_source,Rect2(36.,533.,357.,39.),20,Art.MUTE,false)
	if _drop_armed:
		Art.write(o,"放下这件物品？",Vector2(57.,690.),26,Art.ROSE,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	if _extra:return
	var left:=431.
	if comparing:
		Gear.icon(o,_other.icon,Rect2(left,135.,70.,70.),Art.MUTE)
		Art.write(o,"当前装备",Vector2(left+94.,157.),20,Art.MUTE)
		Art.write(o,str(game._localize_hero_ids(_other.name)),Vector2(left+94.,195.),27,Art.PALE,618.,HORIZONTAL_ALIGNMENT_LEFT,true)
	else:
		var p:Dictionary=game._p_state
		Art.write(o,"当前角色",Vector2(left,159.),21,Art.MUTE)
		Art.write(o,"护甲  %d      闪避  %d      格挡  %d" % [int(p.ac),int(p.ev),int(p.sh)],Vector2(left,197.),25,Art.PALE)
	var widths:=[212.,159.,162.,192.]
	var headers:=["装备属性","当前","这件","变化"] if comparing else ["装备属性","","数值",""]
	var at:=left
	for i in 4:
		Art.middle(o,headers[i],Rect2(at,220.,widths[i],44.),21,Art.MUTE,false)
		at+=widths[i]
	for i in _compare.size():
		var row:Dictionary=_compare[i]
		var y:=268.+i*56.
		var color0:=Art.JADE if row.sign>0 else (Art.ROSE if row.sign<0 else Art.MUTE)
		Frame._metal(o,Rect2(left,y,728.,51.),6.,Color("1a3243") if i%2==0 else Color("112335"),Color("0d1828"))
		at=left
		for j in 4:
			var txt:String=[row.label,row.now,row.next,row.change][j]
			Art.middle(o,txt,Rect2(at,y,widths[j],51.),23 if j==0 else 26,[Art.STRAW,Art.MUTE,Art.PALE,color0][j],j!=0)
			at+=widths[j]
	if _estimates!="":
		Art.write(o,_estimates,Vector2(left+5.,535.),23,Art.GOLD,731.)
	Art.write(o,_trait,Vector2(left+5.,585.),21,Art.MUTE,731.)
	Art.thread(o,Vector2(52.,614.),1101.,Color(Art.BRASS,.71))
