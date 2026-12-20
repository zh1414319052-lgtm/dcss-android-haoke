extends Control
## The native t command prints an option list and waits for one key. Never
## synthesize the second key. Accept only the choices in this prompt.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Cue=preload("res://assets/ember/foley/orders.wav")
const BOX:=Vector2(1080.,546.)
const SHOUT:=116
const ESC:=27
const DATA:={
	116:["呼喊引敌","大声呼喊",""],
	97:["指定目标","让同伴围攻选中的敌人","reticle"],
	114:["指示撤退","选一个撤退的方向","compass"],
	102:["跟随我","让同伴回到身边","shield"],
	103:["守住此处","让同伴留下来守卫","locked"],
	115:["停止攻击","让同伴停手","hour"]
}
const ACTIONS:={116:"放声呼喊",97:"指挥围攻",114:"指挥撤退",102:"让同伴跟随",103:"让同伴守卫",115:"让同伴停手"}
var host:Node
var tray:Button
var buttons:Dictionary={}
var close:Button
var offered:Dictionary={}
var ready_list:=false
var choice:=0
var _reading:=false
var _origin:=""
var _turn:=-1
var _signal:=-1
var _actor:=""
var _corner:=Vector2.ZERO
var _finger:=-1
var _latch:=-1
var _brass:ArrayMesh

func install(g:Node)->void:
	host=g
	hide()
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in DATA:
		var b:=Art.blank(self,DATA[k][0],Callable())
		b.draw.connect(_paint.bind(b,int(k)))
		_wire(b,k)
		buttons[k]=b
	close=Art.action(self,"取消",Callable(),"down",false,25)
	_wire(close,ESC)
	resized.connect(_layout)
	_layout()

func _wire(b:Button,k:int)->void:
	b.button_down.connect(func():
		if visible and _finger<0 and not b.disabled and _current():
			_finger=k
			_latch=host._turns.epoch)
	b.pressed.connect(func():
		var armed:bool=_finger==k and _latch==host._turns.epoch
		unarm()
		if armed and visible and _current():host._turns.answer(k))
	b.button_up.connect(_released.bind(k),CONNECT_DEFERRED)

func _released(k:int)->void:
	if k==_finger:unarm()

func unarm()->void:
	_finger=-1
	_latch=-1

func _current()->bool:
	return host._turns.root_key==SHOUT and host._turns.mode==7 and host._input_mode==7 and _turn==int(host._p_state.turn) and _origin==str(host._p_state.name) and host._turns.open() and not host._turns.issued and not host._menu_overlay.visible

func clear()->void:
	hide()
	unarm()
	offered.clear()
	ready_list=false
	choice=0
	_reading=false
	_origin=""
	_turn=-1
	_signal=-1
	_actor=""

func start(k:int)->void:
	clear()
	if k!=SHOUT:return
	_turn=int(host._p_state.turn)
	_origin=str(host._p_state.name)

static func option(line:String)->int:
	var s:=line.strip_edges()
	if s.begins_with("t - ") and (s.ends_with("!") or s.ends_with("！")):return SHOUT
	if (s.begins_with("盟友指令") or s.begins_with("Orders for allies")) and "a - " in s:return 97
	if s.begins_with("r - ") and "s - " in s:return 114
	if s.begins_with("g - ") and "f - " in s:return 103
	if (s.begins_with("其他任意键") and "取消" in s) or s.begins_with("Anything else - Cancel"):return ESC
	return 0

func feed(line:String,channel:int,n:int)->bool:
	if _turn<0 or n!=_turn or choice!=0 or ready_list:return false
	if channel==2 and line in ["要下达什么指令？","What are your orders?"]:
		_reading=true
		return true
	if not _reading or channel!=0:return false
	var code:=option(line)
	if code==0:return false
	if code==ESC:
		ready_list=true
		_reading=false
	elif code==114:offered.merge({114:true,115:true})
	elif code==103:offered.merge({103:true,102:true})
	else:offered[code]=true
	return true

func sync()->void:
	if not ready_list or choice!=0 or not _current():
		hide()
		unarm()
		return
	if visible:return
	host._turns.pad.cancel()
	host._turns._clear_camera()
	host._turns.close_aux()
	for k in buttons:
		var b:Button=buttons[k]
		b.disabled=not offered.has(k)
		b.queue_redraw()
	move_to_front()
	show()
	_layout()

func accept(k:int)->bool:
	if not visible or not _current() or choice!=0:return false
	if k==33:k=SHOUT
	if k!=ESC and not offered.has(k):return false
	choice=k
	unarm()
	if k!=ESC:host._journal.note_order(ACTIONS[k],_turn)
	if k==SHOUT:
		_signal=_turn
		_actor=_origin
	return true

func reply(raw:String,channel:int,n:int)->String:
	if channel!=8 or n!=_signal or _signal<0:return raw
	if " for attention" not in raw and " wildly" not in raw:return raw
	if not host._in_game or host._is_dead or host._returning_to_lobby or _actor!=str(host._p_state.name):return raw
	_signal=-1
	var w:Node=host._world
	if w._hero_initialized and not w.hero_dead:
		w._play_sfx(Cue,-10.)
		if not w.reduced_motion and not w.is_first_person():
			var center:Vector3=w._hero_world_pos+Vector3.UP*.079
			w._clash._arc(center,2,Color("ffbf5e"),4.06,.85,true,.89)
			w._clash._arc(center,2,Color("ffeaae"),2.81,.51,true,.72)
	return raw.replace("你大喊 for attention","你放声呼喊，试图引起注意").replace("You shout for attention","你放声呼喊，试图引起注意").replace(" for attention","，试图引起注意").replace(" wildly","，声震四方").replace(", and the damned howl along","，亡魂也跟着嚎叫")

func _layout()->void:
	if not is_instance_valid(close):return
	_corner=((size-BOX)*.5).round()
	var x:=_corner.x
	var y:=_corner.y
	Art.pos(close,x+874.,y+29.,166.,65.)
	Art.pos(buttons[SHOUT],x+44.,y+136.,407.,365.)
	var j:=0
	for k in DATA:
		if k==SHOUT:continue
		Art.pos(buttons[k],x+486.,y+136.+75.*j,550.,65.)
		j+=1
	queue_redraw()

# A curved bronze signal horn. The same engraving is used on the menu tab.
func _horn(o:CanvasItem,p:Vector2,z:float)->void:
	if _brass==null:_brass=_build_horn()
	o.draw_mesh(_brass,null,Transform2D(0.,Vector2.ONE*z,0.,p))

static func _build_horn()->ArrayMesh:
	var ink:=preload("res://scripts/ember_strokes.gd").new()
	var gold:=Color("ffdc8b")
	var edge:=Color("945038")
	for n in 3:
		ink.ring(Vector2(45.,-27.),44.+n*16.,Color(gold,1.-n*.23),4.,-.82,.20,21)
	var last:=PackedVector2Array()
	for j in 19:
		var t:=j/18.
		var center:=Vector2(-102.+178.*t,31.+90.*t-145.*t*t)
		var u:=Vector2(178.,90.-290.*t).normalized()
		var span:=Vector2(-u.y,u.x)*(6.+42.*t*t)
		var row:=PackedVector2Array([center-span,center-span*.52,center+span*.02,center+span*.56,center+span])
		var band:=j in [1,6,9,15,17,18]
		var colors:=[Color("ce7e38"),Color("fff1b8"),Color("ecaf53"),edge] if band else [Color("803a20"),Color("edae54"),Color("ad5c2b"),Color("592739")]
		if j>0:
			for i in 4:
				ink.tri(last[i],row[i],row[i+1],colors[i])
				ink.tri(last[i],row[i+1],last[i+1],colors[i])
			ink.line(last[0],row[0],gold,2.1)
			ink.line(last[4],row[4],Color("d88b47"),2.1)
		if band:ink.line(row[0],row[4],gold,2.)
		last=row
	var bell:=Vector2(76.,-24.)
	for ring in [[50.,gold],[43.,Color("994522")],[36.,Color("3f1a20")]]:
		var c:=bell+(Vector2(-.7,.7) if ring[0]==36. else Vector2.ZERO)
		var prev:=Vector2.ZERO
		for j in 37:
			var a:=TAU*j/36.
			var q:=c+Vector2(cos(a),.24*sin(a)).rotated(.728)*float(ring[0])
			if j>0:ink.tri(c,prev,q,ring[1])
			prev=q
	return ink.finish()

func _paint(b:Button,k:int)->void:
	var r:=Rect2(Vector2.ONE,b.size-Vector2.ONE*2.)
	var locked:=b.disabled
	var accent:=Art.GOLD if k==SHOUT else Art.JADE
	var c:=Color("8596aa") if locked else accent
	var back:=Color("40232a") if k==SHOUT else Color("152b42")
	if locked:back=Color("192436")
	if b.button_pressed:back=Color("694120") if k==SHOUT else Color("265361")
	Frame._metal(b,r,10.,back,Art.NIGHT)
	Frame._border(b,r,10.,Color(c,.65 if not locked else .36),2.)
	if k==SHOUT:
		var p:=Vector2(188.,100.)
		for j in 3:
			b.draw_arc(p,72.+j*13.,0.,TAU,76,Color(Art.GOLD,.16-.041*j),1.4,true)
		_horn(b,p,.92)
		if locked:b.draw_rect(Rect2(23.,12.,360.,179.),Color(Art.NIGHT,.72))
		Art.middle(b,"暂时无法呼喊" if locked else "放声呼喊",Rect2(5.,181.,397.,63.),37,c)
		Art.thread(b,Vector2(51.,255.),305.,c)
		Art.middle(b,"当前状态下无法出声" if locked else "可能引来不止一个敌人",Rect2(6.,267.,395.,40.),24,Art.PALE,false)
		Art.middle(b,"留意右侧的同伴指令" if locked else "消耗一回合",Rect2(7.,308.,393.,33.),20,c)
	else:
		Art.Icons.new(b).draw_symbol(DATA[k][2],Vector2(40.,33.),30.,c)
		Art.write(b,DATA[k][0],Vector2(77.,42.),25,c,127.,HORIZONTAL_ALIGNMENT_LEFT,true)
		Art.write(b,"当前无法下令" if locked else DATA[k][1],Vector2(218.,41.),21,Art.MUTE if locked else Art.PALE,321.)

func paint_tab()->void:
	var r:=Rect2(Vector2.ONE,tray.size-Vector2.ONE*2.)
	Frame._metal(tray,r,8.,Color("673c25") if tray.button_pressed else Color("322434"),Art.NIGHT)
	Frame._border(tray,r,8.,Art.BRASS,1.7)
	_horn(tray,Vector2(46.,33.),.23)
	Art.write(tray,"呼喊与号令",Vector2(100.,40.),25,Art.GOLD,145.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(tray,"引敌靠近，或指挥同伴",Vector2(266.,39.),21,Art.PALE,296.)
	Art.Icons.new(tray).draw_symbol("up",Vector2(tray.size.x-30.,31.),22.,Art.GOLD)

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(Art.INK,.73))
	Art.panel(self,Rect2(_corner,BOX),Art.GOLD)
	Art.write(self,"呼喊与号令",_corner+Vector2(49.,75.),37,Art.GOLD,243.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(self,"第 %d 回合　·　下令耗时，取消不耗时" % _turn,_corner+Vector2(326.,73.),24,Art.MUTE,495.)
	Art.thread(self,_corner+Vector2(43.,113.),994.)
