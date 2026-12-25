extends Control
# This panel never dispatches commands to Crawl. Its transparent area swallows
# taps while the real controls and scenery underneath respond to local edits.
const Art=preload("res://scripts/vault_gallery.gd")
const Menu=preload("res://scripts/vault_menus.gd")
const Plate=preload("res://scripts/realm_plate.gd")
const Realms=preload("res://scripts/dungeon_realms.gd")
const PATH:="user://realms.cfg"
const DEFAULTS:={"style":0,"scale":100,"gap":0,"adaptive":true,"reduced":false,"effects":80,"space":60}
const LIMITS:={"style":[0,10],"scale":[90,125],"gap":[0,20],"effects":[0,100],"space":[0,100]}
var cfg:=DEFAULTS.duplicate()
var game:Node
var panel:PanelContainer
var keys:Dictionary={}
var _values:Dictionary={}
var _audible:={"effects":80,"space":60}
var _note:Label
var _dirty:=false

func attach(g:Node)->void:
	game=g
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	focus_mode=Control.FOCUS_NONE
	name="PictureAndControls"
	panel=PanelContainer.new()
	add_child(panel)
	panel.position=Vector2(18,12)
	panel.size=Vector2(680,468)
	Menu.trim(panel,20.,14.,true)
	var body:=VBoxContainer.new()
	body.add_theme_constant_override("separation",8)
	panel.add_child(body)
	var header:=_row(body)
	header.add_child(Menu.badge("compass",40.,Art.GOLD))
	var title:=Art.tag("画面·声音·操作",26,Art.RICE,true)
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	header.add_child(title)
	_choose(header,0,223)
	for row_ids in [[1,2,3,4],[5,6,7],[8,9,10]]:
		var group:=_row(body,8)
		for rid in row_ids:_choose(group,rid,152)
	var tools:=_row(body)
	for param:String in ["scale","gap"]:
		var set0:=_row(tools,5)
		var desc:=Art.tag("按键大小" if param=="scale" else "按键间距",19,Art.RICE,true)
		desc.custom_minimum_size.x=84
		set0.add_child(desc)
		_bump(set0,param,-5)
		var out:=Art.tag("",18,Menu.Steel,true)
		_values[param]=out
		out.custom_minimum_size.x=62
		out.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		set0.add_child(out)
		_bump(set0,param,5)
	var mixer:=_row(body)
	for param:String in ["effects","space"]:
		var host:=_row(mixer,5)
		var name0:=Art.tag("动作音量" if param=="effects" else "环境音量",19,Art.RICE,true)
		name0.custom_minimum_size.x=84
		host.add_child(name0)
		_bump(host,param,-10)
		var lever:=_key(host,param,62)
		_values[param]=lever
		lever.draw.connect(_percent.bind(lever,param))
		lever.pressed.connect(_mute.bind(param))
		_bump(host,param,10)
	var opts:=_row(body)
	for param:String in ["adaptive","reduced"]:
		var b:=_key(opts,param,248)
		b.size_flags_horizontal=SIZE_EXPAND_FILL
		b.draw.connect(_switch.bind(b,param))
		b.pressed.connect(func():_change(param,not bool(cfg[param])))
	var last:=_row(body)
	var reset:=_key(last,"defaults",134)
	reset.text="恢复默认"
	Art.keyface(reset,Art.GOLD)
	reset.pressed.connect(func():
		cfg=DEFAULTS.duplicate()
		_commit())
	_note=Art.tag("",16,Menu.Steel)
	_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_note.size_flags_horizontal=SIZE_EXPAND_FILL
	last.add_child(_note)
	var done:=_key(last,"done",133)
	done.text="完成"
	Art.keyface(done,Art.GOLD,true)
	done.pressed.connect(dismiss)
	_load_config()
	_apply()

func _row(parent:Node,sep:=10)->HBoxContainer:
	var row:=HBoxContainer.new()
	row.alignment=BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation",sep)
	parent.add_child(row)
	return row

func _key(parent:Control,id:String,width:float)->Button:
	var b:=Button.new()
	keys[id]=b
	b.name=id
	b.focus_mode=Control.FOCUS_NONE
	b.custom_minimum_size=Vector2(width,54.)
	var empty:=StyleBoxEmpty.new()
	for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		b.add_theme_stylebox_override(state,empty)
	parent.add_child(b)
	return b

func _choose(host:Control,i:int,width:int)->void:
	var b:=_key(host,"region"+str(i),width)
	b.custom_minimum_size.y=46. if i>0 else 50.
	b.size_flags_horizontal=SIZE_EXPAND_FILL if i else SIZE_SHRINK_END
	b.draw.connect(_crest.bind(b,i))
	b.pressed.connect(_change.bind("style",i))

func _bump(host:Control,param:String,delta:int)->void:
	var b:=_key(host,param+("Plus" if delta>0 else "Less"),54)
	b.text="+" if delta>0 else "−"
	Art.keyface(b,Art.GOLD,true)
	b.pressed.connect(func():_change(param,int(cfg[param])+delta))

func _crest(b:Button,i:int)->void:
	var a:Color=Plate.PIGMENT[clampi(i,0,Plate.PIGMENT.size()-1)]
	var pick:bool=cfg.style==i
	var hot:=pick or b.button_pressed
	var h:=b.size.y*.5
	var r:=Rect2(Vector2.ZERO,b.size).grow(-1.)
	var active:=.32 if hot else .079
	Art._metal(b,r,8.,Color("182535").lerp(a,active),Color("081321").lerp(a,active*.383))
	Art._border(b,r,8.,a if hot else Color(a,.42),2. if hot else 1.)
	var mark:=Vector2(26.,h)
	Plate.medallion(b,mark,i,12.5,a)
	var fs:=19 if hot else 18
	var base:=h+(Art.Bold.get_ascent(fs)-Art.Bold.get_descent(fs))*.5
	b.draw_string(Art.Bold,Vector2(44.,base),Realms.NAMES[i],HORIZONTAL_ALIGNMENT_CENTER,b.size.x-62.,fs,Art.RICE if hot else Color("d7e2ed"))
	if pick:Art._star(b,Vector2(b.size.x-13.,h),4.5,8.,a)

func _percent(b:Button,k:String)->void:
	var muted:=int(cfg[k])<=0
	var a:=Color("efae80") if muted else Color("86e2df")
	var rect:=Rect2(Vector2.ZERO,b.size).grow(-2.)
	var bar:=Rect2(4.,rect.end.y-8.,rect.size.x-4.,3.)
	b.draw_rect(bar,Color(a,.22))
	bar.size.x*=float(cfg[k])*.01
	if bar.size.x>0.:b.draw_rect(bar,a)
	var y:=(b.size.y+Art.Bold.get_ascent(18)-Art.Bold.get_descent(18))*.5-3.
	b.draw_string(Art.Bold,Vector2(0.,y),"静音" if muted else "%d%%"%cfg[k],HORIZONTAL_ALIGNMENT_CENTER,b.size.x,18,a)

func _mute(k:String)->void:
	if int(cfg[k])>0:
		_audible[k]=cfg[k]
		_change(k,0)
	else:_change(k,_audible[k])

func _switch(b:Button,k:String)->void:
	var on:=bool(cfg[k])
	var c:=Color("84eee1") if on else Color("9eacbc")
	var r:=Rect2(Vector2.ZERO,b.size).grow(-1.)
	Art._metal(b,r,8.,Color("243448") if b.button_pressed else Color("1b2c3d"),Color("0e1929"))
	Art._border(b,r,8.,Color(c,.47),1.)
	var h:=b.size.y*.5
	var desc:="遇敌展开战斗键" if k=="adaptive" else "减弱动态效果"
	var start:=Vector2(18.,h+(Art.Bold.get_ascent(20)-Art.Bold.get_descent(20))*.5)
	b.draw_string(Art.Bold,start,desc,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Art.RICE)
	var line:=Vector2(b.size.x-50.,h)
	b.draw_line(line-Vector2(11.,0),line+Vector2(11.,0),Color(c,.52),12.,true)
	for j in [-1,1]:
		var x:=line+Vector2(j*11.,0.)
		b.draw_circle(x,11.,Color("0a1723"),true,-1.,true)
		b.draw_arc(x,11.,.0,TAU,24,Color(c,.73),1.5,true)
		if (j==1)==on:b.draw_circle(x,9.,c,true,-1.,true)

func present()->void:
	var t:Node=game._turns
	if visible or not t.open() or t.mode!=t.COMMAND or t.forced:return
	game._close_hud_popups()
	t.release_all()
	if game._log_expanded:game._toggle_log_expand()
	show()
	move_to_front()
	_apply()
	game._world.play_ui_click()

func dismiss()->void:
	if not visible:return
	if _dirty:_save()
	hide()
	game._turns.epoch+=1
	game._turns._clear_camera()
	game._turns.context()
	if _dirty and game._in_game and not game._is_dead:
		game._append_hud_note("设置只对本次游玩生效，无法写入本地。")

func _change(k:String,val:Variant)->void:
	if not visible:return
	var value=val
	if LIMITS.has(k):
		value=clampi(int(val),LIMITS[k][0],LIMITS[k][1])
	if cfg[k]==value:return
	cfg[k]=value
	_commit()

func _commit()->void:
	_dirty=true
	_save()
	_apply()
	game._world.play_ui_click()

func _apply()->void:
	var w:Node=game._world
	w.reduced_motion=cfg.reduced
	w._soundscape.levels(int(cfg.effects),int(cfg.space))
	w._vault.realms.set_reduced(cfg.reduced)
	w._vault.realms.set_style(cfg.style)
	game._turns.customize(cfg.scale,cfg.gap,cfg.adaptive)
	for k:String in _values:
		if k in ["effects","space"]:
			if cfg[k]>0:_audible[k]=cfg[k]
		else:
			_values[k].text=("%d%%"%cfg[k]) if k=="scale" else ("+%d%%"%cfg[k] if cfg[k]>0 else "标准")
		for dir in ["Less","Plus"]:
			var b:Button=keys[k+dir]
			b.disabled=cfg[k]==LIMITS[k][0 if dir=="Less" else 1]
			b.modulate.a=.45 if b.disabled else 1.
	for b:Button in keys.values():b.queue_redraw()
	_note.text="轻触音量数字可静音或恢复"
	if cfg.style>0 and game._in_game and not w._vault._active:_note.text="此处保留原生地貌"
	if _dirty:_note.text="未能保存到本地"

func _load_config()->void:
	var f:=ConfigFile.new()
	if not FileAccess.file_exists(PATH) or f.load(PATH)!=OK:return
	for key:String in DEFAULTS:
		var raw=f.get_value("view",key,DEFAULTS[key])
		if typeof(raw)!=typeof(DEFAULTS[key]):continue
		cfg[key]=clampi(raw,LIMITS[key][0],LIMITS[key][1]) if LIMITS.has(key) else raw

func _save()->void:
	var f:=ConfigFile.new()
	for k:String in DEFAULTS:f.set_value("view",k,cfg[k])
	_dirty=f.save(PATH)!=OK
