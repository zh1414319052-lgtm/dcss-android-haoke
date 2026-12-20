extends Control
## The map is a read-only overlay. The separate Travel button hands one
## checked target to TurnControls. Stairs are never activated from this sheet.
const Art=preload("res://scripts/ember_art.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Key=preload("res://scripts/atlas_key.gd")
const Chart=preload("res://scripts/atlas_chart.gd")
const Legend=["hero","stairs_down","stairs_up","escape_up","passage","portal","hostile","friend","item","trap","altar","shop","door","water","lava","hatch","fountain","neutral"]
var game:Node
var sheet:Chart
var exit:Button
var mini:Button
var here:Button
var whole:Button
var minus:Button
var plus:Button
var travel:Button
var rows:Dictionary={}
var choice:=Key.NONE
var _level:=[]
var _right:=Rect2()
var _field:=Rect2()
var _origin:=Key.NONE
var _allow:=false
var _selected_kind:=""
var _selection:=0
var _armed:=-1
var _destinations:Dictionary={}

func install(controller:Node)->void:
	game=controller
	hide()
	name="FloorAtlas"
	mouse_filter=Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet=Chart.new()
	add_child(sheet)
	sheet.install(game,true)
	sheet.picked.connect(select)
	exit=Art.action(self,Key.say("返回游戏","Return"),dismiss,"",false,24)
	mini=Art.action(self,Key.say("收起小图","Hide mini"),_hide_small,"",false,21,Art.MUTE)
	minus=Art.action(self,"−",_resize.bind(.70),"",false,31)
	plus=Art.action(self,"+",_resize.bind(1.44),"",false,30)
	whole=Art.action(self,Key.say("全层","Fit"),sheet.whole,"",false,22)
	here=Art.action(self,Key.say("我的位置","Locate me"),_locate,"",false,22,Key.HERO)
	for k:String in Key.WAYPOINTS:
		var b:=Art.blank(self,Key.title(k),_cycle.bind(k))
		b.draw.connect(_row.bind(k,b))
		rows[k]=b
	travel=Art.action(self,Key.say("前往楼梯","Walk to stairs"),_go,"",true,25)
	travel.button_down.connect(func():_armed=_selection if _allow and sheet._pointers.is_empty() else -1)
	resized.connect(_layout)

func _layout()->void:
	if not is_instance_valid(travel) or size.x<100.:return
	var w:=minf(size.x-88.,1990.)
	var h:=minf(size.y-64.,1070.)
	var x:=roundf((size.x-w)*.5)
	var y:=roundf((size.y-h)*.5)
	_field=Rect2(x,y,w,h)
	_right=Rect2(x+w-456.,y+103.,425.,h-135.)
	var rw:=_right.size.x
	var rx:=_right.position.x
	var by:=_field.end.y-94.
	Art.pos(sheet,x+31.,y+103.,rx-x-56.,h-217.)
	Art.pos(exit,_field.end.x-211.,y+27.,180.,58.)
	Art.pos(mini,_field.end.x-389.,y+27.,161.,58.)
	Art.pos(minus,x+32.,by,81.,62.)
	Art.pos(plus,x+123.,by,81.,62.)
	Art.pos(whole,x+218.,by,119.,62.)
	Art.pos(here,x+351.,by,182.,62.)
	for i in Key.WAYPOINTS.size():
		Art.pos(rows[Key.WAYPOINTS[i]],rx,_right.position.y+46.+float(i)*67.,rw,60.)
	Art.pos(travel,rx,_right.position.y+356.,rw,67.)
	queue_redraw()

func _current_level()->Array:
	var w:Node=game._world
	return [w.chart.generation,w.current_branch,w.current_depth]

func present()->void:
	var t:Node=game._turns
	if visible or not t.open() or t.mode!=1 or t.forced or t.orders.visible or t.guide.visible:return
	if game._prompt_bar.visible or game._log_expanded or game._pack.visible or (is_instance_valid(game._codex) and game._codex.visible):return
	game._close_hud_popups()
	game._trail.atlas_seen()
	t.release_all()
	_level=_current_level()
	_origin=game._world._dcss_grid
	sheet.cancel()
	sheet.zoom=1.
	choice=Key.NONE
	_selected_kind=""
	_armed=-1
	show()
	_layout()
	_sync_sites()
	var down:Array=_destinations.stairs_down
	var under:String=game._world.chart.known.get(_origin,"")
	select(_origin if under in ["stairs_up","stairs_down"] or down.is_empty() else down[0])
	game._world.play_ui_click()

func _sync_sites()->void:
	var w:Node=game._world
	w.chart.sync(w)
	for k:String in Key.WAYPOINTS:
		var points:Array=w.chart.sites.get(k,[]).duplicate()
		points.sort_custom(func(a:Vector2i,b:Vector2i):
			var ad:=a.distance_squared_to(_origin)
			var bd:=b.distance_squared_to(_origin)
			return ad<bd if ad!=bd else a<b)
		_destinations[k]=points

func changed()->void:
	if not visible:return
	if _level!=_current_level() or _origin!=game._world._dcss_grid:
		dismiss()
		return
	_sync_sites()
	select(choice if game._world.chart.known.has(choice) else _origin)

func dismiss()->void:
	if not visible:return
	hide()
	_armed=-1
	sheet.cancel()
	_destinations.clear()
	game._turns._clear_camera()
	game._minimap_dirty=true
	game._minimap_cd=0.

func _hide_small()->void:
	game._set_minimap_visible(false)
	dismiss()

func _resize(scale_by:float)->void:
	sheet.scale_at(scale_by,sheet.size*.5)

func _locate()->void:
	select(_origin)
	sheet.focus(_origin)

func _cycle(k:String)->void:
	if not visible:return
	var all:Array=_destinations[k]
	if all.is_empty():return
	var next:Vector2i=all[(all.find(choice)+1)%all.size()]
	select(next)
	sheet.focus(next)
	game._world.play_ui_click()

func _condition(g:Vector2i,k:String)->String:
	if g==_origin:
		if k=="stairs_down" or k=="stairs_up":
			var pick:bool=game._is_pickable_item(game._world.cells.get(g,{}).get("hi"))
			if pick:return Key.say("楼梯上有物品，先拾取或用「更多」。","Loot here. Pick it up or use More.")
			return Key.say("已在楼梯上，返回后点「下层」。","Already here. Return and tap Down.") if k=="stairs_down" else Key.say("已在楼梯上，返回后点「上层」。","Already here. Return and tap Up.")
	if k=="escape_up":
		if _destinations.stairs_down.is_empty():
			return Key.say("离开会结束本局。点「探索」找楼梯。","Exit ends the run. Explore to find stairs.")
		return Key.say("通往地牢外，离开会结束本局。","Leaving the dungeon ends this run.")
	if k in ["hatch_up","hatch_down"]:return Key.say("单向通道，无法沿原路返回。","One way only. No return staircase.")
	if k not in ["stairs_down","stairs_up"]:
		if g==_origin and _destinations.stairs_down.is_empty():return Key.say("还没发现下行楼梯，继续探索。","No stairs down yet. Keep exploring.")
		return Key.say("点地图查看，点楼梯可定位。","Tap the map to inspect a tile.")
	return game._turns.stair_block(g,k)

func select(g:Vector2i)->void:
	if not visible:return
	_selection+=1
	choice=g
	sheet.selected=g
	_selected_kind=game._world.chart.known.get(g,"floor")
	_allow=_condition(g,_selected_kind).is_empty()
	travel.disabled=not _allow
	if _selected_kind=="stairs_down" or _selected_kind=="stairs_up":
		travel.text=Key.say("前往"+Key.title(_selected_kind),"Walk to stairs")
		if g==_origin:travel.text=Key.say("已到达楼梯","On the stairs")
	elif _selected_kind=="escape_up":travel.text=Key.say("地牢出口","Dungeon exit")
	else:travel.text=Key.say("请先选择楼梯","Select stairs")
	for k in rows:
		rows[k].disabled=_destinations[k].is_empty()
		rows[k].queue_redraw()
	travel.queue_redraw()
	sheet.refresh()
	queue_redraw()

func _go()->void:
	if not visible or _armed!=_selection or not _allow or not sheet._pointers.is_empty():return
	_armed=-1
	if _level!=_current_level() or _origin!=game._world._dcss_grid:
		dismiss()
		return
	if not _condition(choice,_selected_kind).is_empty():
		changed()
		return
	var target:=choice
	var kind:=_selected_kind
	dismiss()
	game._turns.travel_stair(target,kind)

func _row(k:String,b:Button)->void:
	if not visible or not _destinations.has(k):return
	var all:Array=_destinations[k]
	var col:=Key.hue(k)
	var r:=Rect2(Vector2.ZERO,b.size).grow(-2.)
	var selected:=_selected_kind==k
	var tint:=col if selected or (not b.disabled and b.is_hovered()) else Color("577187")
	Art.Frame._metal(b,r,10.,tint,Color(tint,.32))
	var alpha:=.24 if b.button_pressed else .13 if selected else .036
	Art.Frame._metal(b,r.grow(-1.7),9.,Color("102134").lerp(col,alpha),Color("070f1c"))
	Key.badge(b,Vector2(32,b.size.y*.5),k,16.)
	Art.write(b,Key.title(k),Vector2(65,39),23,col if selected else Art.PALE,205.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var n:=all.size()
	var text:=Key.say("未发现","Unseen") if n==0 else str(n)+Key.say(" 处"," found")
	if selected and n>0:text="%d / %d"%[all.find(choice)+1,n]
	Art.write(b,text,Vector2(b.size.x-169.,39),20,Art.MUTE if n==0 else col,119.,HORIZONTAL_ALIGNMENT_RIGHT,true)
	if n>0:
		var p:=Vector2(b.size.x-23.,b.size.y*.5)
		b.draw_polyline(PackedVector2Array([p+Vector2(-6,-7),p,p+Vector2(-6,7)]),col,2.6,true)
	if b.disabled:b.draw_rect(r.grow(-3.),Color("07121e55"))

func _name_of(g:Vector2i)->String:
	var c:Dictionary=game._world.cells.get(g,{})
	var k:=_selected_kind
	var label:=Key.title(k)
	if k=="door_closed" and c.get("hs","")=="door_runed":label=Key.title("door_runed")
	elif k not in Key.WAYPOINTS and Key.zh and c.get("hl","")!="":label=str(c.hl)
	if g==_origin and k=="floor":return Key.say("我的位置","My position")
	if int(c.get("hv",0))==2:
		var actor:String=game._world.chart.actor(c)
		if not actor.is_empty():
			var name_key:="zh" if Key.zh else "en"
			label+=" · "+str(c.hm.get(name_key,Key.title("hostile" if actor=="elite" else actor)))
		elif game._is_pickable_item(c.get("hi")):
			var item_name:=str(c.hi.get("n","")).strip_edges()
			if Key.zh and not item_name.is_empty():label+=" · "+game._localize_hero_ids(Gear.name_only(item_name))
			else:label+=" · "+Key.title("item")
		elif c.get("hc") is Dictionary:label+=" · "+Key.title("cloud")
	return label

func _draw()->void:
	if not visible or not game or _destinations.is_empty():return
	draw_rect(Rect2(Vector2.ZERO,size),Color("020711dc"))
	Art.panel(self,_field)
	var x:=_field.position.x+36.
	var y:=_field.position.y
	var floor_name:=str(game._p_state.get("place",""))
	if game._world.current_branch=="D":floor_name=Key.say("地牢","Dungeon")
	elif not Key.zh:floor_name=str(game._world.current_branch)
	var depth:=int(game._world.current_depth)
	var floor_text:=floor_name+Key.say("  ·  第 %d 层","  ·  Floor %d")%depth if depth>0 else floor_name
	Art.Icons.new(self).draw_symbol("compass",Vector2(x+21.,y+57.),44.,Art.GOLD)
	Art.write(self,Key.say("楼层地图","Floor map"),Vector2(x+59.,y+69.),34,Art.PALE,228.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var title_x:=x+(248. if Key.zh else 294.)
	Art.write(self,floor_text,Vector2(title_x,y+66.),26,Art.GOLD,310.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(self,Key.say("第 %d 回合","Turn %d")%int(game._p_state.turn),Vector2(title_x+340.,y+64.),21,Art.MUTE)
	Art.thread(self,Vector2(x,y+90.),_field.size.x-76.)
	var lhs:=here.get_rect().end.x+25.
	var hint:=Key.say("点选查看  ·  双指缩放  ·  放大后拖动","Tap to inspect  ·  Pinch to zoom  ·  Drag to pan")
	Art.write(self,hint,Vector2(lhs,here.position.y+39.),20,Art.MUTE,sheet.get_rect().end.x-lhs,HORIZONTAL_ALIGNMENT_RIGHT)
	var sx:=_right.position.x
	var sy:=_right.position.y
	var rw:=_right.size.x
	Art.write(self,Key.say("楼梯定位","Stairs & exits"),Vector2(sx+3.,sy+29.),23,Art.GOLD,228.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(self,Key.say("再点切换","Tap to cycle"),Vector2(sx+220.,sy+29.),18,Art.MUTE,rw-223.,HORIZONTAL_ALIGNMENT_RIGHT)
	Art.write(self,_name_of(choice),Vector2(sx+5.,sy+286.),26,Art.PALE,rw-10.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var msg:=_condition(choice,_selected_kind)
	if msg=="":msg=Key.say("行走消耗回合，到达后手动换层。","Walking takes turns. Use stairs on arrival.")
	Art.write(self,msg,Vector2(sx+5.,sy+327.),21 if Key.zh else 18,Art.MUTE,rw-7.)
	Art.thread(self,Vector2(sx+5.,sy+448.),rw-6.)
	Art.write(self,Key.say("图例","Map key"),Vector2(sx+4.,sy+485.),23,Art.GOLD,193.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(self,Key.say("暗处为已探索区域","Dim tiles are memory"),Vector2(sx+124.,sy+485.),18,Art.MUTE,rw-130.,HORIZONTAL_ALIGNMENT_RIGHT)
	var dy:=minf(52.,(_right.size.y-504.)/6.)
	for i in Legend.size():
		var k:String=Legend[i]
		var p:=Vector2(sx+19.+(i%3)*rw/3.,sy+507.+dy*(.5+floorf(float(i)/3.)))
		Key.badge(self,p,k,12.)
		var name0:=Key.title(k)
		if k=="stairs_down":name0=Key.say("下楼","Down")
		if k=="stairs_up":name0=Key.say("上楼","Up")
		if k=="escape_up":name0=Key.say("出口","Exit")
		Art.write(self,name0,p+Vector2(23.,7.),20,Art.PALE,rw/3.-45.)
