extends Control
## DCSS's Lua stops Tab at <=50% in this build. Keep arrow attacks, the
## keyboard, targeting, spell and item confirmations entirely in the core.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Pack=preload("res://scripts/ember_pack.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Potions=preload("res://scripts/ember_potions.gd")
const Index=preload("res://scripts/ember_bestiary.gd")
const ICONS:=[30,31,39]
const TONES:=[Color("ffa999"),Color("ffdb87"),Color("92e7f7")]
const TITLES:=["药水","卷轴","唤起物品"]
const EXTENT:=Vector2(1112.,536.)
var game:Node
var keys:Array[Button]=[]
var close:Button
var _corner:=Vector2.ZERO
var _who:=""
var _turn:=-1
var _hp:=0
var _max:=0
var _counts:Array=[]
var _names:=["","","",""]
var _grip:=0
var _foe:=-1
var _near:=0
var _seen:=0
var _danger:=false
var _tips:Array=[]
var _role:=-1
var _look:=""

static func low(p:Dictionary)->bool:
	var hp:=int(p.get("hp",0))
	return hp>0 and hp*2<=int(p.get("hp_max",0))

func install(host:Node)->void:
	game=host
	hide()
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 3:
		var b:=Art.blank(self,TITLES[i],_choose.bind(i))
		b.draw.connect(_paint.bind(b,i))
		keys.append(b)
	close=Art.action(self,"返回手动操作",dismiss,"compass",true,24)
	resized.connect(_layout)
	_layout()

func _layout()->void:
	if not is_instance_valid(close):return
	_corner=((size-EXTENT)*.5).round()
	for i in 3:
		Art.pos(keys[i],_corner.x+44.+i*252.,_corner.y+391.,237.,103.)
	Art.pos(close,_corner.x+810.,_corner.y+391.,258.,103.)
	queue_redraw()

func _active()->bool:
	return game._in_game and not game._is_dead and not game._returning_to_lobby and game._input_mode==1 and game._turns.mode==1 and not game._turns.forced and not game._turns.issued and game._client.is_core_connected() and not game._scenic.visible and not game._menu_overlay.visible and low(game._p_state)

func open()->void:
	if visible or not _active() or not game._turns.open():return
	game._turns.release_all()
	var p:Dictionary=game._p_state
	_who=str(p.name)
	_turn=int(p.turn)
	_hp=int(p.hp)
	_max=int(p.hp_max)
	_danger=int(p.get("poison_survival",-1))==0
	_role=int(game._journal.run.get("role",-1))
	_look=game._world._hero_species_key
	_counts=Pack.family_counts(p.inv,_names)
	_grip=int(game._world._grasp.state)
	for i in 3:
		keys[i].disabled=int(_counts[i+1])==0
		keys[i].queue_redraw()
	_survey(game._world)
	show()
	_layout()

func _survey(w:Node)->void:
	_foe=-1
	_near=0
	_seen=0
	var best:=999
	for mid in w._monsters:
		var md:Dictionary=w._monsters[mid]
		if not Index.hostile_in_view(w,mid,md):continue
		var d:Vector2i=md.grid-Vector2i(w._dcss_grid)
		var dist:=maxi(absi(d.x),absi(d.y))
		_seen+=1
		if dist<=1:_near+=1
		var id:=Index.foe_id(str(md.zh))
		if dist>best or (dist==best and _foe>=0):continue
		best=dist
		_foe=id if id>=0 and game._journal.book.has(str(id)) else -1
	if w._fury.active():
		_tips=["狂暴时无法喝药或读卷，留意贴身的敌人。","狂暴将尽，结束后会迟缓。"] if w._fury.phase==w._fury.FADING else ["狂暴时无法喝药或读卷，近战更强。","没在攻击时，狂暴会更快结束。"]
		if _danger:_tips[0]="毒素可能致命，狂暴时无法喝药或读卷。"
	elif _danger:
		_tips=["毒素可能致命，先看看有没有解毒手段。","若有已鉴定的治疗药水，查看效果再决定。"]
	elif _grip>0:
		_tips=["被缠住时，原地等待也可能受伤。","朝空地移动可尝试挣脱，失败也会消耗时间。"]
		if _near>0:_tips[1]="点红色方向攻击，或朝空地移动尝试挣脱。"
	elif w._fury.slowed:
		_tips=["行动迟缓，敌人可能接连出手。","优先找掩护，离开贴身敌人时留意追击。"]
	elif _near>=2:
		_tips=["点方向盘上标红的方向，就能攻击身边的敌人。","被围住时，留意能减少夹击的门口和窄道。"]
	elif _near==1:
		_tips=["点方向盘上标红的方向，就能攻击身边的敌人。","离开贴身敌人时，小心它趁机追击。"]
	elif _seen>0:
		_tips=["敌人还没贴身。留意射程，借墙角挡住视线。","想主动出手，可用「主手」或「施法」选目标。"]
	else:
		_tips=["眼下没看到敌人。留意脚下的火焰或毒雾。","确认周围安全后，可以用「休息」恢复体力。"]

func dismiss()->void:
	hide()
	_who=""
	_turn=-1

func _choose(i:int)->void:
	if not visible:return
	var p:Dictionary=game._p_state
	var current:=_active() and _turn==int(p.turn) and _who==str(p.name) and _hp==int(p.hp)
	if not current:
		dismiss()
		return
	if i<0 or i>=keys.size() or keys[i].disabled:return
	dismiss()
	game._pack.focus_family(i+1)

func _paint(b:Button,i:int)->void:
	if _counts.size()!=4:return
	var c:Color=TONES[i]
	var r:=Rect2(Vector2.ZERO,b.size).grow(-1.5)
	var empty:=b.disabled
	var shade:=Color("435568") if empty else c
	Frame._metal(b,r,11.,Color("304964") if b.button_pressed else Color("192a40"),Art.NIGHT)
	Frame._border(b,r,11.,Color(shade,.92),1.8)
	var desc:="未携带" if empty else "查看 %d 组" % int(_counts[i+1])
	var fs:=20
	var name0:=str(game._localize_hero_ids(str(_names[i+1]))) if not _names[i+1].is_empty() else ""
	if i==0 and not empty and name0!="":
		Potions.paint_icon(b,name0,Rect2(15.,17.,69.,69.),shade,-1,true)
	else:
		Gear.icon(b,ICONS[i],Rect2(15.,17.,69.,69.),shade)
	if empty:b.draw_rect(Rect2(13.,15.,73.,73.),Color(Art.INK,.61))
	Art.write(b,TITLES[i],Vector2(102.,45.),25,Color("8999ab") if empty else Art.PALE,125.,HORIZONTAL_ALIGNMENT_LEFT,true)
	if not empty and name0!="":
		var span:=Art.Semi.get_string_size(name0,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		if span<=148.:
			desc=name0
			fs=clampi(floori(2410./maxf(span,1.)),16,20)
	Art.write(b,desc,Vector2(102.,78.),fs,Color("8696a8") if empty else c,122.)

func _draw()->void:
	if not visible or _tips.is_empty():return
	var a:=_corner
	draw_rect(Rect2(Vector2.ZERO,size),Color(Art.INK,.74))
	Art.panel(self,Rect2(a,EXTENT),Art.GOLD)
	var portrait:=Rect2(a+Vector2(49.,44.),Vector2.ONE*262.)
	Frame._border(self,portrait.grow(5.),5.,Art.BRASS,2.)
	if _foe>=0:Index.paint(self,_foe,portrait,1.06)
	else:Art.portrait(self,_role,portrait,_look)
	var label:=str(Index.NAMES[_foe]) if _foe>=0 else "第 %d 回合" % _turn
	Art.middle(self,label,Rect2(a+Vector2(31.,317.),Vector2(296.,45.)),26,Art.GOLD)
	var headline:="中毒危急" if _danger else "自动迎战已暂停"
	if _grip>0:headline="中毒危急　·　被缠绕" if _danger else str(game._world._grasp.LABELS[_grip])+"　·　迎战暂停"
	Art.write(self,headline,a+Vector2(355.,88.),38 if _grip>0 else 40,Art.ROSE if _grip>0 else Art.PALE,437.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var info:="生命 %d / %d" % [_hp,_max]
	Art.write(self,info,a+Vector2(801.,86.),30,Art.ROSE,259.,HORIZONTAL_ALIGNMENT_RIGHT,true)
	var bar:=Rect2(a+Vector2(357.,113.),Vector2(700.,16.))
	Frame._metal(self,bar.grow(2.),6.,Art.BRASS,Color("462533"))
	draw_rect(bar,Color("201929"))
	var end:=Rect2(bar.position,Vector2(bar.size.x*_hp/float(_max),bar.size.y))
	Art.gradient(self,end,Color("ff9072"),Color("af2541"))
	var notch:=bar.get_center()
	draw_line(notch-Vector2.DOWN*12.,notch+Vector2.DOWN*12.,Art.GOLD,2.,true)
	var note:="生命不超过一半，无法自动迎战。" if _danger else "生命恢复到一半以上，就能再次自动迎战。"
	Art.write(self,note,a+Vector2(354.,171.),25,Art.MUTE,710.)
	var title:="视野中 %d 个敌人    ·    %d 个贴身" % [_seen,_near] if _seen>0 else "暂未发现敌人"
	Art.write(self,title,a+Vector2(354.,236.),27,Art.GOLD,708.,HORIZONTAL_ALIGNMENT_LEFT,true)
	for i in 2:
		Art.write(self,_tips[i],a+Vector2(354.,282.+i*40.),25,Art.ROSE if i==0 and (_danger or _grip>0) else Art.PALE,714.)
	Art.thread(self,a+Vector2(356.,353.),686.)
