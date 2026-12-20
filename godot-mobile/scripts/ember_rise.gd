extends Control
## DCSS attribute_increase() in player-stats.cc. The core owns the increase.
## Staging a card never queues a key. Only confirm() answers the live prompt.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Picture=preload("res://assets/ember/virtues.png")
const NAMES:=["力量","智力","敏捷"]
const FIELDS:=["str","int","dex"]
const CODES:=[83,73,68]
const FIRE:=[Color("ffb264"),Color("bbb5ff"),Color("7ef3d3")]
const INK:=[Color("291416"),Color("14142f"),Color("072327")]
const QUESTION_ZH:="提升(s)力量、(i)智力，还是(d)敏捷？"
const QUESTION_EN:="increase(s)trength,(i)ntelligence,or(d)exterity?"
const GAIN:="Your experience leads to an increase in your attributes!"
const EXTRA:="Your experience leads to a dramatic increase in your attributes!"
const MAX_STAT_VALUE:=125
var _base_rx:=RegEx.create_from_string("^(?:你的基础属性为：力量(-?[0-9]+)，智力(-?[0-9]+)，敏捷(-?[0-9]+)。|yourbaseattributesarestr(-?[0-9]+),int(-?[0-9]+),dex(-?[0-9]+)[.])$")
var _level_rx:=RegEx.create_from_string("(?:你已达到等级|youhavereachedlevel)([0-9]+)[!！]")
var game:Node
var cards:Array[Button]=[]
var commit:Button
var selected:=-1
var gain:=0
var _tier:=-1
var _base:Array[int]=[]
var _waiting:=false
var _locked:=false
var _ack:Dictionary={}
var _hints:Array=[]
var _center:=Vector2.ZERO
var _intro:Tween
var _mode:=0

func install(host:Node)->void:
	game=host
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for i in 3:
		var b:=Art.blank(self,NAMES[i],choose.bind(i))
		cards.append(b)
		b.draw.connect(_paint.bind(b,i))
	commit=Art.action(self,"确认提升",confirm,"",true,29)
	resized.connect(_layout)
	reset()
	_layout()

func _layout()->void:
	if not is_instance_valid(commit):return
	_center=(size*.5).round()
	var wide:=clampf(floorf((size.x-194.)/3.),398.,482.)
	for i in 3:
		var b:=cards[i]
		Art.pos(b,_center.x+(i-1)*(wide+31.)-wide*.5,_center.y-286.-(9. if i==selected else 0.),wide,552.)
		b.queue_redraw()
	Art.pos(commit,_center.x-203.,_center.y+310.,406.,88.)
	queue_redraw()

func reset()->void:
	_ack={}
	_mode=0
	_clear()

func _clear()->void:
	if _intro and _intro.is_valid():_intro.kill()
	hide()
	_waiting=false
	_locked=false
	_tier=-1
	selected=-1
	gain=0
	_base.clear()
	_hints.clear()

func mode_changed(mode:int)->void:
	var previous:=_mode
	_mode=mode
	if mode==7:
		_show_if_ready()
	elif previous==7 or mode not in [0,5]:
		_clear()
	elif mode==0 and previous==1:
		# Old message history during load cannot qualify a future question.
		_clear()

func observe(body:String,channel:int)->void:
	if channel not in [2,11] or not game._in_game or game._returning_to_lobby or game._is_dead:return
	var text:=body.strip_edges()
	var compact:=text.to_lower().replace(" ","").replace("　","")
	if channel==11:
		var hit:=_level_rx.search(compact)
		if hit:_tier=int(hit.get_string(1))
		if text==GAIN:gain=2
		elif text==EXTRA:gain=4
		return
	var found:=_base_rx.search(compact)
	if found:
		var offset:=1 if found.get_string(1)!="" else 4
		_base.clear()
		for i in 3:_base.append(int(found.get_string(i+offset)))
	elif compact in [QUESTION_ZH,QUESTION_EN]:
		_waiting=true
		_show_if_ready()

func _show_if_ready()->void:
	if not _waiting or _mode!=7 or _locked or visible:return
	if not game._in_game or game._returning_to_lobby or game._is_dead:return
	if game._scenic.visible:game._scenic.leave()
	game._turns.release_all()
	game._close_hud_popups()
	game._cam_touches.clear()
	game._prompt_bar.hide()
	if game._log_expanded:game._toggle_log_expand()
	_hints=_explain(game._p_state)
	selected=-1
	show()
	_refresh()
	modulate.a=1.
	if not game._world.reduced_motion:
		modulate.a=.14
		_intro=create_tween()
		_intro.tween_property(self,"modulate:a",1.,.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	game._trail.play("arrive")

static func _explain(p:Dictionary)->Array:
	var weapon:Dictionary=p.inv.get(str(int(p.weapon_index)),{})
	var skill:String=Gear.profile(weapon).skill
	var str_line:="增强斧、锤等武器的伤害"
	var dex_line:="增强刀剑和远程武器的伤害"
	if skill in ["SHORT_BLADES","LONG_BLADES","RANGED_WEAPONS"]:
		dex_line="增强手中%s的伤害" % Gear.Skills[skill]
	elif skill in Gear.Skills:
		str_line="增强手中%s的伤害" % Gear.Skills[skill]
	var spell:="有助于降低施法难度"
	if not p.haoke_spells.is_empty():spell="减少施法失败的机会"
	return [[str_line,"减轻重甲对闪避的影响"],["增强法术威力",spell],[dex_line,"有助于闪避和持盾格挡"]]

func _refresh()->void:
	commit.disabled=selected<0 or _locked
	commit.text="确认提升"+NAMES[selected] if selected>=0 else "请先选择一项"
	if _locked:commit.text="正在提升"+NAMES[selected]
	commit.queue_redraw()
	_layout()

func choose(which:int)->void:
	if _locked or not visible or which not in [0,1,2] or _mode!=7:return
	if selected!=which:game._world.play_ui_click()
	selected=which
	_refresh()

func back()->void:
	if not visible or _locked:return
	selected=-1
	_refresh()

func key(event:InputEventKey)->void:
	if not event.pressed or event.echo or event.ctrl_pressed or event.alt_pressed:return
	match event.keycode:
		KEY_ESCAPE,KEY_BACKSPACE:back()
		KEY_LEFT:choose(2 if selected<=0 else selected-1)
		KEY_RIGHT,KEY_TAB:choose((selected+1)%3)
		KEY_S,KEY_1:choose(0)
		KEY_I,KEY_2:choose(1)
		KEY_D,KEY_3:choose(2)
		KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:confirm()

func confirm()->void:
	if _locked or not visible or selected<0 or not _waiting or _mode!=7 or game._input_mode!=7:return
	if not game._in_game or game._is_dead or game._returning_to_lobby or not game._client.is_core_connected():return
	_locked=true
	var p:Dictionary=game._p_state
	_ack={"index":selected,"name":p.name,"turn":int(p.turn),"before":p.get(FIELDS[selected]),"xl":int(p.xl)}
	_refresh()
	game._client.send_key(CODES[selected])

func on_player(p:Dictionary,m:Dictionary)->void:
	if visible and not _locked and (m.has("str") or m.has("dex") or m.has("int")):_layout()
	if _ack.is_empty():return
	if p.name!=_ack.name or int(p.turn)>int(_ack.turn)+1:
		_ack={}
		return
	var i:=int(_ack.index)
	if m.has(FIELDS[i]) and _ack.before!=null and int(p[FIELDS[i]])>int(_ack.before):
		var msg:="%s %d → %d" % [NAMES[i],int(_ack.before),int(p[FIELDS[i]])]
		game._journal.growth(msg,int(p.turn))
		_ack={}
	elif int(p.xl)>int(_ack.xl):_ack={}

func _draw()->void:
	if cards.size()!=3:return
	var c:=_center
	Art.gradient(self,Rect2(Vector2.ZERO,size),Color("030a16ea"),Color("060811f9"))
	var tier:="升至 %d 级" % _tier if _tier>0 else "升级"
	var title:=tier+"    ·    提升属性"
	Art.middle(self,title,Rect2(c.x-408.,c.y-429.,816.,68.),45,Art.PALE)
	var half:=Art.Bold.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,45).x*.5
	for d in [-1.,1.]:
		var s:=c+Vector2(d*(half+42.),-393.)
		Frame._star(self,s,8.,14.,Art.GOLD)
		Frame._star(self,s,4.,8.,Art.NIGHT)
		Frame._star(self,s+Vector2(d*21.,0),3.,5.,Art.GOLD)
		Art.gradient(self,Rect2(s.x+24. if d>0 else s.x-230.,s.y-1.,206.,2.),Art.GOLD if d>0 else Color(Art.GOLD,0.),Color(Art.GOLD,0.) if d>0 else Art.GOLD,true)
	var note:="选择一项，基础值增加 %d 点" % gain if gain>0 else "选择一项属性提升"
	Art.middle(self,note,Rect2(c.x-390.,c.y-364.,780.,48.),25,Art.GOLD,false)
	for i in 3:
		var r:=cards[i].get_rect()
		var ink:Color=FIRE[i]
		var a:=.25 if selected==i else .085
		for side in [-1.,1.]:
			var center:=Vector2(r.get_center().x,r.end.y if side>0. else r.position.y)
			var normal:Vector2=Vector2.DOWN*side
			var x:=Vector2.RIGHT*r.size.x*.5
			var f:=Color(ink,0.)
			for k in [-1.,1.]:
				draw_polygon(PackedVector2Array([center,center+k*x,center+k*x*1.1+normal*61.,center+normal*80.]),
					PackedColorArray([Color(ink,a),f,f,f]))
		if selected==i:
			var end:=Vector2(r.get_center().x,r.end.y+6.)
			Frame._star(self,end,14.,21.,Art.INK)
			Frame._star(self,end,10.,17.,Art.GOLD)
			Frame._star(self,end,5.,10.,ink.darkened(.54))

func _paint(b:Button,i:int)->void:
	if _hints.size()!=3 or b.size.x<110.:return
	var r:=Rect2(Vector2.ZERO,b.size)
	var c:Color=FIRE[i]
	var chosen:=selected==i
	var shine:=Art.PALE if chosen else (Art.GOLD if b.is_hovered() else c)
	var tone:Color=INK[i]
	if chosen:
		for j in [12.,8.,5.]:Frame._border(b,r.grow(j),18.+j,Color(c,.12),5.)
	Frame._metal(b,r.grow(2.),20.,Art.INK,Art.INK)
	Frame._metal(b,r,18.,shine,Art.GOLD if chosen else c.darkened(.36))
	Frame._metal(b,r.grow(-3.),16.,tone.lightened(.11),Art.INK)
	var f:=r.grow(-10.)
	var h:=minf(f.size.x,427.)
	var p:=Picture.get_size()
	var img:=Rect2(f.position,Vector2(f.size.x,h))
	var crop:=Vector2(p.x/3.-8.,(p.x/3.-8.)*h/f.size.x)
	var at:=Vector2((i+.5)*p.x/3.,p.y*.5)-crop*.5
	var lit:=1.06 if chosen or b.button_pressed else (.8 if selected>=0 else 1.)
	b.draw_texture_rect_region(Picture,img,Rect2(at,crop),Color(lit,lit,lit))
	var seam:=f.position.y+h*.59
	Art.gradient(b,Rect2(f.position.x,seam,f.size.x,img.end.y-seam),Color(tone,0.),tone)
	Art.gradient(b,Rect2(f.position.x,img.end.y,f.size.x,f.end.y-img.end.y),tone,Art.INK)
	Frame._border(b,f,4.,Color(shine,.66 if chosen else .35),1.4)
	for side in [-1.,1.]:
		var a:=Vector2(f.get_center().x+side*(f.size.x*.5-9.),f.position.y+10.)
		Frame._star(b,a,7.,12.,Art.INK)
		Frame._star(b,a,4.5,8.,shine)
		b.draw_line(a-Vector2(side*8.,0.),a-Vector2(side*47.,0.),Color(shine,.71),1.4,true)
		b.draw_line(a+Vector2.DOWN*12.,a+Vector2.DOWN*47.,Color(shine,.71),1.4,true)
	if chosen:
		var seal:=Rect2(f.end.x-128.,f.position.y+21.,110.,49.)
		Frame._metal(b,seal.grow(2.),9.,Art.INK,Art.INK)
		Frame._metal(b,seal,8.,Art.PALE,Art.GOLD)
		Art.middle(b,"已选择",seal,23,Art.INK,true,false)
	var cur:Variant=game._p_state.get(FIELDS[i])
	var has_base:=_base.size()==3
	var row:=Rect2(18.,f.end.y-210.,r.size.x-36.,62.)
	Art.middle(b,NAMES[i],row,47,Art.PALE)
	var value:Variant=_base[i] if has_base else cur
	var numbers:="提升" if value==null else ("基础 " if has_base else "")+str(int(value))
	if value!=null and gain>0:numbers+="   →   "+str(mini(MAX_STAT_VALUE,int(value)+gain))
	elif gain>0:numbers+="   +"+str(gain)
	if has_base and cur!=null and int(value)!=int(cur):numbers+="    （当前 %d）"%int(cur)
	row.position.y+=59.
	row.size.y=45.
	Art.middle(b,numbers,row,25 if has_base else 32,c)
	var y:=row.end.y+9.
	for d in [-1.,1.]:
		var off:=21.
		var pt:=Vector2(row.get_center().x+d*off,y)
		b.draw_line(pt,Vector2(row.get_center().x+d*row.size.x*.38,y),Color(c,.45),1.3,true)
	Frame._star(b,Vector2(row.get_center().x,y),6.,8.,c)
	row.position.y=y+14.
	row.size.y=35.
	Art.middle(b,_hints[i][0],row,26,Art.STRAW)
	row.position.y+=37.
	Art.middle(b,_hints[i][1],row,25,Color("dce7f1"),false)
