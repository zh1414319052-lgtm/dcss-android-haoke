extends Control
## Choose a different approach to a particular defeat. No game commands are sent
## until the player confirms the selected origin.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Origins=preload("res://scripts/ember_origins.gd")
const Index=preload("res://scripts/ember_bestiary.gd")
const WIDTH:=1372.
const HEIGHT:=744.
var echo:Node
var stage:Control
var cards:Array[Button]=[]
var cancel:Button
var start:Button
var chosen:=-1
var _uid:=""
var _ticket:Dictionary={}
var _pop:Tween

func install(journal:Node)->void:
	echo=journal
	name="ReturnBySeed"
	hide()
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage=Control.new()
	stage.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(stage)
	stage.draw.connect(_paint)
	for i in Origins.ROLES.size():
		var b:=Art.blank(stage,Origins.ROLES[i].call,select.bind(i))
		b.draw.connect(_card.bind(i,b))
		cards.append(b)
	cancel=Art.action(stage,"返回战报",dismiss,"scroll",false,24)
	start=Art.action(stage,"重走此图",_send,"",true,27)
	resized.connect(_layout)
	_layout()

func _layout()->void:
	if not stage:return
	Art.pos(stage,(size.x-WIDTH)*.5,(size.y-HEIGHT)*.5,WIDTH,HEIGHT)
	Art.pos(cancel,40.,HEIGHT-125.,294.,88.)
	Art.pos(start,WIDTH-428.,HEIGHT-125.,388.,88.)
	var step:=(WIDTH-80.+16.)/float(maxi(1,cards.size()))
	for i in cards.size():
		Art.pos(cards[i],40.+step*i,176.-(12. if i==chosen else 0.),step-16.,317.)
	stage.queue_redraw()
	queue_redraw()

func open(ticket:Dictionary)->void:
	if visible or ticket.is_empty() or echo.page.is_empty():return
	_ticket=ticket
	_uid=str(echo.page.uid)
	show()
	_set_choice(maxi(int(_ticket.memory.role),0))
	if not echo.game._world.reduced_motion:
		modulate.a=.0
		_pop=create_tween()
		_pop.tween_property(self,"modulate:a",1.,.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func dismiss()->void:
	hide()
	if is_instance_valid(_pop):_pop.kill()
	modulate.a=1.
	_uid=""
	_ticket={}
	chosen=-1

func select(i:int)->void:
	if not visible or chosen==i or i<0 or i>=cards.size():return
	echo.game._world.play_ui_click()
	_set_choice(i)

func _set_choice(i:int)->void:
	chosen=i
	for b in cards:b.queue_redraw()
	start.text="用"+str(Origins.ROLES[i].call)+"再战"
	start.queue_redraw()
	_layout()

func _send()->void:
	if not visible or chosen<0 or _ticket.is_empty():return
	if _uid!=echo.page.get("uid","") or _ticket.code!=echo.page.get("map_code",""):return
	var id:=chosen
	var route:=_ticket
	dismiss()
	echo._send_to(id,route)

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(Art.INK,.90))

func _paint()->void:
	if _ticket.is_empty() or chosen<0:return
	var r:=Rect2(0.,0.,WIDTH,HEIGHT)
	var o:=stage
	var last:Dictionary=_ticket.memory
	var tint:Color=Art.COLORS[chosen]
	var role:Dictionary=Origins.ROLES[chosen]
	Frame._metal(o,r,19.,Color("1e3247"),Color("081323"))
	Frame._border(o,r,19.,Art.BRASS,2.4)
	Frame._border(o,r.grow(-8.),15.,Color(Art.GOLD,.42),1.2)
	Art.gradient(o,Rect2(22.,18.,WIDTH-44.,410.),Color("0e2033"),Color(Art.INK,.05))
	Art.Icons.new(o).draw_symbol("compass",Vector2(77.,72.),72.,Art.GOLD)
	Art.write(o,"同图再战",Vector2(133.,86.),41,Art.PALE,240.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(o,"地图种子   "+str(_ticket.code),Vector2(WIDTH-551.,70.),22,Art.MUTE,506.,HORIZONTAL_ALIGNMENT_RIGHT)
	var subtitle:="上次走到地牢第 %d 层"%int(last.depth)
	if int(last.foe)>=0:subtitle+="，败给了"+Index.NAMES[int(last.foe)]
	subtitle+="。这一次，你想怎么打？"
	Art.write(o,subtitle,Vector2(45.,135.),25,Art.STRAW,WIDTH-96.)
	var x:=cards[chosen].get_rect().get_center().x
	Frame._star(o,Vector2(x,500.),10.,13.,tint)
	Art.thread(o,Vector2(46.,550.),190.,Color(tint,.72))
	Art.thread(o,Vector2(WIDTH-232.,550.),186.,Color(tint,.72))
	Art.middle(o,str(role.loadout),Rect2(240.,509.,WIDTH-480.,42.),23,tint)
	Art.middle(o,str(role.hint),Rect2(140.,555.,WIDTH-280.,45.),26,Art.PALE,false)
	Art.middle(o,"从地牢第 1 层重新出发",Rect2(340.,619.,WIDTH-774.,44.),24,Art.STRAW)
	Art.middle(o,"不继承装备和等级，单独计分",Rect2(340.,663.,WIDTH-774.,32.),21,Art.MUTE,false)

func _card(i:int,b:Button)->void:
	if _ticket.is_empty():return
	var current:=i==chosen
	var r:=Rect2(Vector2.ZERO,b.size).grow(-2.)
	var tint:Color=Art.COLORS[i]
	var frame:=Art.GOLD if current else Color("957c5d")
	if b.button_pressed:frame=Art.PALE
	if current:Frame._metal(b,r.grow(6.),12.,Color(Art.GOLD,.65),Color(tint,.24))
	Frame._metal(b,r,10.,Color("223b54"),Art.INK)
	var face:=Rect2(5.,6.,b.size.x-10.,218.)
	Art.face(b,i,face,Color.WHITE if current or b.button_pressed else Color(.79,.84,.92))
	Art.gradient(b,Rect2(5.,145.,b.size.x-10.,80.),Color(Art.INK,0.),Art.INK)
	Art.gradient(b,Rect2(5.,224.,b.size.x-10.,84.),Art.INK,Color(tint,.2 if current else .04))
	Frame._border(b,r,10.,frame,3. if current else 1.6)
	if i==int(_ticket.memory.role):
		b.draw_rect(Rect2(5.,6.,80.,37.),Color(Art.INK,.9))
		Art.middle(b,"上次",Rect2(5.,5.,80.,37.),19,Art.STRAW)
	Art.middle(b,Origins.ROLES[i].call,Rect2(3.,206.,b.size.x-6.,49.),27,Art.GOLD if current else Art.PALE)
	Art.middle(b,Origins.ROLES[i].tag,Rect2(4.,262.,b.size.x-8.,36.),21,tint,false)
