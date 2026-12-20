extends RefCounted
## A touch face for the native skills menu and its numeric editor. Only the
## existing one-key actions are sent. A CRT repaint invalidates all old binds.
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Lessons=preload("res://scripts/ember_lessons.gd")
const PAGE:=10
const W:=1276.
const PAPER:=Color("e8f5fc")
var game:Node
var reader:=Lessons.new()
var deck:Dictionary={}
var keys:Dictionary={}
var page:=0
var _version:=0
var _sent:=-1
var _fingerprint:=0
var _root:Control
var _list:=""
var _dial_once:=false
var _editing:=""
var _replace:=false
var _digit:Dictionary={}

func _init(owner:Node)->void:
	game=owner

func clear()->void:
	_version+=1
	keys={}
	_root=null
	deck={}

func reset()->void:
	clear()
	page=0
	_sent=-1
	_fingerprint=0
	_list=""
	_editing=""
	_replace=false
	cancel_digit()

func current()->bool:
	return game._in_game and not game._is_dead and not game._returning_to_lobby and game._active_menu.get("tag")=="skills" and game._active_menu.get("type")=="crt"

func _open()->bool:
	return current() and game._menu_overlay.visible and game._client.is_core_connected()

func _live()->bool:
	return _open() and game._in_crt_menu and game._active_ui_stack.is_empty()

func restore()->void:
	if not current() or not game._active_ui_stack.is_empty():return
	game._in_crt_menu=true
	game._menu_overlay.visible=true
	game._render_crt_menu(game._client._crt_lines)

func after_mode(mode:int)->void:
	if mode!=7:
		cancel_digit()
		_editing=""
	if current() and mode in [0,7] and game._active_ui_stack.is_empty() and game._in_crt_menu:
		restore.call_deferred()

func cancel_digit(keyboard:=false)->void:
	if keyboard:_replace=false
	_digit={}
	_dial_once=false

func _busy()->bool:
	return _sent>=0 and Time.get_ticks_msec()-_sent<365

func _source_hash()->int:
	return hash(game._client._crt_markup)

func back()->bool:
	# A number, target picker and description each consume Esc independently.
	# The native pop message (not the button) decides when to close the menu.
	if not _open():return false
	var erasing:=not _digit.is_empty()
	cancel_digit()
	if _busy() and not erasing:return true
	_sent=Time.get_ticks_msec()
	game._client.send_key(27)
	return true

func _press(key:String,stamp:int)->void:
	if stamp!=_version or not _live() or _busy() or deck.is_empty():return
	if not keys.has(key) or not is_instance_valid(keys[key]) or not keys[key].is_visible_in_tree() or keys[key].disabled:return
	if _fingerprint!=_source_hash():return
	var editing:bool=not deck.edit.is_empty()
	if game._input_mode!=(7 if editing else 0):return
	if key in ["prev","next"]:
		page=clampi(page+(1 if key=="next" else -1),0,_last_page())
		game._world.play_ui_click()
		restore()
		return
	if key=="esc":
		back()
		return
	if editing:
		if key not in ["0","1","2","3","4","5","6","7","8","9",".","erase","clear","commit"]:return
		if _replace and (key.is_valid_int() or key in [".","erase"]):
			_replace=false
			if str(deck.edit.value)!="":
				# DCSS uses overtype at column zero. Erase the temporary text
				# and wait for a blank field before forwarding this digit.
				_sent=Time.get_ticks_msec()
				if key!="erase":
					_digit={"entry":_editing,"code":key.unicode_at(0),"since":_sent}
				game._client.send_key(11)
				return
		if key=="clear" and not _dial_once:
			_dial_once=true
			keys["clear"].text="确认清除"
			keys["clear"].queue_redraw()
			return
	else:
		if key.length()!=1:return
		if key in ["/","*","!","_","=","?"]:
			if ("["+key+"]") not in deck.switches:return
		else:
			var matched:=false
			for row in deck.rows:
				if row.key==key and row.name==keys[key].get_meta("entry",""):
					matched=true
					break
			if not matched:return
	_dial_once=false
	_sent=Time.get_ticks_msec()
	var code:int={"erase":8,"clear":45,"commit":13}.get(key,key.unicode_at(0))
	game._client.send_key(code)

func _last_page()->int:
	return floori((deck.rows.size()-1)/float(PAGE))

func _button(title:String,key:String,r:Rect2,main:bool=false,icon:String="",px:int=21,c:Color=Art.GOLD)->Button:
	var b:=Art.action(_root,title,_press.bind(key,_version),icon,main,px,c)
	keys[key]=b
	Art.pos(b,r.position.x,r.position.y,r.size.x,r.size.y)
	return b

func present(lines:PackedStringArray)->bool:
	if not current() or not game._active_ui_stack.is_empty():return false
	deck=reader.parse(lines,game._client._crt_markup)
	if deck.is_empty():return false
	var code:=_source_hash()
	if code!=_fingerprint:
		_sent=-1
		_dial_once=false
	_fingerprint=code
	var editing:bool=not deck.edit.is_empty()
	if _list!=deck.list:
		page=0
		_list=deck.list
	page=clampi(page,0,_last_page())
	var rows:=clampi(ceili(mini(PAGE,deck.rows.size())/2.),3,5)
	var height:=526. if editing else 158.+rows*93.
	_root=Control.new()
	_root.name="Study"
	_root.custom_minimum_size=Vector2(W,height)
	_root.mouse_filter=Control.MOUSE_FILTER_PASS
	game._menu_shell.custom_minimum_size=Vector2(W+73.,height+170.)
	game._menu_vbox.add_child(_root)
	var scroll:=game._menu_vbox.get_parent() as ScrollContainer
	scroll.scroll_vertical=0
	if editing:
		if _editing!=deck.edit.name:
			_editing=deck.edit.name
			_replace=true
			cancel_digit()
		_number_pad()
		if not _digit.is_empty():
			var queued:=_digit
			_digit={}
			if _live() and game._input_mode==7 and _editing==queued.entry and deck.edit.value=="" and Time.get_ticks_msec()-queued.since<360:
				_sent=Time.get_ticks_msec()
				game._client.send_key(queued.code)
	else:
		_editing=""
		cancel_digit()
		_board(rows)
	return true

func _board(rows:int)->void:
	var header:="技能训练"
	if deck.pick:header="设定目标   ·   选择一项技能"
	elif deck.help:header="技能说明   ·   点开查看详情"
	else:
		header+="    ·    "+str(Lessons.STAT[deck.stat])
		if deck.split!="":header+="    /    "+str(deck.split)+"分配"
	game._menu_title_lbl.text=header
	var raw:String=deck.switches
	var tabs:=[]
	if deck.pick or deck.help:tabs.append(["esc","返回训练","down"])
	if "[/]" in raw and not deck.pick and not deck.help:
		tabs.append(["/","切到手动" if deck.split=="自动" else ("切到自动" if deck.split=="手动" else "自动 / 手动"),"compass"])
	if "[*]" in raw:
		tabs.append(["*","显示全部" if deck.list=="常用" else ("只看常用" if deck.list=="全部技能" else "常用 / 全部"),"scroll"])
	if "[_]" in raw:tabs.append(["_","看基础等级" if deck.level=="加成后" else ("看加成等级" if deck.level=="基础等级" else "基础 / 加成"),"star"])
	if "[!]" in raw and not deck.pick:
		tabs.append(["!",{"训练":"看经验开销","开销":"看训练目标","目标":"看经验占比"}.get(deck.stat,"切换"),"crystal"])
	if "[=]" in raw and not deck.pick and not deck.help:tabs.append(["=","设定目标","reticle"])
	if "[?]" in raw and not deck.pick:tabs.append(["?","训练指南" if deck.help else "查看说明","quill"])
	var width:=(W+10.)/maxf(tabs.size(),1.)
	for i in tabs.size():
		var tab:Array=tabs[i]
		_button(tab[1],tab[0],Rect2(i*width,0.,width-10.,62.),false,tab[2],21,Art.JADE if tab[0]=="=" else Art.GOLD)
	var first:=page*PAGE
	for i in mini(PAGE,deck.rows.size()-first):
		var row:Dictionary=deck.rows[i+first]
		var b:=Art.blank(_root,row.name,_press.bind(row.key,_version))
		b.set_meta("entry",row.name)
		b.draw.connect(_paint_entry.bind(b,row,_version))
		keys[row.key]=b
		Art.pos(b,(i%2)*645.,76.+floori(i/2.)*93.,631.,85.)
	var y:=rows*93.+84.
	var area:=Control.new()
	_root.add_child(area)
	area.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Art.pos(area,0.,y,W if _last_page()==0 else W-373.,62.)
	area.draw.connect(_paint_footer.bind(area,_version))
	if _last_page()>0:
		_button("上一页","prev",Rect2(W-360.,y,123.,61.)).disabled=page==0
		_button("下一页","next",Rect2(W-123.,y,123.,61.)).disabled=page==_last_page()
	var footer:="轻触技能切换训练、专注或暂停。专注时，分配给它的经验权重翻倍。"
	if deck.pick:footer="选定技能后输入目标等级。返回可取消，原有目标保留。"
	elif deck.help:footer="点技能查看原版详细说明，点「返回训练」继续调整。"
	if deck.level=="加成后":footer+="    青色等级含加成。"
	elif deck.level=="基础等级":footer+="    当前为基础等级。"
	game._menu_more_lbl.text=footer
	_root.draw.connect(_paint_page.bind(_root,y,_version))

func _paint_page(o:Control,y:float,stamp:int)->void:
	if stamp!=_version or _last_page()==0:return
	Art.middle(o,"%d / %d"%[page+1,_last_page()+1],Rect2(W-235.,y,110.,61.),23,Art.STRAW)

func _paint_footer(o:Control,stamp:int)->void:
	if stamp!=_version:return
	var text:="资质越高，升到同一等级需要的经验越少。"
	var emblem:="分配"
	match str(deck.stat):
		"训练":
			if deck.split=="自动":text="自动分配   ·   常用的技能会得到更多经验。"
			elif deck.split=="手动":text="手动分配   ·   开启的技能平分经验，专注项算两份。"
		"开销":
			text="提升一级所需的相对经验。数值越小，提升越快。"
			emblem="开销"
		"目标":
			text="达到目标后停止训练。点「设定目标」可修改或取消。"
			emblem="目标"
	if deck.pick:text="先选技能，再输入等级。目标最高为 27 级。"
	if deck.help:text="点技能阅读说明，查看详情不会切换训练。"
	if deck.note!="":text=deck.note
	Frame._metal(o,Rect2(Vector2.ZERO,o.size),9.,Color("102336"),Color("081521"))
	Lessons.symbol(o,emblem,Rect2(10.,7.,48.,48.))
	Art.write(o,text,Vector2(76.,40.),21,Art.ROSE if deck.note!="" else PAPER,o.size.x-91.)

func _paint_entry(o:Button,row:Dictionary,stamp:int)->void:
	if stamp!=_version:return
	var trained:bool=row.state!="-"
	var focused:bool=row.state=="*"
	var action:bool=deck.pick or deck.help
	var tint:Color=Art.GOLD if focused else (Art.JADE if trained else Color("95a8bd"))
	if action:tint=Art.GOLD if deck.pick else Color("9cd8ff")
	var rim:=tint if focused else Color(tint,.48 if trained or action else .30)
	var r:=Rect2(Vector2.ZERO,o.size).grow(-1.)
	var top:=Color("392b23") if focused else (Color("152c40") if trained else Color("152032"))
	if o.is_hovered() or o.button_pressed:
		top=top.lightened(.09)
		rim=tint
	Frame._metal(o,r,10.,rim,Color(rim,.51))
	Frame._metal(o,r.grow(-1.6),9.,top,Color("0b1623" if not focused else "201c21"))
	var mark:=Rect2(11.,10.,65.,65.)
	Lessons.symbol(o,row.name,mark,Color.WHITE if trained or action else Color(.68,.71,.77))
	o.draw_rect(mark,Color(tint,.7),false,1.2)
	if focused:Frame._star(o,Vector2(75.,12.),5.,10.,Art.GOLD)
	Art.write(o,row.name,Vector2(92.,36.),24,Art.PALE if trained or action else Art.MUTE,165.,HORIZONTAL_ALIGNMENT_LEFT,true)
	var value:=str(row.level)
	var sub:="等级 "+value
	Art.write(o,sub,Vector2(92.,65.),19,Art.JADE if row.bonus else Art.MUTE,93.)
	var apt:="资质 "+str(row.apt)+(" "+str(row.manual) if row.manual!="" else "")
	Art.write(o,apt,Vector2(188.,65.),18,Art.GOLD if row.manual!="" else Art.MUTE,116.)
	Frame._metal(o,Rect2(264.,13.,32.,29.),5.,Color(tint,.28),Color(tint,.10))
	Art.middle(o,row.key,Rect2(264.,11.,32.,31.),17,tint,true,false)
	var label:String={"训练":"分配","开销":"开销","目标":"目标"}[deck.stat]
	var num:=str(row.value)
	if num=="" or num=="--":num="未设" if deck.stat=="目标" else "—"
	var color:=tint if deck.stat=="训练" else (Color("90d6ff") if deck.stat=="开销" else Art.GOLD)
	var baseline:=35. if deck.stat=="训练" else 50.
	Art.write(o,label,Vector2(322.,baseline),19,Art.MUTE)
	Art.write(o,num,Vector2(379.,baseline),25,color,96.,HORIZONTAL_ALIGNMENT_RIGHT,true)
	if deck.stat=="训练":
		var share:=clampf(float(str(row.value).trim_suffix("%"))/100.,0.,1.)
		Frame._metal(o,Rect2(320.,49.,158.,12.),5.,Color("01080e"),Color("283345"))
		Art.gradient(o,Rect2(322.,51.,154.*share,8.),color.darkened(.49),color,true)
	var chip:=Rect2(499.,15.,117.,55.)
	var word:="专注" if focused else ("训练" if trained else "暂停")
	if action:word="设目标" if deck.pick else "说明"
	Frame._metal(o,chip,9.,Color(tint,.78 if trained or action else .38),Color(tint,.26))
	Frame._metal(o,chip.grow(-1.7),7.,Color("5a4026" if focused else "164048") if trained and not action else Color("152233"),Color("0b1220"))
	Art.middle(o,word,chip,22,tint)

static func ready_value(value:String)->bool:
	if not value.is_valid_float() or value.to_float()<0. or value.to_float()>27.:return false
	return "." not in value or (value.count(".")==1 and value.get_slice(".",1).length()<=1)

static func can_type(code:String,value:String,replace:bool)->bool:
	if replace or code=="erase":return true
	if code==".":return "." not in value and value.length()<5
	return value.length()<5 and ("." not in value or value.get_slice(".",1).is_empty())

func _number_pad()->void:
	var e:Dictionary=deck.edit
	var value:=str(e.value).replace(",",".")
	var valid:=ready_value(value)
	game._menu_title_lbl.text="设定目标    ·    "+str(e.name)
	game._menu_more_lbl.text="轻触数字可替换原有目标，支持小数。点「返回」放弃本次输入。"
	var canvas:=Control.new()
	_root.add_child(canvas)
	Art.pos(canvas,0.,0.,600.,359.)
	canvas.draw.connect(_paint_dial.bind(canvas,valid,_version))
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	for i in 12:
		var code:String=["1","2","3","4","5","6","7","8","9",".","0","erase"][i]
		var x:=636.+(i%3)*215.
		var y:=6.+floori(i/3.)*105.
		var digit:=_button("退格" if code=="erase" else code,code,Rect2(x,y,203.,94.),false,"",29 if code!="erase" else 24,Art.JADE if code in [".","erase"] else Art.GOLD)
		digit.disabled=not can_type(code,value,_replace)
	_button("确认清除" if _dial_once else "清除此项","clear",Rect2(9.,384.,279.,82.),false,"",24,Art.ROSE)
	_button("返回","esc",Rect2(309.,384.,279.,82.),false,"down",24)
	var commit:="确认目标"
	if valid and value.to_float()==0.:commit="确认清除目标"
	_button(commit,"commit",Rect2(636.,434.,633.,81.),true,"reticle",25).disabled=not valid

func _paint_dial(o:Control,valid:bool,stamp:int)->void:
	if stamp!=_version:return
	var e:Dictionary=deck.edit
	var rect:=Rect2(10.,5.,579.,345.)
	Art.panel(o,rect,Art.GOLD)
	var icon:=Rect2(41.,38.,132.,132.)
	Lessons.symbol(o,e.name,icon)
	o.draw_rect(icon,Art.GOLD,false,1.4)
	Art.write(o,e.name,Vector2(205.,78.),34,Art.PALE,346.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.write(o,"当前等级  "+str(e.level),Vector2(205.,131.),24,Art.MUTE,320.)
	var box:=Rect2(41.,190.,517.,79.)
	Frame._metal(o,box,10.,Color("030811"),Color("0e1e2f"))
	Frame._border(o,box,10.,Art.JADE if valid else Art.ROSE,1.6)
	Art.write(o,"训练目标",Vector2(61.,239.),25,Art.STRAW)
	var value:=str(e.value)
	Art.write(o,value if value!="" else "—",Vector2(257.,247.),43,Art.JADE if valid else Art.ROSE,273.,HORIZONTAL_ALIGNMENT_RIGHT,true)
	var note:="达到目标时停止训练，最高 27 级。"
	if not valid:note="请在 0 到 27 之间输入，例 5.5。"
	elif float(value.replace(",","."))==0.:note="目标设为 0 会取消这项训练目标。"
	Art.middle(o,note,Rect2(25.,277.,552.,54.),20,Art.MUTE if valid else Art.ROSE,false)

# Unknown layouts stay readable in full. Only expose literal, unique labels
# from the current screen. Never attach interpretations to unfamiliar values.
func plain_keys(lines:PackedStringArray)->void:
	if not current() or not game._active_ui_stack.is_empty() or lines.is_empty():return
	var roster:={}
	var dup:={}
	if game._input_mode==7:
		if "目标" not in lines[0] or not "清除选中目标" in "\n".join(lines):return
		for ch in "1234567890.":roster[ch]=ch
		roster["erase"]="退格"
		roster["commit"]="确定"
	elif game._input_mode==0 and ("技能" in lines[0] or "Skill" in lines[0]):
		var pattern:=RegEx.create_from_string(r"(?<!\S)([A-Za-z0-9])\s+[+*\-]\s+([\p{L}·/]+)")
		for line in lines:
			for m in pattern.search_all(line):
				var k:=m.get_string(1)
				if roster.has(k):dup[k]=true
				roster[k]=k+"  "+m.get_string(2)
	else:return
	if roster.is_empty():return
	_fingerprint=_source_hash()
	var grid:=GridContainer.new()
	grid.columns=5
	game._menu_vbox.add_child(grid)
	for code in roster:
		if dup.has(code):continue
		var b:=Art.action(grid,roster[code],_plain_key.bind(code,_version,game._input_mode),"",false,18)
		b.custom_minimum_size=Vector2(190.,54.)
		keys[code]=b

func _plain_key(k:String,stamp:int,mode:int)->void:
	if _version!=stamp or _fingerprint!=_source_hash() or not _live() or _busy() or game._input_mode!=mode:return
	if not keys.has(k) or not is_instance_valid(keys[k]) or not keys[k].is_visible_in_tree():return
	_sent=Time.get_ticks_msec()
	game._client.send_key(int({"erase":8,"commit":13}.get(k,k.unicode_at(0))))

const Gear=preload("res://scripts/ember_gear.gd")

func _loadout(name:String)->String:
	var p:Dictionary=game._p_state
	if name=="格斗":return "当前生命上限   %d     ·     力量   %d     ·     敏捷   %d"%[p.hp_max,p.str,p.dex]
	if name in ["盾牌","护甲","闪避"]:
		return "护甲   %d      闪避   %d      格挡   %d"%[p.ac,p.ev,p.sh]
	if name=="施法":
		return "魔力上限   %d      已掌握法术   %d"%[p.mp_max,p.haoke_spells.size()]
	var held:Dictionary=p.inv.get(str(int(p.weapon_index)),{})
	if not held.is_empty():
		var item:=Gear.profile(held)
		if Gear.Skills.get(item.skill,"")==name:
			return "当前主手   "+str(game._localize_hero_ids(Gear.name_only(item.name)))
	return "种族资质越高，升到同一级需要的经验越少。"

func explain(title:String)->bool:
	if not current() or game._active_ui_stack.is_empty() or game._active_ui_stack.back().get("type")!="describe-generic":return false
	var sheet:=reader.parse(game._client._crt_lines,game._client._crt_markup)
	if sheet.is_empty() or not sheet.help:return false
	for row in sheet.rows:
		if row.name!=title:continue
		var card:=Control.new()
		card.name="TrainingPortrait"
		card.mouse_filter=Control.MOUSE_FILTER_IGNORE
		card.custom_minimum_size=Vector2(915.,225.)
		game._menu_vbox.add_child(card)
		game._menu_shell.custom_minimum_size=Vector2(1024.,564.)
		game._menu_title_lbl.text=title+"    ·    技能说明"
		game._menu_more_lbl.text="阅读说明不消耗回合。点右上角返回技能列表。"
		card.draw.connect(_paint_info.bind(card,row,sheet.stat,_loadout(title)))
		return true
	return false

func _paint_info(o:Control,row:Dictionary,stat:String,extra:String)->void:
	var r:=Rect2(Vector2(1.,1.),o.size-Vector2(2.,14.))
	Frame._metal(o,r,13.,Color("244057"),Color("081425"))
	Frame._border(o,r,13.,Color("8ca49f"),1.35)
	var box:=Rect2(16.,16.,179.,179.)
	Lessons.symbol(o,row.name,box)
	o.draw_rect(box,Art.GOLD,false,1.8)
	var x:=227.
	var w:=(o.size.x-x-18.)/4.
	var num:=str(row.value)
	if num=="" or num=="--":num="未设" if stat=="目标" else "—"
	var status:="专注" if row.state=="*" else ("暂停" if row.state=="-" else "训练中")
	var labels:=["技能等级","资质",Lessons.STAT[stat],"当前状态"]
	var values:=[row.level,row.apt+(" "+row.manual if row.manual!="" else ""),num,status]
	for i in 4:
		var a:=x+i*w
		Art.middle(o,labels[i],Rect2(a,25.,w,36.),21,Art.MUTE,false)
		Art.middle(o,values[i],Rect2(a,65.,w,51.),30,Art.JADE if i==2 else Art.PALE)
		if i>0:o.draw_line(Vector2(a,26.),Vector2(a,106.),Color(Art.GOLD,.26),1.2)
	Art.thread(o,Vector2(x+7.,133.),o.size.x-x-43.,Art.BRASS)
	Art.middle(o,extra,Rect2(x+6.,145.,o.size.x-x-36.,44.),21,Art.STRAW)
