extends Control
const Art=preload("res://scripts/vault_gallery.gd")
const PIGMENT:=[Color("f5d291"),Color("ffe093"),Color("89f2ae"),Color("ffa069"),
	Color("c2b4ff"),Color("76e3ff"),Color("ffd46e"),
	Color("ff8642"),Color("78d8ff"),Color("7df056"),Color("c98cff")]
var _game:Node
var _last:=-1
var _label:=""
var _region:=0
var _age:=.0
var _since:=.0
var _candidate:=-1
var _seen:Dictionary={}
var _on:=false
var _rest:=.0

func attach(host:Node)->void:
	_game=host
	name="RealmDiscovery"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_CENTER_TOP)
	offset_left=-163.
	offset_right=163.
	offset_top=19.
	offset_bottom=83.
	hide()

func reset()->void:
	hide()
	_on=false
	_last=-1
	_seen.clear()
	_rest=0.
	_since=.0
	_candidate=-1
	_game._log_panel.modulate.a=1.
	_game._minimap_panel.modulate.a=1.
	_game._log_quiet=false

func _process(dt:float)->void:
	if not _game._in_game or _game._is_dead or _game._returning_to_lobby:
		if _on:reset()
		return
	_on=true
	var t:Node=_game._turns
	var w:Node=_game._world
	var safe:bool=t.mode==1 and not t.nearby and not t.forced and not _game._danger_banner.visible and not _game._menu_overlay.visible and not _game._prompt_bar.visible and not _game._target_info_panel.visible
	var peaceful:bool=safe and t._compact and not _game._log_expanded and not _game._sys_menu_panel.visible and not t.supplement.visible and not t.guide.visible and not t.adjusting() and not _game._scenic.visible and float(_game._p_state.hp)>.55*float(_game._p_state.hp_max)
	if not peaceful or t.pad.finger!=-2:
		_rest=.0
	else:
		_rest+=dt
	var fold:bool=_rest>3.6 and Time.get_ticks_msec()-_game._log_fresh>4900
	if _game._log_quiet!=fold:
		_game._log_quiet=fold
		_game._refresh_log_view()
	_game._log_panel.modulate.a=move_toward(_game._log_panel.modulate.a,.73 if fold else 1.,dt*(.39 if fold else 6.))
	_game._minimap_panel.modulate.a=move_toward(_game._minimap_panel.modulate.a,.84 if peaceful else 1.,dt*2.)
	var r=w._vault.realms
	var region:int=r.current+1 if w._vault._active else 0
	if t.adjusting():
		_last=-1
		_candidate=-1
	if not safe or region==0 or not _game._play_hud.visible or t.adjusting() or _game._sys_menu_panel.visible or t.supplement.visible or t.guide.visible:
		if visible:hide()
		_since=.0
		return
	if region!=_candidate:
		_candidate=region
		_since=.0
	_since+=dt
	if region!=_last and _since>.27:
		_last=region
		if Time.get_ticks_msec()-int(_seen.get(region,-50000))>10500:
			_seen[region]=Time.get_ticks_msec()
			_label=r.name_at_hero()
			_region=region
			_age=0.
			show()
			queue_redraw()
	if not visible:return
	_age+=dt
	if _age>2.78:
		hide()
		return
	modulate.a=smoothstep(.0,.32,_age)*(1.-smoothstep(1.84,2.78,_age))
	var up:=.0 if w.reduced_motion else 6.*(1.-smoothstep(.0,.59,_age))
	offset_top=18.+up
	offset_bottom=82.+up

static func medallion(b:Control,c:Vector2,i:int,r:float,tint:Color)->void:
	b.draw_arc(c,r*1.23,.0,TAU,36,Color(tint,.337),1.1,true)
	b.draw_arc(c,r*1.36,-1.4,-.39,12,tint,1.4,true)
	b.draw_arc(c,r*1.36,PI-1.4,PI-.39,12,tint,1.4,true)
	match i:
		0:
			Art._star(b,c,r*.44,r,tint)
			Art._star(b,c,r,r*.36,tint)
		1:
			Art._star(b,c,r*.41,r*.81,tint)
			for k in [-1,1]:
				for j in range(3):
					var a:=c+Vector2(k*(.27+j*.056),.5-j*.207)*r
					b.draw_line(a,a+Vector2(k*(.27+j*.14),-.24-j*.23)*r,tint,1.9,true)
		2:
			b.draw_line(c+Vector2.DOWN*r,c-Vector2.DOWN*r*.925,tint,1.9,true)
			for k in [-1,1]:
				for j in range(2):
					var start:=c+Vector2(0,.65-.579*j)*r
					var tip:=start+Vector2(k*(.77-.23*j),-.731)*r
					b.draw_colored_polygon(PackedVector2Array([start,start+Vector2(.031*k,-.525)*r,tip,tip+Vector2(-.077*k,.49)*r]),tint)
		3:
			for j in range(3):
				var p:=c+Vector2(float(j-1)*.619,0.)*r
				Art._star(b,p,.334*r,(.61 if j!=1 else 1.04)*r,tint)
		4:
			b.draw_arc(c,r*.84,.0,TAU,32,tint,1.6,true)
			b.draw_arc(c+Vector2(r*.3,-.16*r),r*.665,1.554,4.25,24,tint,2.9,true)
			Art._star(b,c+Vector2(.35,-.17)*r,r*.174,r*.417,tint)
		5:
			for n in range(3):
				var path:=PackedVector2Array()
				for k in range(13):
					path.append(c+Vector2(-.817+k*.136,(n-1)*.485+sin(k*.492)*.183)*r)
				b.draw_polyline(path,tint,2.,true)
		6:
			b.draw_arc(c,r*.579,.0,TAU,26,tint,2.,true)
			for k in range(8):
				var a:=Vector2.from_angle(k*PI*.25)
				b.draw_line(c+a*r*.61,c+a*r*.935,tint,2.8,true)
			b.draw_circle(c,r*.192,tint,true,-1.,true)
		7:
			# War-Forge anvil & twin crossed forge sparks
			b.draw_colored_polygon(PackedVector2Array([
				c+Vector2(-.78,-.18)*r,c+Vector2(.84,-.18)*r,c+Vector2(.54,.22)*r,c+Vector2(-.54,.22)*r]),tint)
			b.draw_rect(Rect2(c+Vector2(-.36,.22)*r,Vector2(.72,.38)*r),tint)
			Art._star(b,c+Vector2(0.,-.56)*r,r*.18,r*.42,tint)
		8:
			# Glacial Cathedral 6-pointed frost crystal star
			for k in range(6):
				var a:=Vector2.from_angle(k*PI/3.)
				var p:=c+a*r*.90
				b.draw_line(c,p,tint,2.0,true)
				var side:=Vector2(-a.y,a.x)
				b.draw_line(c+a*r*.56,c+a*r*.78+side*r*.22,tint,1.5,true)
				b.draw_line(c+a*r*.56,c+a*r*.78-side*r*.22,tint,1.5,true)
		9:
			# Living Slime bubbling triad orbs
			b.draw_circle(c+Vector2(0.,.18)*r,r*.46,Color(tint,.34),true,-1.,true)
			b.draw_arc(c+Vector2(0.,.18)*r,r*.46,.0,TAU,24,tint,2.0,true)
			b.draw_circle(c+Vector2(-.44,-.34)*r,r*.24,tint,true,-1.,true)
			b.draw_circle(c+Vector2(.46,-.26)*r,r*.18,tint,true,-1.,true)
		10:
			# Zot Sanctum cosmic astrolabe orb & ring
			b.draw_arc(c,r*.82,.0,TAU,32,tint,1.8,true)
			b.draw_arc(c,r*.46,.0,TAU,24,Color(tint,.65),1.4,true)
			Art._star(b,c,r*.24,r*.96,tint)

func _draw()->void:
	var tint:Color=PIGMENT[clampi(_region,0,PIGMENT.size()-1)]
	var c:=size*.5
	var bg:=Rect2(Vector2(20,5),size-Vector2(40,10))
	Art._metal(self,bg,23.,Color("152736d0"),Color("020b19ec"))
	for k in [-1,1]:
		var end:=c+Vector2(144.*k,0.)
		draw_line(end+Vector2(-12.*k,0),end+Vector2(9.*k,0),tint,1.3,true)
		Art._star(self,end,5.,8.,tint)
		draw_line(c+Vector2(-102.,k*26.),c+Vector2(102.,k*26.),Color(tint,.56),1.25,true)
		Art._star(self,c+Vector2(0.,k*26.),7.,2.4,tint)
	medallion(self,c-Vector2(86.,0.),_region,14.,tint)
	var base:=c.y+(Art.Bold.get_ascent(28)-Art.Bold.get_descent(28))*.5
	var pos:=Vector2(c.x-56.,base)
	draw_string_outline(Art.Bold,pos,_label,HORIZONTAL_ALIGNMENT_CENTER,153,28,4,Art.INK)
	draw_string(Art.Bold,pos,_label,HORIZONTAL_ALIGNMENT_CENTER,153,28,tint)
