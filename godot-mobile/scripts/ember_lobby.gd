extends Control
## One main action for a NEW run. The upper-right controls always target
## named, existing saves. They never submit text through the new-run path.
const Art=preload("res://scripts/ember_art.gd")
const Origins=preload("res://scripts/ember_origins.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Icons=preload("res://scripts/moon_icons.gd")
var game:Node
var selected:=0
var _image:Texture2D
var _previous:Texture2D
var _wash:Control
var _sparks:Control
var _words:Control
var _fade:Tween
var _clock:=0.
var _since_draw:=0.
var _touch:=-2
var _point:Vector2
var _ready_for_input:=false
var _automatic_selection:=true
var _cards:Array[Button]=[]
var _new:Button
var _continue:Button
var _custom:Button
var _records:Button
var _book:Button
var _about:Button
var _info:Control
# Enable only once the server has a dedicated record for this package.
# The old Android feed targets another application and must never be used.
const SIGNED_CHANNEL_BOUND:=false
var updates:Object
var _surface:=-1
var _saves:Button
var _archive:Control
var _slots:GridContainer
var _prev:Button
var _next:Button
var _close:Button
var _page:=0
var _pages:=1
var _loading:ProgressBar
var _status:Label
var _veil:Control
var _notice:Button
var _left:=84.
var _bottom:=0.
var _rail:=0.
var _safe:=Vector2.ZERO
var _archive_rect:Rect2
var _controls:Array[Button]=[]

var preparing:=false
var _shelf:VBoxContainer
var _band:Control
var _stage:="正在准备地牢"
var _done:=0
var _total:=0
var _still:=false

func setup(controller:Node)->void:
	preparing=controller==null
	if preparing:
		var config:=ConfigFile.new()
		if FileAccess.file_exists("user://realms.cfg") and config.load("user://realms.cfg")==OK:
			var pref=config.get_value("view","reduced",false)
			_still=pref is bool and pref
	Art.Brush.warm()
	name="EmberLobby"
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image=Art.paint(selected)
	_wash=Art.fill(self)
	_wash.draw.connect(_draw_previous)
	_sparks=Art.fill(self)
	_sparks.draw.connect(_draw_motes)
	_words=Art.fill(self)
	_words.draw.connect(_draw_words)
	for i in Origins.ROLES.size():
		var b:=Art.blank(self,Origins.ROLES[i]["call"],choose.bind(i))
		b.draw.connect(_draw_card.bind(b,i))
		_cards.append(b)
	_new=Art.action(self,"踏入地牢",_start,"",true,34)
	_custom=Art.action(self,"自由创建",_choose_any,"quill",false,24)
	_records=Art.action(self,"手记",_open_records,"scroll",false,23)
	_book=Art.action(self,"图鉴",_open_book,"crystal",false,23)
	_book.hide()
	_saves=Art.action(self,"存档",_open_saves,"bag",false,23)
	_continue=Art.action(self,"继续",_resume,"compass",false,24,Art.JADE)
	_continue.hide()
	_saves.hide()
	_records.hide()
	_about=Art.action(self,"关于",_open_about,"",false,23)
	_about.hide()
	_controls=[_new,_custom,_records,_saves,_continue,_book,_about]
	if SIGNED_CHANNEL_BOUND and Engine.has_singleton("ExpeditionUpdates"):
		updates=Engine.get_singleton("ExpeditionUpdates")
	_notice=Art.action(self,"地图未能核对，已取消开局。轻点收起。",func():_notice.hide(),"compass",false,23,Art.JADE)
	_notice.hide()
	_make_archive()
	_info=preload("res://scripts/expedition_about.gd").new()
	add_child(_info)
	_info.mount(self)
	_veil=Art.fill(self,true)
	_veil.draw.connect(_draw_loading)
	_loading=ProgressBar.new()
	_loading.show_percentage=false
	for part in ["fill","background"]:
		var style:=StyleBoxFlat.new()
		style.bg_color=Art.GOLD if part=="fill" else Color("283852")
		_loading.add_theme_stylebox_override(part,style)
	_veil.add_child(_loading)
	_status=Frame.tag("正在打开地牢之门…",25,Art.STRAW,true)
	_status.clip_text=true
	_veil.add_child(_status)
	_band=Art.fill(self,true)
	_band.draw.connect(_draw_band)
	_band.visible=preparing
	if controller:attach_game(controller)
	visibility_changed.connect(_visibility)
	resized.connect(_layout)
	_layout()
	loading(0,0)

func _make_archive()->void:
	_archive=Art.fill(self,true)
	_archive.name="SaveShelf"
	_archive.draw.connect(_draw_archive)
	var body:=VBoxContainer.new()
	_archive.add_child(body)
	_shelf=body
	_slots=GridContainer.new()
	_slots.columns=2
	_slots.add_theme_constant_override("h_separation",20)
	_slots.add_theme_constant_override("v_separation",16)
	body.add_child(_slots)
	_close=Art.action(_archive,"返回",_close_saves,"",false,25)
	_prev=Art.action(_archive,"上一页",_change_page.bind(-1),"",false,23)
	_next=Art.action(_archive,"下一页",_change_page.bind(1),"",false,23)
	_archive.hide()

func _layout()->void:
	if not is_instance_valid(_status):return
	var w:=size.x
	var h:=size.y
	if w<900. or h<600.:return
	_safe=Vector2.ZERO
	if OS.has_feature("mobile"):
		var safe:=DisplayServer.get_display_safe_area()
		var display:=Vector2(DisplayServer.screen_get_size())
		if safe.has_area() and display.x>0. and display.y>0.:
			_safe.x=clampf(maxf(safe.position.x,display.x-safe.end.x)*w/display.x,0.,130.)
			_safe.y=clampf(maxf(safe.position.y,display.y-safe.end.y)*h/display.y,0.,50.)
	_left=maxf(clampf(roundf(w*.050),64.,134.),_safe.x+20.)
	_bottom=h-maxf(44.,_safe.y+12.)
	_rail=_bottom-133.
	var right:=w-_left
	var space:=w-2.*_left
	var main_w:=clampf(space*.212,272.,395.)
	var extra_w:=clampf(space*.126,181.,242.)
	var card_space:=space-main_w-extra_w-62.
	var gap:=clampf(floorf(w*.008),12.,20.)
	var count:=maxi(_cards.size(),1)
	var card_w:=floorf((card_space-float(count-1)*gap)/float(count))
	for i in _cards.size():
		Art.pos(_cards[i],_left+(card_w+gap)*i,_rail,card_w,133.)
	Art.pos(_new,right-main_w,_rail+15.,main_w,104.)
	Art.pos(_custom,right-main_w-20.-extra_w,_rail+15.,extra_w,104.)
	_band.set_anchors_preset(Control.PRESET_TOP_LEFT)
	Art.pos(_band,_custom.position.x,_rail+10.,main_w+20.+extra_w,112.)
	var edge:=right
	var top:=maxf(39.,_safe.y+14.)
	for pair in [[_continue,282.],[_saves,165.],[_records,143.],[_book,143.],[_about,115.]]:
		var b:Button=pair[0]
		if b.visible:
			edge-=float(pair[1])
			Art.pos(b,edge,top,pair[1],69.)
			edge-=14.
	_archive_rect=Rect2((size-Vector2(1128.,692.))*.5,Vector2(1128.,692.))
	var r:=_archive_rect
	Art.pos(_shelf,r.position.x+54.,r.position.y+136.,1020.,425.)
	Art.pos(_close,r.end.x-210.,r.position.y+34.,156.,68.)
	Art.pos(_prev,r.position.x+54.,r.end.y-112.,186.,70.)
	Art.pos(_next,r.end.x-240.,r.end.y-112.,186.,70.)
	Art.pos(_notice,w*.5-320.,h*.5-41.,640.,82.)
	Art.pos(_loading,w*.5-292.,h*.67,584.,5.)
	Art.pos(_status,64.,h*.67-86.,w-128.,61.)
	for o in [self,_wash,_sparks,_words,_archive,_veil,_band]:o.queue_redraw()

func _visibility()->void:
	_touch=-2
	_reclaim()
	if visible:
		_image=Art.paint(selected)
		_layout()
	else:
		_image=null
		_set_surface(0)
		if is_instance_valid(_info):_info.hide()
		_archive.hide()
		queue_redraw()
	set_process(visible)

func _reclaim()->void:
	if is_instance_valid(_fade):_fade.kill()
	_previous=null
	_wash.modulate.a=0.
	_wash.queue_redraw()

func _draw()->void:
	_background(self,_image)

func _draw_previous()->void:
	if _previous:_background(_wash,_previous)

func _background(o:Control,img:Texture2D)->void:
	var w:=size.x
	var h:=size.y
	o.draw_rect(Rect2(Vector2.ZERO,size),Art.NIGHT)
	if not img:return
	var width:=minf(w*.915,maxf(w*.715,h*1.5))
	var height:=width/1.5
	var x:=w-width
	o.draw_texture_rect(img,Rect2(x,0.,width,height),false)
	var night:=Color("071120")
	var clip:=maxf(x+2.,_left+175.)
	if x>1.:o.draw_rect(Rect2(0.,0.,clip,h),night)
	var shoulder:=maxf(clip+80.,_left+336.)
	Art.gradient(o,Rect2(clip,0.,shoulder-clip,h),night,Color(night,.88),true)
	var end:=minf(w*.71,shoulder+430.)
	Art.gradient(o,Rect2(shoulder,0.,end-shoulder,h),Color(night,.88),Color(night,0.),true)
	Art.gradient(o,Rect2(0.,0.,w,164.),Color(Art.INK,.64),Color(Art.INK,0.))
	var floor_y:=minf(height,h)
	var edge:=minf(floor_y-225.,_rail-149.)
	Art.gradient(o,Rect2(0.,edge,w,floor_y-edge),Color(night,0.),night)
	if height<h:o.draw_rect(Rect2(0.,height-1.,w,h-height+1.),night)
	Art.gradient(o,Rect2(0.,_rail-57.,w,h-_rail+57.),Color(Art.INK,0.),Color(Art.INK,.77))

func _draw_words()->void:
	var o:=_words
	if size.x<900.:return
	var role:Dictionary=Origins.ROLES[selected]
	var accent:Color=Art.COLORS[selected]
	var x:=_left
	var y:=maxf(72.,_safe.y+48.)
	var extra:=maxf(0.,size.y-900.)
	# Decorative compass with a door of light.
	var center:=Vector2(x+34.,y+10.)
	o.draw_arc(center,26.,0.,TAU,48,Color(Art.BRASS,.9),1.8,true)
	o.draw_arc(center,31.,.35,PI-.35,28,Art.GOLD,1.5,true)
	o.draw_arc(center,31.,PI+.35,TAU-.35,28,Art.GOLD,1.5,true)
	Frame._star(o,center,37.,8.,Art.GOLD)
	Frame._star(o,center,13.,40.,Art.GOLD)
	Frame._star(o,center,10.,31.,Art.NIGHT)
	Frame._star(o,center,6.,17.,Color("a3f0f2"))
	for i in 6:
		var p:=Vector2(x+84.+i*48.,y+9.)
		o.draw_string(Art.Bold,p+Vector2(0.,3.),"地牢爬行石汤"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,42,Color("724329"))
		o.draw_string(Art.Bold,p,"地牢爬行石汤"[i],HORIZONTAL_ALIGNMENT_LEFT,-1,42,Color("ffe5ab"))
	Art.write(o,"D U N G E O N   C R A W L    S T O N E   S O U P",Vector2(x+86.,y+36.),13,Art.GOLD)
	var top:=213.+extra*.38
	Art.thread(o,Vector2(x+4.,top-8.),56.,accent)
	Art.write(o,role.title,Vector2(x+68.,top),25,accent,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var start:=x+92.+Art.Bold.get_string_size(role.title,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x
	Frame._star(o,Vector2(start,top-9.),3.,5.,Art.BRASS)
	Art.write(o,role.tag,Vector2(start+20.,top),23,Art.STRAW)
	for i in role["call"].length():
		var p:=Vector2(x-2.+i*84.,top+104.)
		o.draw_string(Art.Bold,p+Vector2(1.,6.),role["call"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,76,Art.INK)
		o.draw_string(Art.Bold,p,role["call"][i],HORIZONTAL_ALIGNMENT_LEFT,-1,76,Art.PALE)
	Art.write(o,role.line,Vector2(x+2.,top+162.),26,Art.STRAW)
	var mark:=Vector2(x+22.,top+229.)
	Frame._metal(o,Rect2(mark-Vector2(22,22),Vector2(44,44)),8.,Color(accent,.28),Color(accent,.06))
	Frame._border(o,Rect2(mark-Vector2(22,22),Vector2(44,44)),8.,Color(accent,.77))
	Icons.new(o).draw_symbol(Art.CREST[selected],mark,30.,accent)
	Art.write(o,role.loadout,Vector2(x+62.,top+238.),25,accent,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.thread(o,Vector2(x+4.,top+285.),412.,Color(Art.GOLD,.73))
	Art.write(o,role.tactic[0],Vector2(x,top+338.),24,Art.PALE)
	Art.write(o,role.tactic[1],Vector2(x,top+380.),24,Art.MUTE)
	var right:=size.x-x
	var rail:=_rail-26.
	var best:Dictionary=game._journal.record_for(selected) if game else {"depth":0}
	if int(best.depth)>0 and rail>top+479.:
		var row:=top+439.
		var text:="最深  地牢 %d 层     ·     最高 %d 级"%[int(best.depth),int(best.xl)]
		if int(best.score)>0:text+="     ·     %d 分"%int(best.score)
		Frame._star(o,Vector2(x+11.,row-9.),9.,12.,accent)
		Art.write(o,text,Vector2(x+36.,row),21,accent,size.x*.43)
	Art.write(o,"选择出身",Vector2(x,rail),21,Art.GOLD,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.thread(o,Vector2(x+111.,rail-8.),minf(472.,size.x*.26),Color(Art.GOLD,.69))
	if preparing:
		Art.write(o,"可先点选或滑动换人",Vector2(right-400.,rail),21,Art.STRAW,400.,HORIZONTAL_ALIGNMENT_RIGHT)
	elif game._journal.writable:
		Art.write(o,"新角色   ·   随机地牢",Vector2(right-400.,rail),21,Art.STRAW,400.,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		Art.write(o,"手记暂时无法写入，游戏仍可存档",Vector2(right-516.,rail),22,Art.ROSE,516.,HORIZONTAL_ALIGNMENT_RIGHT,true)

func _draw_card(b:Button,index:int)->void:
	var current:=index==selected
	var v:=b.size
	if v.x<40.:return
	var r:=Rect2(Vector2.ZERO,v).grow(-2.)
	var tint:Color=Art.COLORS[index]
	var c:=Art.GOLD if current else Color("917652")
	if b.button_pressed:c=Art.PALE
	if current:
		Frame._metal(b,r.grow(5.),13.,Color(Art.GOLD,.49),Color(tint,.14))
	Frame._metal(b,r,9.,c,Art.BRASS)
	var inner:=r.grow(-3. if current else -2.)
	Frame._metal(b,inner,8.,Art.NIGHT,Art.INK)
	Art.face(b,index,r.grow(-5.),Color.WHITE if current or b.button_pressed else Color(.77,.81,.86))
	Art.gradient(b,Rect2(5.,v.y-70.,v.x-10.,65.),Color(Art.INK,.0),Color(Art.INK,.99))
	Art.middle(b,Origins.ROLES[index]["class"],Rect2(4.,v.y-44.,v.x-8.,39.),23,Art.GOLD if current else Art.PALE)
	if current:
		var p:=Vector2(v.x*.5,1.)
		Frame._star(b,p,14.,11.,Art.INK)
		Frame._star(b,p,11.5,9.,Art.GOLD)
		Frame._star(b,p,5.,5.,Color("fff5cb"))
		b.draw_line(Vector2(12.,v.y-3.),Vector2(v.x-12.,v.y-3.),Art.GOLD,3.)

func _draw_motes()->void:
	if _reduced():return
	var o:=_sparks
	var tint:Color=Art.COLORS[selected]
	var hue:=tint.lerp(Art.PALE,.30)
	var rain:=PackedVector2Array()
	var stars:=[]
	var left:=maxf(_left+512.,size.x*.35)
	var width:=size.x-left
	for i in 47:
		var k:=float(i)
		var t:=fposmod(_clock*(.089+.026*sin(k*19.01))+k*.61803,1.)
		var px:=left+width*fposmod(k*.75488+.03*sin(5.*t+k*.39),1.)
		var p:=Vector2(px,_rail+20.-t*(_rail+62.))
		var f:=sin(PI*t)*(.75+.25*cos(_clock*3.+k*3.12))
		var rad:=1.3+1.15*sin(k*1.57)
		if selected==3:
			p.y=t*_rail
			if f>.14:rain.append_array(PackedVector2Array([p,p+Vector2(-2.,7.+6.*f)]))
		elif selected==2 and i%3==0:
			p.y=t*_rail
			stars.append([p,rad*1.7,rad*2.4,Color("f59bd0",f*.69)])
		else:
			Art.Brush.spark(o,p,rad,Color(hue,.92*f),1.51 if i%5==0 else 1.)
			if i%5==0:stars.append([p,rad,rad*1.9,Color(hue,.91*f)])
	if not rain.is_empty():o.draw_multiline(rain,Color(Art.MUTE,.245),1.,true)
	for star in stars:Frame._star(o,star[0],star[1],star[2],star[3])

func _set_surface(next:int)->void:
	if _surface==next:return
	_surface=next
	if is_instance_valid(updates):updates.setSurface(next)

func _open_about()->void:
	if not _ready_for_input or _archive.visible:return
	_touch=-2
	_set_surface(2)
	_info.present()

func _process(dt:float)->void:
	if is_instance_valid(updates):
		var home:bool=_ready_for_input and visible and not _archive.visible and not _notice.visible and game and game._startup_available() and not game._codex.visible and not game._death_overlay.visible
		_set_surface((2 if _info.visible else 1) if home else 0)
	if not visible or _info.visible or _archive.visible or (game and game._codex and game._codex.visible):return
	_clock+=dt
	if _reduced():return
	_since_draw+=dt
	if _since_draw>=.0416:
		_since_draw=0.
		_sparks.queue_redraw()
		if preparing:_band.queue_redraw()

func choose(id:int,manual:=true)->void:
	if manual and ((not _ready_for_input and not preparing) or _archive.visible):return
	if manual:_automatic_selection=false
	if id==selected or id<0 or id>=Origins.ROLES.size():return
	_reclaim()
	if visible and manual and not _reduced():
		_previous=_image
		_wash.modulate.a=1.
		_fade=create_tween()
		_fade.tween_property(_wash,"modulate:a",0.,.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_fade.tween_callback(_finish_fade)
	if manual and game:game._world.play_ui_click()
	selected=id
	if visible:_image=Art.paint(selected)
	for c in _cards:c.queue_redraw()
	_words.queue_redraw()
	_sparks.queue_redraw()
	queue_redraw()

func _finish_fade()->void:
	_previous=null
	_wash.queue_redraw()

func _gui_input(e:InputEvent)->void:
	if (not _ready_for_input and not preparing) or _archive.visible or _info.visible:return
	if e is InputEventScreenTouch or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not OS.has_feature("mobile")):
		var id:int=e.index if e is InputEventScreenTouch else -1
		if e.pressed:
			if _touch==-2:
				_point=e.position
				_touch=id
			elif _touch!=id:_touch=-2
		elif _touch==id:
			var d:Vector2=e.position-_point
			_touch=-2
			if absf(d.x)>94. and absf(d.x)>absf(d.y)*1.48:
				choose(posmod(selected+(-1 if d.x>0 else 1),Origins.ROLES.size()))

func _start()->void:
	if _ready_for_input and not _archive.visible:game._start_quick_role(Origins.ROLES[selected])

func _resume()->void:
	if not _ready_for_input or game._save_names.is_empty():return
	var id:=str(game._save_names[0].name)
	game._on_load_specific_save(id,Origins.caption(id))

func _choose_any()->void:
	if _ready_for_input and not _archive.visible:game._on_custom_newgame_pressed()

func _open_book()->void:
	if _ready_for_input and not _archive.visible:
		_touch=-2
		game._open_codex()

func _open_records()->void:
	if _ready_for_input and game.has_method("_open_records"):game._open_records()

func _open_saves()->void:
	if not _ready_for_input or game._save_names.is_empty():return
	_touch=-2
	game._world.play_ui_click()
	game._render_save_page(0)
	_archive.show()

func _close_saves()->void:
	_archive.hide()
	_touch=-2

func back()->bool:
	if _info.visible:
		_info.back()
		return true
	if _notice.visible:
		_notice.hide()
		return true
	if not _archive.visible:return false
	_close_saves()
	return true

func _draw_archive()->void:
	var o:=_archive
	o.draw_rect(Rect2(Vector2.ZERO,size),Color(Art.INK,.84))
	var r:=_archive_rect
	Art.panel(o,r)
	Art.write(o,"继续旅程",r.position+Vector2(53,83),37,Art.GOLD,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(o,"共有 %d 份存档" % game._save_names.size(),r.position+Vector2(244,78),23,Art.MUTE)
	Art.thread(o,r.position+Vector2(57,108),822.)
	Art.middle(o,"第 %d / %d 页" % [_page+1,_pages],Rect2(r.position.x+274.,r.end.y-106.,r.size.x-548.,62.),24,Art.PALE)

func add_save(index:int,entry:Dictionary)->void:
	var id:=str(entry.name)
	var title:=Origins.caption(id)
	var b:=Art.blank(_slots,title,game._on_load_specific_save.bind(id,title))
	b.custom_minimum_size=Vector2(500.,127.)
	b.draw.connect(_save_face.bind(b,index,entry))

func _save_face(o:Button,index:int,entry:Dictionary)->void:
	var r:=Rect2(Vector2.ZERO,o.size).grow(-2.)
	if r.size.x<200.:return
	var tint:=Art.GOLD if index==0 else Color("8299ad")
	var col:=Color("263e55") if o.button_pressed else Color("1b2d42")
	Frame._metal(o,r,10.,col,Art.NIGHT)
	Frame._border(o,r,10.,Color(tint,.76),1.5)
	var id:=str(entry.name)
	var run:Dictionary=game._journal.live.get(id,{})
	Art.portrait(o,int(run.get("role",Origins.index(id))),Rect2(15.,14.,99.,99.),str(run.get("look","")))
	o.draw_rect(Rect2(15.,14.,99.,99.),Color(tint,.76),false,1.4)
	var active:=not run.is_empty() and bool(entry.get("verified",false))
	Art.write(o,Origins.caption(id),Vector2(135,40 if active else 54),26,Art.PALE,292.,HORIZONTAL_ALIGNMENT_LEFT,true)
	if active:
		var hint:="%s   ·   %d 级   ·   %d 回合"%[Origins.place_string(run),int(run.xl),int(run.turn)]
		Art.write(o,hint,Vector2(135,76),20,Art.GOLD,343.)
	var subtitle:=str(entry.get("label",""))
	if entry.has("mtime"):
		var at:=int(entry.mtime)+int(Time.get_time_zone_from_system().bias)*60
		subtitle=Time.get_datetime_string_from_unix_time(at,true).left(16).replace("-"," / ")
	if subtitle=="":subtitle="地牢存档"
	Art.write(o,subtitle,Vector2(135,108 if active else 95),19,Art.MUTE,322.)
	if index==0:Art.write(o,"最近",Vector2(r.end.x-74.,48.),20,Art.GOLD)
	Frame._star(o,Vector2(r.end.x-22.,r.end.y-32.),5.,8.,tint)

func set_save_page(page:int,total:int)->void:
	_page=page
	_pages=total
	_prev.visible=page>0
	_next.visible=page+1<total
	var n:int=game._save_names.size()
	_saves.visible=n>0
	_continue.visible=n>0
	_records.visible=not game._journal.pages.is_empty()
	_words.queue_redraw()
	if n>0:
		_saves.text="存档  %d" % n
		var id:=str(game._save_names[0].name)
		_continue.text="继续 · "+Origins.caption(id)
		if _automatic_selection:choose(Origins.index(id),false)
	else:_archive.hide()
	_layout()

func _draw_loading()->void:
	var o:=_veil
	o.draw_rect(Rect2(Vector2.ZERO,size),Color(Art.INK,.74))
	var p:=Vector2(size.x*.5,size.y*.425)
	for i in 3:
		o.draw_arc(p,64.+i*8.,0.,TAU,84,Color(Art.GOLD,.68 if i!=1 else .34),1.6,true)
	Icons.new(o).draw_symbol("compass",p,96.,Art.GOLD)
	for k in 8:
		var point:=p+Vector2.from_angle(k*PI/4.)*80.
		Frame._star(o,point,4.,7.,Art.GOLD)

func route_notice()->void:
	_notice.show()

func loading(done:int,total:int)->void:
	_set_surface(0)
	_info.hide()
	_notice.hide()
	_ready_for_input=false
	for b in _controls:b.disabled=true
	if preparing:
		_new.hide()
		_custom.hide()
		_veil.hide()
		if total>1:
			stage("首次准备地牢",done,total)
		elif game:stage("正在核对存档")
		return
	_touch=-2
	_veil.show()
	_loading.visible=total>0 and done<total
	_loading.max_value=maxi(1,total)
	_loading.value=done

func ready_to_play()->void:
	if not game:return
	if preparing:
		preparing=false
		_band.hide()
	_new.show()
	_custom.show()
	_about.show()
	_ready_for_input=true
	_status.text=""
	_status.add_theme_color_override("font_color",Art.STRAW)
	_loading.hide()
	_veil.hide()
	_archive.hide()
	_book.visible=not game._journal.book.is_empty()
	for b in _controls:b.disabled=false
	_layout()


# The very same roster is reparented into the playable scene. It never
# dispatches create/load commands while the engine is still initializing.
func attach_game(controller:Node)->void:
	assert(game==null and controller!=null)
	game=controller
	game._continue_btn=_continue
	game._title_status_lbl=_status
	game._saves_row=_shelf
	game._saves_hbox=_slots
	if preparing:stage("正在打开地牢之门")
	_layout()

func _change_page(step:int)->void:
	if _ready_for_input and game and _archive.visible:game._change_save_page(step)

func _reduced()->bool:
	return game._world.reduced_motion if game else _still

func stage(label:String,done:=0,total:=0)->void:
	if not preparing:return
	_stage=label
	_done=done
	_total=total
	_band.queue_redraw()

func fail_load()->void:
	preparing=false
	_band.hide()
	loading(1,1)

func _notification(what:int)->void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_EXIT_TREE]:
		_touch=-2

func _draw_band()->void:
	var o:=_band
	if not preparing or o.size.x<200.:return
	var w:=o.size.x
	var p:=Vector2(48.,56.)
	var pos:=.0 if _reduced() else _clock
	var color:Color=Art.COLORS[selected]
	for gap in [0.,PI]:
		o.draw_arc(p,32.,gap+pos,gap+pos+2.64,30,Color(Art.GOLD,.86),1.8,true)
	o.draw_arc(p,26.,0.,TAU,48,Color(color,.5),1.1,true)
	Frame._star(o,p,19.,25.,Art.GOLD)
	Frame._star(o,p,9.,13.,Art.INK)
	Frame._star(o,p,6.,9.,color)
	var x:=105.
	var width:=w-x-12.
	Art.write(o,_stage,Vector2(x,55.),26,Art.STRAW,width,HORIZONTAL_ALIGNMENT_LEFT,true)
	var a:=Vector2(x,78.)
	o.draw_line(a,a+Vector2(width,0.),Color(Art.GOLD,.38),2.,true)
	if _total>0:
		var length:=width*clampf(float(_done)/float(_total),0.,1.)
		o.draw_line(a,a+Vector2(length,0.),Art.GOLD,3.,true)
		Frame._star(o,a+Vector2(length,0.),7.,7.,color)
	else:
		for i in 3:
			var d:=.5 if _reduced() else fposmod(pos*.47+i*.08,1.)
			Frame._star(o,a+Vector2(d*width,0.),6.,5.,Color(color,(1.-i*.25)*sin(d*PI)))
