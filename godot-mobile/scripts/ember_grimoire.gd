extends RefCounted
## A verified shortcut submits only z, the informational ? on the list prompt,
## and one exact letter from that list. Aim, cost, risks and time belong to DCSS.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const S=preload("res://scripts/ember_sigils.gd")
var game:Node
var _ticket:Dictionary={}
var _sent:Dictionary={}
var _sent_at:=0
# Latch only the selected spell until command mode. Closing its menu precedes
# targeting and the impact packets, sometimes by several minutes.
var action_spell:=""
var _version:=0
var rows:Array=[]
var keys:Array[Button]=[]
var pins:Array[Button]=[]
var expanded:=-1
var learning:=false
var lone:=false

func _init(g:Node)->void:
	game=g

func pending()->bool:
	return not _ticket.is_empty() and Time.get_ticks_msec()<=int(_ticket.deadline)

func cancel()->void:
	_ticket={}

func clear()->void:
	_version+=1
	expanded=-1
	rows=[]
	keys=[]
	pins=[]

func reset()->void:
	cancel()
	clear()
	_sent={}

func _known()->Dictionary:
	return S.chosen(game._p_state,game._journal.run)

func _able()->bool:
	return game._in_game and not game._is_dead and not game._returning_to_lobby and game._client.is_core_connected() and game._journal.active() and not game._scenic.visible

func arm(command_id:String)->bool:
	cancel()
	var c:Node=game._turns
	if not _able() or not c.open() or c.mode!=1 or c.forced or not c.nearby:return false
	if c.actions[1].get_meta("command","")!=command_id:return false
	var sp:=_known()
	if sp.is_empty() or "CAST_"+str(sp.en)!=command_id:return false
	var p:Dictionary=game._p_state
	if int(sp.mp)>int(p.mp):return false
	_ticket={"name":str(p.name),"uid":str(game._journal.run.uid),"turn":int(p.turn),"k":int(sp.k),"en":str(sp.en),"deadline":Time.get_ticks_msec()+1550,"prompt":false}
	return true

func asked(exact:bool)->void:
	if _ticket.is_empty():return
	if not exact or game._turns.root_key!=122 or game._input_mode!=7:
		cancel()
		return
	_ticket.prompt=true

func after_mode(mode:int)->void:
	if mode==1:action_spell=""
	if mode not in [0,7]:cancel()
	if mode!=0:_sent={}

func opened(m:Dictionary)->bool:
	var ticket:=_ticket
	reset()
	if ticket.is_empty() or not ticket.prompt or Time.get_ticks_msec()>ticket.deadline:return false
	if not _able() or game._input_mode!=0 or game._turns.root_key!=122 or not S.is_cast(m):return false
	if game._menu_overlay.visible or not game._active_ui_stack.is_empty():return false
	var p:Dictionary=game._p_state
	if str(p.name)!=ticket.name or str(game._journal.run.uid)!=ticket.uid or int(p.turn)!=ticket.turn:return false
	var sp:=_known()
	if sp.is_empty() or int(sp.k)!=ticket.k or str(sp.en)!=ticket.en or int(p.mp)<int(sp.mp):return false
	if not S.complete(m,game._active_menu_items):return false
	var found:=0
	for item in game._active_menu_items:
		if S.hotkey(item)!=ticket.k:continue
		if not S.in_menu(item,sp):return false
		found+=1
	if found!=1:return false
	_choose(int(sp.k),str(sp.zh))
	return true

func sent()->bool:
	if _sent.is_empty():return false
	if Time.get_ticks_msec()-_sent_at>1250 or not is_same(_sent,game._active_menu):
		_sent={}
		return false
	return true

func key_from_list(code:int)->bool:
	if not S.letter(code) or game._input_mode!=0 or not game._active_ui_stack.is_empty():return false
	if game._turns.root_key not in [90,122] or not S.is_cast(game._active_menu):return false
	if not S.complete(game._active_menu,game._active_menu_items):return false
	var match_row:Dictionary={}
	for item in game._active_menu_items:
		if S.hotkey(item)!=code:continue
		if not match_row.is_empty():return false
		match_row=S.read(item,false,game._p_state)
		if match_row.is_empty():return false
	if match_row.is_empty():return false
	_choose(code,str(match_row.name))
	return true

func _choose(code:int,spell:String)->void:
	_sent=game._active_menu
	_sent_at=Time.get_ticks_msec()
	if S.is_cast(_sent) and game._turns.root_key in [90,122]:
		var i:=S.n_of(spell)
		action_spell=S.EN[i] if i>=0 else ""
		game._journal.note_cast(spell,int(game._p_state.turn))
	game._client.send_key(code)

func _fresh(i:int,version:int)->bool:
	if _version!=version or i<0 or i>=rows.size() or sent():return false
	if not _able() or not game._menu_overlay.visible or not game._active_ui_stack.is_empty() or game._input_mode!=0:return false
	var menu:Dictionary=game._active_menu
	if (learning and not S.is_memory(menu)) or (not learning and not S.is_cast(menu)):return false
	if not is_instance_valid(keys[i]) or not keys[i].is_visible_in_tree():return false
	var row:Dictionary=rows[i]
	for item in game._active_menu_items:
		if S.hotkey(item)==row.k:
			var check:=S.read(item,learning,game._p_state)
			return not check.is_empty() and check.name==row.name and check.en==row.en
	return false

func _pick(i:int,version:int)->void:
	if not _fresh(i,version):return
	if learning and rows[i].unready:
		expanded=-1 if expanded==i else i
		for j in keys.size():
			keys[j].get_parent().custom_minimum_size.y=180. if j==expanded else 135.
			keys[j].queue_redraw()
		if expanded>=0:
			var scroll:=game._menu_vbox.get_parent() as ScrollContainer
			scroll.call_deferred("ensure_control_visible",keys[i])
		return
	_choose(int(rows[i].k),str(rows[i].name))

func _pin(i:int,version:int)->void:
	if not _fresh(i,version) or learning:return
	var sp:=_known()
	var chosen:String=rows[i].en
	if chosen=="":return
	if sp.get("en","")==chosen:chosen="-"
	game._journal.run["sigil"]=chosen
	game._journal.flush()
	game._world.play_ui_click()
	_update_pins()
	game._menu_more_lbl.text="已取消固定，遇敌时将保留「能力」键。" if chosen=="-" else "已固定「%s」   ·   遇敌后可直接点右手边的法术图标，脚下物品和楼梯优先。" % rows[i].name

func _update_pins()->void:
	var chosen:String=_known().get("en","")
	for i in pins.size():
		var b:=pins[i]
		b.set_meta("on",chosen==rows[i].en)
		b.text="已固定" if b.get_meta("on") else "固定"
		b.queue_redraw()

func present()->bool:
	var m:Dictionary=game._active_menu
	learning=S.is_memory(m)
	if not learning and not S.is_cast(m):return false
	if not S.complete(m,game._active_menu_items):return false
	if not _able() or not game._active_ui_stack.is_empty() or game._active_menu_items.is_empty():return false
	var p:Dictionary=game._p_state
	var temp:=[]
	var known:={}
	# If any entry has an unfamiliar layout, preserve the full native list.
	for item in game._active_menu_items:
		if not item is Dictionary:return false
		var row:=S.read(item,learning,p)
		if row.is_empty() or known.has(row.k):return false
		temp.append(row)
		known[row.k]=true
	rows=temp
	lone=not learning and rows.size()==1
	var mp:="魔力  %d / %d" % [int(p.mp),int(p.mp_max)]
	var header:="施放法术      ·      "+mp
	if learning:
		var more:=DcssClient._strip_dcss_tags(str(m.get("more",""))).get_slice("\n",0).strip_edges()
		header="记忆法术     ·     角色 %d 级"%int(p.xl)
		if more.begins_with("剩余") and more.length()<22:header+="      "+more
	game._menu_title_lbl.text=header
	game._menu_more_lbl.text="点「查看」了解用法。点「记忆」后先确认，学习需要时间。" if learning else "点法术施放或瞄准    ·    固定后，遇敌可从右侧直接使用。再次点固定即可取消。"
	var height:=clampf(188.+float(rows.size())*144.,432.,765.)
	game._menu_shell.custom_minimum_size=Vector2(1116.,486.) if lone else Vector2(1204.,height)
	for i in rows.size():
		var strip:=HBoxContainer.new()
		strip.add_theme_constant_override("separation",15)
		strip.custom_minimum_size.y=314. if lone else 135.
		game._menu_vbox.add_child(strip)
		var b:=Art.blank(strip,str(rows[i].name),_pick.bind(i,_version))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.draw.connect(_paint.bind(b,i,_version))
		keys.append(b)
		if not learning:
			var pin:=Art.blank(strip,"固定",_pin.bind(i,_version))
			pin.custom_minimum_size=Vector2(123.,133.)
			pin.size_flags_vertical=Control.SIZE_SHRINK_CENTER
			pin.draw.connect(_draw_pin.bind(pin))
			pins.append(pin)
	_update_pins()
	game._menu_overlay.show()
	return true

func _draw_pin(b:Button)->void:
	var r:=Rect2(Vector2.ZERO,b.size).grow(-2.)
	var on:=bool(b.get_meta("on",false))
	var c:=Art.GOLD if on else Art.MUTE
	Frame._metal(b,r,12.,Color("78502e") if on else Color("1b3048"),Color("241a1d") if on else Art.NIGHT)
	if b.button_pressed:Frame._metal(b,r,12.,Color("725331"),Art.NIGHT)
	Frame._border(b,r,12.,c,1.5)
	var center:=Vector2(r.get_center().x,r.get_center().y-20.)
	b.draw_arc(center,24.,0,TAU,32,Color(c,.46),1.5,true)
	for n in 4:
		var v:=Vector2.from_angle(PI*.5*n)
		b.draw_line(center+v*21.,center+v*28.,c,1.8,true)
	Frame._star(b,center,17.,21.,c)
	Frame._star(b,center,10.,13.,Color("ffeaba") if on else Art.NIGHT)
	Art.middle(b,b.text,Rect2(0.,r.get_center().y+10.,b.size.x,44.),23,c)

func _paint(o:Button,i:int,version:int)->void:
	if version!=_version or i>=rows.size() or o.size.x<120.:return
	var row:Dictionary=rows[i]
	var n:int=row.id
	var c:Color=S.TINT[n] if n>=0 else Art.JADE
	var r:=Rect2(Vector2.ZERO,o.size).grow(-2.)
	var ink:=Color("31445b") if o.button_pressed else Color("15263c")
	Frame._metal(o,r,13.,ink,Art.NIGHT)
	Frame._border(o,r,13.,Color(c,.94 if o.is_hovered() or o.button_pressed or lone else .57),1.55)
	var box:=Rect2(22.,22.,270.,270.) if lone else Rect2(15.,15.,105.,105.)
	Frame._border(o,box.grow(3.),4.,c,1.8)
	if n>=0:o.draw_texture_rect_region(S.picture(n),box,S.region(n))
	else:
		o.draw_rect(box,Color("122135"))
		Art.Icons.new(o).draw_symbol("quill",box.get_center(),box.size.x*.68,c)
	var x:=321. if lone else 144.
	var span:=r.end.x-x-17.
	var rate:="失败率 "+str(row.rate)
	var y:=66. if lone else 42.
	var hx:=x+(53. if lone else 43.)
	var step:=37. if lone else 29.
	var offset:=28. if lone else 20.
	var badge:=Rect2(x,y-offset-13.,step,step)
	Frame._metal(o,badge,7.,Color(c,.55),Color("192638"))
	Frame._border(o,badge,7.,c,1.4)
	Art.middle(o,String.chr(row.k),badge,25 if lone else 21,Art.PALE)
	var action:=("收起" if expanded==i else "查看") if learning and row.unready else ("记忆" if learning else ("瞄准" if row.target else "施放"))
	if row.unready and not learning:action="缺魔"
	var line_col:=Art.ROSE if row.unready and not learning else c
	var field:=Rect2(r.end.x-(164. if lone else 139.),r.end.y-(87. if lone else 0.),139. if lone else 114.,60. if lone else 71.)
	if not lone:field.position.y=r.get_center().y-field.size.y*.5
	var room:=span if lone else span-143.
	Art.write(o,row.name,Vector2(hx,y),37 if lone else 28,Art.PALE,room-195.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var col:=Art.JADE
	if int(str(row.rate).trim_suffix("%").trim_prefix("<"))>=25:col=Art.ROSE
	Art.write(o,rate,Vector2(x,y-2.),23 if lone else 21,col,room,HORIZONTAL_ALIGNMENT_RIGHT,true)
	var stats:=str(row.school)
	if row.rank>0:stats+="    ·    %d 级" % int(row.rank)
	if not learning:stats+="    ·    魔力 %d" % int(row.mp)
	if learning and row.unready:stats+="    ·    角色等级不足"
	Art.write(o,stats,Vector2(x,113. if lone else 78.),24 if lone else 21,Art.MUTE if learning and row.unready else line_col,room)
	var hint:String=S.NOTES[n][0] if n>=0 else ("确认学习前请留意法术位和附近敌人。" if learning else ("选中后，按地牢提示指定目标。" if row.target else "留意消耗和失败率。"))
	if lone:
		Art.thread(o,Vector2(x,137.),room,c)
		Art.write(o,hint,Vector2(x,182.),23,Art.PALE,room)
		if n>=0:Art.write(o,S.NOTES[n][1],Vector2(x,217.),22,Art.MUTE,room)
		var note:="魔力不足，先恢复魔力。" if row.unready else ("先选目标，再确认释放。" if row.target else "轻触这张卡施放。")
		Art.write(o,note,Vector2(x,274.),22,line_col,room-field.size.x-18.)
	else:
		Art.write(o,hint,Vector2(x,112.),21,Art.MUTE,room)
		if expanded==i:
			var detail:String=S.NOTES[n][1] if n>=0 else "角色达到 %d 级后，再检查法术位是否足够。"%int(row.rank)
			Art.write(o,detail,Vector2(x,155.),23,c,room)
	var dark:bool=row.unready
	Frame._metal(o,field,10.,Color("243349") if dark else c,Color("111926") if dark else c.darkened(.29))
	Frame._border(o,field,10.,Color(c,.66) if dark else Art.PALE,1.7)
	Art.middle(o,action,field,25,Art.MUTE if dark else Art.INK,true,dark)
