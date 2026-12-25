extends Control
## HUD ribbon. Encounters never get obscured by pickup prompts. The only
## interactive ribbon opens the exact inventory row and cannot equip anything.
const Art=preload("res://scripts/ember_art.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Potions=preload("res://scripts/ember_potions.gd")
const MapKey=preload("res://scripts/atlas_key.gd")
const Sigils=preload("res://scripts/ember_sigils.gd")
const Index=preload("res://scripts/ember_bestiary.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Bells:={
	"arrive":preload("res://assets/ember/foley/arrival.wav"),
	"find":preload("res://assets/ember/foley/new.wav"),
	"wear":preload("res://assets/ember/foley/equip.wav"),
	"level":preload("res://assets/ember/foley/level.wav"),
	"learn":preload("res://assets/ember/foley/level.wav"),
	"rematch":preload("res://assets/ember/foley/level.wav"),
	"farewell":preload("res://assets/ember/foley/farewell.wav"),
	"won":preload("res://assets/ember/foley/win.wav")
}
const Wake=preload("res://scripts/ember_wake.gd")
var _wake:Wake
var game:Node
var button:Button
var _time:=0.
var _age:=0.
var _kind:=""
var _caption:=""
var _detail:=""
var _gear:Dictionary={}
var _preview:Dictionary={}
var _spark:=false
const ENCHANT:=Gear.GLEAM
var _birth_turn:=0
var _at:=""
var _redraw:=0.
var _armed:=false
var _sound_due:=false
var _until:=0
var _last_spoken:=0
var _width:=554.
var _height:=90.
var _generation:=0
var _press:=-1
var _profile:=false

func install(controller:Node)->void:
	game=controller
	mouse_filter=MOUSE_FILTER_IGNORE
	name="TravelNote"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button=Art.blank(self,"",_open)
	button.button_down.connect(_remember)
	button.draw.connect(_draw_note)
	resized.connect(_layout)
	if is_instance_valid(game._status_crest):
		game._status_crest.get_parent().item_rect_changed.connect(_follow_crest)
	reset()

func _follow_crest()->void:
	if _time>0. and _kind in ["encounter","fizzle"]:_layout()

func _layout()->void:
	if not is_instance_valid(button):return
	_width=minf(625.,size.x-1050.)
	if _width<420.:_width=420.
	_height=59. if _kind in ["encounter","fizzle","learn"] else 94.
	if _kind=="fizzle" and _gear.get("blocked",false):_height=87.
	if _profile:_height=98.
	var y:=91. if _kind in ["arrive","encounter","fizzle","learn"] or game._turns.plate.visible else 24.
	if _kind in ["encounter","fizzle"] and game._target_info_panel.visible:y=maxf(y,game._target_info_panel.get_rect().end.y+9.)
	if _kind in ["encounter","fizzle"] and is_instance_valid(game._status_crest):
		# Reserve the top centre for the newly sighted creature and its intent.
		# Dock the hint with the player's status, away from the camera's pan.
		var crest:Rect2=game._status_crest.get_parent().get_global_rect()
		if crest.size.x>=420.:
			_width=maxf(crest.size.x,minf(_width,568.))
			Art.pos(button,crest.position.x,crest.end.y+10.,_width,_height)
			return
	Art.pos(button,(size.x-_width)*.5+21.,y,_width,_height)

func reset()->void:
	_generation+=1
	_profile=false
	_press=-1
	if is_instance_valid(_wake):_wake.clear()
	_find_box=Rect2()
	_find_name=""
	_time=0.
	button.hide()
	_kind=""
	_gear={}
	_preview={}
	_spark=false
	_armed=false
	_sound_due=false
	_last_spoken=0
	_until=0

func place_changed()->void:
	var now:=str(game._p_state.branch_code)+"/"+str(int(game._p_state.depth))
	if _at!=now:
		reset()
		_at=now

func _remember()->void:
	_press=_generation if _armed and button.visible else -1

func _valid_enemy()->bool:
	var w:Node=game._world
	var id:=int(_gear.get("actor",0))
	if id<=0 or not w._monsters.has(id):return false
	var md:Dictionary=w._monsters[id]
	if not Index.hostile_in_view(w,id,md):return false
	return Index.foe_id(str(md.zh))==int(_gear.enemy)

func _open()->void:
	if _press!=_generation or not button.visible:return
	_press=-1
	if _kind=="atlas":
		if _armed and _allowed():game._atlas.present()
		return
	if _profile:
		if not _armed or not _allowed() or not _valid_enemy():return
		if game._read_actor(int(_gear.actor)):
			_armed=false
			_time=0.
			button.hide()
		return
	if _kind!="find" or _gear.is_empty() or not _armed or not _allowed():return
	var ident:=str(_gear.get("item_id",""))
	if ident=="" or not Gear.gear_set(game._p_state.inv).has(ident):return
	_armed=false
	_time=0.
	button.hide()
	game._pack.focus_found(ident)

func play(k:String)->void:
	if not Bells.has(k):return
	var now:=Time.get_ticks_msec()
	if k not in ["farewell","won"] and _last_spoken>0 and now-_last_spoken<620:return
	_last_spoken=now
	game._world._play_sfx(Bells[k],-9. if k in ["farewell","won"] else -11.)

func notice(kind:String,caption:String,body:String,item:Dictionary={})->void:
	if not game._journal.active():return
	if _time>0 and _kind=="find" and kind not in ["find","wear","fizzle","learn"]:return
	if _time>0 and _kind in ["wear","level","floor","rematch","learn"] and kind in ["victory","arrive"]:return
	if _time>0 and _kind=="rematch" and kind=="level":return
	_generation+=1
	_press=-1
	_kind=kind
	_gear=item
	_profile=kind=="encounter" and int(item.get("actor",0))>0 and int(item.get("enemy",-1))>=0
	_preview=Gear.quick_view(item,game._p_state) if kind=="find" else {}
	_spark=kind in ["find","wear"] and Gear.lustre(item)
	_caption=caption
	_detail=body
	_birth_turn=int(game._p_state.turn)
	_time=5.7 if kind=="find" else (3.75 if kind in ["arrive","encounter","rematch"] else 2.96)
	if kind=="fizzle":_time=2.38
	if kind=="atlas":_time=7.2
	_age=0.
	_armed=false
	_sound_due=true
	_until=Time.get_ticks_msec()+(3060 if kind=="fizzle" else 11000)
	# Keep a fading press on the same ribbon. Replacements cannot inherit it.
	button.mouse_filter=Control.MOUSE_FILTER_STOP if kind in ["find","atlas"] or _profile else Control.MOUSE_FILTER_IGNORE
	button.hide()
	_layout()
	button.queue_redraw()

func _hud_open()->bool:
	if is_instance_valid(game._atlas) and game._atlas.visible:return false
	var t:Node=game._turns
	if not game._in_game or game._returning_to_lobby or game._is_dead or not game._play_hud.visible:return false
	if (is_instance_valid(game._risk) and game._risk.visible) or (is_instance_valid(game._rise) and game._rise.visible):return false
	if t.mode!=1 or t.forced or t.adjusting() or t.supplement.visible or t.guide.visible:return false
	if game._menu_overlay.visible or game._sys_menu_panel.visible or game._prompt_bar.visible or game._danger_banner.visible or game._log_expanded:return false
	return true

func _allowed()->bool:
	if not _hud_open():return false
	if _kind in ["arrive","encounter","learn"] and is_instance_valid(game._lessons) and game._lessons.visible:return false
	var t:Node=game._turns
	if _kind=="atlas":return not t.nearby and not t.issued and t.open() and not game._target_info_panel.visible
	if _kind=="fizzle":return not t.issued
	if _kind=="encounter" and not _gear.get("rematch",false) and game._world._fury.active():return false
	if t.nearby:return _kind=="encounter" and float(game._p_state.hp)>.55*float(game._p_state.hp_max)
	return _kind!="encounter" and not game._target_info_panel.visible

func revisit()->void:
	var run:Dictionary=game._journal.run
	if not run.has("echo") or run.echo.seen or int(run.get("rematch_turn",-1))>=0:return
	if not game._in_game or game._p_state.branch_code!="D" or run.echo.at!="D"+str(int(game._p_state.depth)):return
	var at:=Vector2i(int(run.echo.x),int(run.echo.y))
	if game._world._dcss_grid.distance_squared_to(at)>5 or not Wake.eligible(game._world.cells.get(at,{})):return
	if not is_instance_valid(_wake):
		_wake=Wake.new()
		game._world.add_child(_wake)
	_wake.arm(at)

func _process(dt:float)->void:
	if is_instance_valid(_wake) and _wake.observing():_wake.tick(game,dt)
	if _time<=0.:
		if button.visible:button.hide()
		return
	var advanced:=int(game._p_state.turn)-_birth_turn
	if Time.get_ticks_msec()>_until or (_kind in ["fizzle","atlas"] and advanced!=0) or (_kind in ["arrive","encounter","learn"] and advanced>1) or (_kind in ["find","rematch"] and advanced>6) or (advanced>2 and _kind in ["level","wear","victory","floor"]):
		_time=0.
		button.hide()
		return
	if _profile and not _valid_enemy():
		_time=0.
		_armed=false
		_press=-1
		button.hide()
		return
	if not _allowed():
		_press=-1
		_armed=false
		button.hide()
		return
	var clear_header:bool=_kind in ["arrive","encounter","fizzle","learn"] or game._turns.plate.visible
	if not button.visible or clear_header!=(button.position.y>60.):
		button.show()
		_layout()
	if _sound_due:
		play(_kind)
		if _kind in ["wear","level","rematch"] and advanced<=1 and not game._turns.nearby:
			game._world._clash.award(_kind,str(_gear.get("slot","")))
		_sound_due=false
	_time-=dt
	_age+=dt
	var quiet:bool=game._world.reduced_motion
	button.modulate.a=1. if quiet else minf(smoothstep(0.,.19,_age),smoothstep(.0,.41,_time))
	if _kind in ["find","atlas"] or _profile:
		_armed=_age>.17 and _time>.27
		if _profile or _kind=="atlas":return
		if not quiet and _age<1.28:
			_redraw+=dt
			if _redraw>.033:
				_redraw=0.
				button.queue_redraw()

func _draw_note()->void:
	var o:=button
	var r:=Rect2(Vector2.ZERO,o.size).grow(-1.)
	if r.size.x<340.:return
	var c:=Art.GOLD if _kind in ["find","victory","level","rematch"] or _gear.get("rematch",false) else Art.JADE
	if _gear.has("blocked"):c=Color("ffae6b")
	elif _kind in ["fizzle","learn"]:c=Sigils.TINT[int(_gear.sigil)]
	if _spark:c=ENCHANT
	var center:=r.get_center()
	Frame._metal(o,r,12.,Color(c,.94),Color(Art.BRASS,.77))
	Frame._metal(o,r.grow(-1.7),10.,Color("152840f7"),Color("050d19f8"))
	Frame._border(o,r.grow(-5.),8.,Color(c,.26))
	if _kind=="atlas":
		MapKey.badge(o,Vector2(50,center.y),"stairs_down" if _gear.down else "hero",23.)
		Art.write(o,_caption,Vector2(95,39),25,c,r.size.x-140.,HORIZONTAL_ALIGNMENT_LEFT,true)
		Art.write(o,_detail,Vector2(95,72),20,Art.PALE,r.size.x-135.)
		var p:=Vector2(r.end.x-28.,center.y)
		o.draw_polyline(PackedVector2Array([p+Vector2(-7,-10),p,p+Vector2(-7,10)]),c,3.,true)
		return
	var enemy:=int(_gear.get("enemy",-1))
	if _kind=="fizzle" and _gear.has("blocked"):
		Art.gradient(o,r.grow(-6.),Color("b13c204d"),Color("4d0e0600"),true)
		Art.Icons.new(o).draw_symbol("reticle",Vector2(49.,center.y),56.,c)
		o.draw_line(Vector2(29.,center.y+20.),Vector2(69.,center.y-20.),Art.INK,7.,true)
		o.draw_line(Vector2(29.,center.y+20.),Vector2(69.,center.y-20.),Art.PALE,3.9,true)
		Art.write(o,_detail,Vector2(94.,37.),27,c,r.size.x-112.,HORIZONTAL_ALIGNMENT_LEFT,true)
		Art.write(o,"试着侧移一格，或换个目标",Vector2(95.,69.),22,Art.PALE,r.size.x-112.)
		return
	if _kind in ["learn","fizzle"]:
		var n:=int(_gear.sigil)
		var mark:=Rect2(12.,8.,43.,43.)
		o.draw_texture_rect_region(Sigils.picture(n),mark,Sigils.region(n))
		o.draw_rect(mark,c,false,1.4)
		Art.middle(o,_detail,Rect2(60.,2.,r.size.x-77.,r.size.y),20,Art.PALE)
		return
	if _kind=="encounter":
		if _profile:
			var portrait:=Rect2(12.,12.,74.,74.)
			Index.paint(o,enemy,portrait,1.03)
			o.draw_rect(portrait.grow(1.),c,false,1.6)
			var title:=_caption if _gear.get("rematch",false) else "初遇   "+str(Index.NAMES[enemy])
			Art.write(o,title,Vector2(102.,39.),25,c,r.size.x-268.,HORIZONTAL_ALIGNMENT_LEFT,true)
			var detail:=Rect2(r.size.x-150.,10.,135.,38.)
			Frame._metal(o,detail,7.,Color(c,.23 if button.button_pressed else .13),Color(Art.INK,.39))
			Frame._border(o,detail,7.,Color(c,.63),1.2)
			Art.middle(o,"查看招式  ›",detail,21,Art.PALE)
			Art.write(o,_detail,Vector2(103.,75.),20,Art.PALE,r.size.x-116.)
			return
		var room:=Rect2(36.,2.,r.size.x-68.,r.size.y)
		if enemy>=0:
			var medallion:=Rect2(12.,8.,43.,43.)
			Index.paint(o,enemy,medallion,1.07)
			o.draw_rect(medallion,c,false,1.2)
			room=Rect2(65.,2.,r.size.x-81.,r.size.y)
		else:Frame._star(o,Vector2(22.,center.y),4.,7.,c)
		var text:=_caption+"   ·   "+_detail if _gear.get("rematch",false) else _detail
		Art.middle(o,text,room,20,c if _gear.get("rematch",false) else Art.PALE)
		return
	if _kind in ["find","wear"]:
		Gear.icon(o,int(_gear.get("icon",-1)),Rect2(14.,13.,68.,68.),c)
	elif enemy>=0:
		Index.paint(o,enemy,Rect2(14.,13.,68.,68.),1.04)
		o.draw_rect(Rect2(14.,13.,68.,68.),c,false,1.6)
	elif _kind=="arrive":
		Art.portrait(o,int(game._journal.run.role),Rect2(14.,13.,68.,68.),game._world._hero_species_key)
		o.draw_rect(Rect2(14.,13.,68.,68.),c,false,1.6)
	elif _kind=="level":
		var crest_pos:=Vector2(50.,center.y)
		o.draw_circle(crest_pos,33.,Art.INK)
		o.draw_arc(crest_pos,30.,.0,TAU,38,c,2.1,true)
		for sign0 in [-1.,1.]:
			var v:=Vector2(sign0,0.)
			o.draw_line(crest_pos+v*11.+Vector2.DOWN*4.,crest_pos+Vector2.UP*6.,c,3.8,true)
			o.draw_line(crest_pos+v*14.+Vector2.DOWN*15.,crest_pos+Vector2.DOWN*3.,Art.JADE,3.6,true)
		Frame._star(o,crest_pos+Vector2.UP*15.,4.4,7.3,Art.PALE)
	else:
		Art.Icons.new(o).draw_symbol("sword" if _kind=="victory" else ("down" if _kind=="floor" else "compass"),Vector2(50.,center.y),49.,c)
	if _kind=="find":
		_paint_find(o,r,c)
	else:
		var width:=r.size.x-123.
		Art.write(o,_caption,Vector2(102,39),24,c,width,HORIZONTAL_ALIGNMENT_LEFT,true)
		Art.write(o,_detail,Vector2(102,72),19,Art.PALE,width)
		Frame._star(o,Vector2(r.end.x-18.,center.y),4.,7.,c)
	if _kind=="find" and not game._world.reduced_motion and _age<=1.2:
		var mul:=sin(PI*clampf(_age/1.2,0.,1.))
		for i in 10:
			var n:=Vector2.from_angle(i*TAU/10.+.13)
			var pos:=Vector2(48.,47.)+n*(31.+_age*16.)
			Frame._star(o,pos,2.6*mul,5.*mul,Color(c,mul))

func _paint_find(o:Control,r:Rect2,c:Color)->void:
	var x:=95.
	var width:=r.end.x-x-94.
	var press:=Rect2(r.end.x-85.,14.,71.,66.)
	if _spark:
		Art.Brush.glow(o,Vector2(48.,46.),54.,Color(c,.18))
		if not game._world.reduced_motion and _age<=1.2:
			var f:=sin(PI*(_age/1.2))
			var edge:=r.position.x+(_age/1.2)*(r.size.x-5.)
			Art.Brush.glow(o,Vector2(edge,4.),21.,Color(c,.6*f))
			Frame._star(o,Vector2(edge,4.),6.*f,13.*f,Color(c,f))
	Frame._metal(o,press,8.,Color(c,.72),Color(c,.27))
	Frame._metal(o,press.grow(-1.5),7.,Color("234053"),Color("0b192c"))
	var vs:=str(_preview.get("vs",""))
	Art.middle(o,"对比" if vs!="" else "详情",press,22,c)
	var cap:=_caption
	var dual:=_caption+"   比   "+vs
	if vs!="" and Art.Bold.get_string_size(dual,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x<=width:
		cap=dual
	Art.write(o,cap,Vector2(x,38),22,c,width,HORIZONTAL_ALIGNMENT_LEFT,true)
	var bits:Array=_preview.get("picks",[])
	if bits.is_empty():
		var note:=str(_preview.get("note",""))
		Art.write(o,_detail if note=="" else note,Vector2(x,72),19,Art.PALE,width)
		return
	var size0:=20
	var space:=18.
	if bits.size()==2:
		while size0>16 and Art.Semi.get_string_size(str(bits[0][0])+str(bits[1][0]),HORIZONTAL_ALIGNMENT_LEFT,-1,size0).x+space>width:size0-=1
	for line:Array in bits:
		var col:=Art.JADE if line[1]>0 else (Art.ROSE if line[1]<0 else Art.PALE)
		var length:=ceilf(Art.Semi.get_string_size(line[0],HORIZONTAL_ALIGNMENT_LEFT,-1,size0).x)
		Art.write(o,line[0],Vector2(x,72),size0,col,minf(length+2.,width))
		x+=length+space
		width-=length+space

func gains(before:Dictionary,inv:Dictionary)->void:
	var changes:=Gear.gained(before,inv)
	if changes.is_empty():return
	var found:Dictionary=changes.back()
	for gear:Dictionary in changes:
		if Gear.lustre(gear):found=gear
	for gear:Dictionary in changes:
		if not is_same(found,gear):game._journal.note_gear(gear,true)
	game._journal.note_gear(found,true)
	game._journal.note_loot(found,changes.size())
	var title:=str(game._localize_hero_ids(found.name))
	var id:=str(found.item_id)
	var extra:=" 等 %d 件" % changes.size() if changes.size()>1 else ""
	game._pack._picked_id=id
	var sub:="查看说明与可用操作"
	if found.slot=="RING":sub="戒指  ·  查看已有属性"
	elif found.slot=="AMULET":sub="护符  ·  查看已有属性"
	notice("find","新入手   "+title+extra,sub,found)

func learned(before:Array,after:Array)->void:
	# Read-only feedback. No memorisation is inferred from seeing a prompt.
	if after.size()!=before.size()+1:return
	var names:={}
	for sp in before:
		if not Sigils.valid(sp):return
		names[sp.en]=true
	var fresh:=-1
	for sp in after:
		if not Sigils.valid(sp):return
		if names.erase(sp.en):continue
		if fresh>=0:return
		fresh=Sigils.EN.find(sp.en)
		if fresh<0:return
	if fresh>=0 and names.is_empty():
		notice("learn","","学会了"+Sigils.ZH[fresh]+"   ·   可在「施法」中固定",{"sigil":fresh})

func atlas_seen()->void:
	if _kind=="atlas":
		_generation+=1
		_press=-1
		_time=0.
		_armed=false
		button.hide()

func read_message(body:String)->void:
	var done:=body in ["本层已探索完毕。","探索完成。","Done exploring."]
	var partial:=body in ["部分区域尚无法到达，自动探索暂停。","已部分探索，有区域暂时无法到达。"] or body.begins_with("Partly explored,")
	if game._in_game and (done or partial):
		var chart=game._world.chart
		chart.sync(game._world)
		var count:int=chart.sites.get("stairs_down",[]).size()
		var caption:=MapKey.say("本层探索完成","Exploration complete") if done else MapKey.say("仍有区域无法到达","Some areas unreachable")
		var detail:=MapKey.say("点此查看楼层地图","Tap to open the map")
		if count>0:detail=MapKey.say("已发现 %d 处下行楼梯，点此定位","Tap to locate stairs down (%d)")%count
		notice("atlas",caption,detail,{"down":count>0})
		return
	if "挡在你和" in body and body.ends_with("之间。"):
		var what:=body.get_slice("挡在你和",0)
		if what.length()>6:what="障碍物"
		notice("fizzle","",what+"挡住了射线",{"blocked":true})
		return
	if body=="没有足够的空间来召唤狐火！":
		notice("fizzle","","狐火没能出现   ·   身边需要空位",{"sigil":0})
		return
	var expected:Dictionary=game._pack._expected
	if expected.is_empty() or not game._journal.active():return
	var p:Dictionary=game._p_state
	if expected.actor!=p.name or Time.get_ticks_msec()-int(expected.since)>12000 or int(p.turn)>int(expected.turn)+25:
		game._pack._expected={}
		return
	var item:Dictionary=expected.item
	var id:=int(p.weapon_index)
	var matched:=false
	if item.slot=="WEAPON":
		var held:Dictionary=p.inv.get(str(id),{})
		matched=not held.is_empty() and Gear.fingerprint(held)==item.item_id and int(held.get("letter",-1))==item.key and Gear.worn(body)
	else:
		var success:=body.begins_with("你完成了穿戴") or "You finish putting on" in body or Gear.worn(body)
		matched=success and (str(item.name) in body or body.begins_with(String.chr(item.key)+" - "))
	if not matched:return
	game._pack._expected={}
	game._pack._picked_id=""
	var parts:=PackedStringArray()
	for pair in [["护甲","ac"],["闪避","ev"],["格挡","sh"]]:
		var key:String=pair[1]
		var diff:=int(p[key])-int(expected[key])
		if diff!=0:parts.append(pair[0]+" "+Gear.signed_number(diff))
	var sub:="    ".join(parts)
	if sub=="":
		sub=Gear.Skills.get(item.skill,Gear.Slots.get(item.slot,"装备"))+"  ·  "+("远程射击" if int(p.haoke_weapon_ranged)>0 else ("隔格突刺" if int(p.haoke_weapon_reach)>1 else "近身攻击")) if item.slot=="WEAPON" else "装备已生效"
	notice("wear","已换上   "+str(game._localize_hero_ids(item.name)),sub,item)
	game._journal.note_gear(item,false)

# A label redirects precisely one ordinary floor tap. Revalidate after every
# camera / mode / core change so a stale label cannot turn into a walk.
const Labels=preload("res://scripts/threat_labels.gd")
var _find_box:=Rect2()
var _find_cell:=Vector2i.ZERO
var _find_name:=""
var _find_title:=""
var _find_icon:=-1
var _find_col:=-1
var _find_bright:=false
var _find_turn:=0

func may_point()->bool:
	if not game or not game._world or game._world._item_nodes.is_empty():return false
	var t:Node=game._turns
	return not t.nearby and not t.issued and not t.has_cursor() and not game._world.is_first_person() and not game._scenic.visible and not game._target_info_panel.visible and _hud_open()

func resolve_touch(pos:Vector2,fallback:Vector2i)->Vector2i:
	if not _find_box.has_area() or not _find_box.has_point(pos):return fallback
	var w:Node=game._world
	var stay:Vector2i=w._dcss_grid
	if not may_point() or _find_turn!=int(game._p_state.turn):return stay
	var delta:=_find_cell-stay
	if maxi(absi(delta.x),absi(delta.y))>3:return stay
	var c:Dictionary=w.cells.get(_find_cell,{})
	var top:Variant=c.get("hi")
	if int(c.get("hv",0))!=2 or top is not Dictionary or str(top.get("n",""))!=_find_name:return stay
	if w._cloud_nodes.has(_find_cell) or str(c.get("hf",""))=="trap" or w.get_live_monster_id_at_grid(_find_cell)!=0:return stay
	return _find_cell

func draw_find(o:Control,reserved:Array[Rect2],candidate:Variant)->void:
	_find_box=Rect2()
	if candidate==null or candidate.is_empty():return
	var desc:Dictionary=candidate.item
	var raw:=str(desc.get("n",""))
	if raw.is_empty():return
	if raw!=_find_name:
		_find_name=raw
		_find_title=game._localize_hero_ids(Gear.name_only(raw))
		if int(desc.get("c",-1))==1 and (_find_title=="石化" or _find_title.ends_with(" 石化")):_find_title=_find_title.trim_suffix("石化")+"石子"
		_find_icon=Gear.by_text(_find_title)
		_find_col=int(desc.get("col",-1))
		if _find_title.length()>10:_find_title=_find_title.left(9)+"…"
	_find_bright=bool(desc.get("id",false)) and Gear.sheen(int(desc.get("c",-1)),raw)>0.
	_find_turn=int(game._p_state.turn)
	_find_cell=candidate.grid
	var tip:Vector2=candidate.pin
	var height:=52.
	var tw:=Art.Semi.get_string_size(_find_title,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x
	var width:=maxf(125.,tw+77.)
	var side:=1. if tip.x>o.size.x*.5 else -1.
	var rim:=ENCHANT if _find_bright else Art.GOLD
	var okay:=Rect2(Vector2(18.,24.),o.size-Vector2(36.,45.))
	var tag:=Rect2()
	var avoid:Rect2=button.get_global_rect().grow(5.) if button.visible else Rect2()
	for dir:Vector2 in [Vector2(side,-.83),Vector2(0.,-1.28),Vector2(side,.38),Vector2(-side,-.9),Vector2(0.,1.1)]:
		var center:=tip+dir*Vector2(width*.5+30.,53.)
		var box:=Rect2((center-Vector2(width,height)*.5).round(),Vector2(width,height))
		if not okay.encloses(box) or avoid.intersects(box):continue
		var fits:=true
		for r:Rect2 in reserved:
			if box.grow(5.).intersects(r):
				fits=false
				break
		if fits:
			tag=box
			break
	if not tag.has_area():return
	reserved.append(tag.grow(5.))
	_find_box=tag.grow(3.)
	Labels.mark(o,tip,tag,rim,false)
	var a:=1. if game._world.reduced_motion else .78+.21*sin(Time.get_ticks_msec()*.004)
	if _find_bright:
		Art.Brush.glow(o,tip,32.,Color(rim,.43*a))
		Frame._star(o,tip,7.*a,15.*a,Color(rim,.97))
	Frame._star(o,tip,4.8*a,9.*a,Color.WHITE if _find_bright else Color("ffeba0"))
	Frame._metal(o,tag,10.,Color("19283def"),Color("070e1afa"))
	Frame._border(o,tag,10.,Color(rim,.86),1.55)
	var pos:=tag.position
	if not Potions.paint_icon(o,_find_title,Rect2(pos+Vector2(7.,6.),Vector2(40.,40.)),rim,_find_col,_find_icon==30):
		Gear.icon(o,_find_icon,Rect2(pos+Vector2(7.,6.),Vector2(40.,40.)),rim)
	Art.write(o,_find_title,pos+Vector2(55.,34.),21,Art.PALE,width-64.)
