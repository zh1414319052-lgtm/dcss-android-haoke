extends Control
## Two shelves of field notes. Lives above the lobby and epilogue only.
## Each slot keeps its original order and has a permanent numeric save key.
const Art=preload("res://scripts/ember_art.gd")
const Frame=Art.Frame
const Index=preload("res://scripts/ember_bestiary.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Origins=preload("res://scripts/ember_origins.gd")
const SHEET:=Vector2(1278.,784.)
var game:Node
var leaf:Control
var close:Button
var tab_foes:Button
var tab_kit:Button
var prev:Button
var next:Button
var cells:Array[Button]=[]
var page:=0
var selected:=-1
var kind:=0
var highlight:=""
var read_count:=[0,0]

func install(g:Node)->void:
	game=g
	name="FieldNotes"
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	leaf=Control.new()
	add_child(leaf)
	leaf.mouse_filter=MOUSE_FILTER_IGNORE
	leaf.size=SHEET
	leaf.draw.connect(_folio)
	close=Art.action(leaf,"返回",dismiss,"",false,24)
	tab_foes=Art.action(leaf,"敌踪",_switch.bind(0),"sword",false,23)
	tab_kit=Art.action(leaf,"行装",_switch.bind(1),"bag",false,23)
	prev=Art.action(leaf,"上一页",_turn.bind(-1),"",false,22)
	next=Art.action(leaf,"下一页",_turn.bind(1),"",false,22)
	Art.pos(tab_foes,481.,31.,241.,69.)
	Art.pos(tab_kit,742.,31.,243.,69.)
	Art.pos(close,1072.,31.,149.,69.)
	Art.pos(prev,597.,674.,172.,67.)
	Art.pos(next,1041.,674.,172.,67.)
	for i in 20:
		var b:=Art.blank(leaf,"",_pick.bind(i))
		b.draw.connect(_slot.bind(i))
		cells.append(b)
	resized.connect(_layout)
	_layout()

func _layout()->void:
	if is_instance_valid(leaf):leaf.position=((size-SHEET)*.5).round()
	queue_redraw()

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(Art.INK,.91))

func present(uid:="",entry_id:=-1)->void:
	var book:Dictionary=game._journal.book
	if book.is_empty():return
	highlight=uid
	read_count=[0,0]
	for s in book:read_count[int(int(s)>=Index.KIND_COUNT)]+=1
	var recent:=entry_id if entry_id>=0 and book.has(str(entry_id)) else _latest(-1)
	if recent<0:return
	kind=int(recent>=Index.KIND_COUNT)
	selected=recent
	page=floori(float(local_id(recent))/_capacity())
	show()
	_refresh()

func dismiss()->void:
	hide()
	highlight=""

func local_id(n:int)->int:
	return n-Index.KIND_COUNT if n>=Index.KIND_COUNT else n

func _capacity()->int:
	return 16 if kind==0 else 20

func _last_page()->int:
	return ceili(float(Index.KIND_COUNT if kind==0 else Index.KIT_COUNT)/_capacity())-1

func _first()->int:
	return (0 if kind==0 else Index.KIND_COUNT)+page*_capacity()

func _latest(type:int,scope:=false)->int:
	var record:=-1
	var largest:=-1
	for key:String in game._journal.book:
		var n:=int(key)
		if type>=0 and type!=int(n>=Index.KIND_COUNT):continue
		if scope and (n<_first() or n>=_first()+_capacity()):continue
		var row:Dictionary=game._journal.book[key]
		var weight:=int(row.number)+(1000 if highlight!="" and row.uid==highlight else 0)
		if weight>largest:
			largest=weight
			record=n
	return record

func _switch(to:int)->void:
	if not visible or kind==to:return
	kind=to
	selected=_latest(kind)
	page=floori(float(local_id(selected))/_capacity()) if selected>=0 else 0
	_refresh()

func _turn(d:int)->void:
	if not visible or page+d<0 or page+d>_last_page():return
	page+=d
	selected=_latest(kind,true)
	_refresh()

func _pick(index:int)->void:
	if not visible or index<0 or index>=_capacity():return
	var n:=_first()+index
	if not game._journal.book.has(str(n)):return
	selected=n
	_refresh()

func _refresh()->void:
	prev.disabled=page==0
	next.disabled=page==_last_page()
	tab_foes.text="敌踪   %d / %d"%[read_count[0],Index.KIND_COUNT]
	tab_kit.text="行装   %d / %d"%[read_count[1],Index.KIT_COUNT]
	for key in [prev,next,tab_foes,tab_kit]:key.queue_redraw()
	var cols:=4 if kind==0 else 5
	var step:=132. if kind==0 else 125.
	var origin:=906.-cols*step*.5
	for i in cells.size():
		var b:=cells[i]
		b.visible=i<_capacity() and _first()+i<(Index.KIND_COUNT if kind==0 else Index.KIND_COUNT+Index.KIT_COUNT)
		if not b.visible:continue
		var id:=_first()+i
		b.disabled=not game._journal.book.has(str(id))
		b.text="" if b.disabled else (Index.NAMES[id] if kind==0 else str(Index.TOOLS[local_id(id)][0]))
		Art.pos(b,origin+(i%cols)*step+6.,135.+floorf(i/float(cols))*step+6.+(13. if kind==1 else 0.),step-12.,step-12.)
		b.queue_redraw()
	leaf.queue_redraw()

func _slot(index:int)->void:
	if index>=_capacity():return
	var b:=cells[index]
	var n:=_first()+index
	var r:=Rect2(Vector2.ZERO,b.size).grow(-2.)
	var center:=r.get_center()
	if b.disabled:
		Frame._metal(b,r,9.,Color("182a3e"),Color("0c1526"))
		Frame._border(b,r,9.,Color("495a6ba5"),1.4)
		var low:=Color("476179")
		Frame._star(b,center,21.,30.,Color("22374a"))
		Frame._star(b,center,12.,17.,low)
		Frame._star(b,center,7.,11.,Color("132335"))
		for s in [-1.,1.]:
			b.draw_line(center+Vector2(18.*s,0.),center+Vector2(27.*s,0.),low,1.5,true)
		return
	var exact:=selected==n
	var fresh:=highlight!="" and str(game._journal.book[str(n)].uid)==highlight
	var col:=Art.GOLD if exact else (Art.JADE if fresh else Color("7e8fa1"))
	Frame._metal(b,r,7.,col,col.darkened(.32))
	var box:=r.grow(-5. if exact else -2.)
	if kind==0:Index.paint(b,n,box)
	else:Gear.icon(b,local_id(n),box.grow(-2.),Color(col,.4))
	if exact:
		Frame._star(b,Vector2(center.x,3.),11.,9.,Art.INK)
		Frame._star(b,Vector2(center.x,3.),8.,7.,Art.GOLD)
	if fresh:Frame._star(b,r.end-Vector2(10.,10.),6.,9.,Art.JADE)
	if b.button_pressed:b.draw_rect(box,Color(Art.GOLD,.2))

func _folio()->void:
	var o:=leaf
	Art.panel(o,Rect2(Vector2.ZERO,SHEET))
	Art.write(o,"远征图鉴",Vector2(49.,80.),37,Art.GOLD,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var total:=int(read_count[0])+int(read_count[1])
	Art.write(o,"已收录   %d / %d"%[total,Index.KIND_COUNT+Index.KIT_COUNT],Vector2(237.,77.),22,Art.STRAW)
	var sel:=tab_foes if kind==0 else tab_kit
	Art.thread(o,Vector2(54.,113.),1147.)
	var tab_center:=sel.position.x+sel.size.x*.5
	o.draw_line(Vector2(tab_center-79.,105.),Vector2(tab_center+79.,105.),Art.GOLD,2.6,true)
	Frame._star(o,Vector2(tab_center,105.),7.,7.,Art.GOLD)
	Art.gradient(o,Rect2(552.,154.,1.5,271.),Color(Art.BRASS,.0),Color(Art.BRASS,.78))
	Art.gradient(o,Rect2(552.,425.,1.5,279.),Color(Art.BRASS,.78),Color(Art.BRASS,.0))
	Frame._star(o,Vector2(552.,425.),5.,10.,Art.GOLD)
	Art.middle(o,"第 %d / %d 页"%[page+1,_last_page()+1],Rect2(791.,675.,226.,63.),22,Art.MUTE,false)
	if selected<0 or not game._journal.book.has(str(selected)):
		Art.Icons.new(o).draw_symbol("compass",Vector2(280.,311.),128.,Art.BRASS)
		Art.middle(o,"这页仍是空白",Rect2(49.,427.,463.,64.),32,Art.PALE)
		Art.middle(o,"遇见敌人时会留下画像。" if kind==0 else "物品进入背包后会收录到图鉴。",Rect2(40.,505.,471.,56.),23,Art.MUTE,false)
		return
	var entry:Dictionary=game._journal.book[str(selected)]
	var id:=local_id(selected)
	var frame:=Rect2(133.,147.,298.,298.)
	Art.Brush.glow(o,frame.get_center(),260.,Color(Art.BRASS,.278))
	var item:Array=Index.FOES[id] if kind==0 else Index.TOOLS[id]
	var title:=str(Index.NAMES[id]) if kind==0 else str(item[0])
	var flavor:=str(item[0] if kind==0 else item[1])
	var text:=str(item[1] if kind==0 else item[2])
	var accent:=Art.JADE if str(entry.uid)==highlight else Art.GOLD
	Frame._metal(o,frame.grow(5.),6.,accent,Art.BRASS)
	o.draw_rect(frame.grow(3.),Art.INK)
	if kind==0:Index.paint(o,id,frame)
	else:Gear.icon(o,id,frame.grow(-1.),Art.INK)
	for side in [-1.,1.]:
		var p:=frame.get_center()+Vector2(side*151.,0.)
		Frame._star(o,p,9.,17.,Art.INK)
		Frame._star(o,p,7.,13.,accent)
	Art.middle(o,title,Rect2(46.,460.,468.,56.),36,Art.PALE)
	Art.middle(o,flavor,Rect2(46.,523.,468.,36.),22,accent,false)
	var lines:=PackedStringArray()
	var current:=""
	for ch in text:
		if Art.Semi.get_string_size(current+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x>437. and ch not in "。！、，？":
			lines.append(current)
			current=""
		current+=ch
	if current!="":lines.append(current)
	for i in mini(3,lines.size()):
		Art.write(o,lines[i],Vector2(54.,598.+i*33.),22,Art.PALE,467.)
	Art.thread(o,Vector2(58.,683.),430.,Art.BRASS)
	var first:="初遇" if kind==0 else "初得"
	var foot:="%s    %s   ·   %s   ·   第 %d 回合"%[first,Origins.caption(entry.name),entry.place,int(entry.turn)]
	Art.middle(o,foot,Rect2(43.,700.,481.,45.),19,Art.MUTE,false)
