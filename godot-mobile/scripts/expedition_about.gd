extends Control
## A read-only view of the installed release, credits and local save contents.
const Art=preload("res://scripts/ember_art.gd")
const REPOSITORY:="https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/v0.34.1-3D.Haoke.4"
const CREDITS:="res://assets/moonvault/credits.txt"
const PAGE_SIZE:=3550
var lobby:Control
var view:RichTextLabel
var buttons:Array[Button]=[]
var close:Button
var back_page:Button
var next_page:Button
var _mode:=0
var _page:=0
var _license:=""
var _bounds:Rect2
var _audit:=0

func mount(host:Control)->void:
	lobby=host
	name="AboutExpedition"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	view=RichTextLabel.new()
	view.add_theme_font_override("normal_font",Art.Semi)
	view.add_theme_font_size_override("normal_font_size",23)
	view.add_theme_color_override("default_color",Art.PALE)
	view.add_theme_constant_override("line_separation",9)
	view.bbcode_enabled=false
	view.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	view.focus_mode=Control.FOCUS_NONE
	add_child(view)
	close=Art.action(self,"返回",back,"",false,24)
	buttons.append(Art.action(self,"浩科工具站",_link.bind("https://www.haoke.org"),"",false,24))
	buttons.append(Art.action(self,"本版 3D 源码",_link.bind(REPOSITORY),"",false,24))
	buttons.append(Art.action(self,"开源许可",_licenses,"",false,24))
	buttons.append(Art.action(self,"存档校验",_fingerprint,"",false,24))
	buttons.append(Art.action(self,"检查更新" if lobby.updates else "更新说明",_manual,"",false,24,Art.JADE))
	back_page=Art.action(self,"上一页",_turn.bind(-1),"",false,23)
	next_page=Art.action(self,"下一页",_turn.bind(1),"",false,23)
	hide()
	resized.connect(_layout)
	_layout()

func _layout()->void:
	var box:=Vector2(1236.,712.)
	var pos:=((size-box)*.5).round()
	_bounds=Rect2(pos,box)
	Art.pos(view,pos.x+59.,pos.y+138.,box.x-117.,422.)
	Art.pos(close,_bounds.end.x-214.,pos.y+38.,157.,72.)
	for i in buttons.size():Art.pos(buttons[i],pos.x+56.+i*228.,_bounds.end.y-120.,211.,74.)
	Art.pos(back_page,pos.x+56.,_bounds.end.y-120.,211.,74.)
	Art.pos(next_page,_bounds.end.x-267.,_bounds.end.y-120.,211.,74.)
	queue_redraw()

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color(Art.INK,.89))
	Art.panel(self,_bounds)
	var start:=_bounds.position+Vector2(59.,86.)
	var title:String=["地牢爬行石汤 3D   ·   余烬远征","开源许可与致谢","本机存档校验","如何保留进度更新"][_mode]
	Art.write(self,title,start,37,Art.GOLD,-1.,HORIZONTAL_ALIGNMENT_LEFT,true)
	Art.thread(self,start+Vector2(0.,28.),864.)
	if _mode==1:
		Art.middle(self,"第 %d / %d 页"%[_page+1,_pages()],Rect2(_bounds.position.x+268.,_bounds.end.y-116.,700.,68.),25,Art.PALE)
	elif _mode==2:
		Art.middle(self,"校验只读取本机存档，不会上传或改写文件。",Rect2(_bounds.position.x+45.,_bounds.end.y-121.,1146.,68.),23,Art.JADE)

func _set_text(mode:int,body:String)->void:
	_audit+=1
	_mode=mode
	view.text=body
	view.scroll_to_line(0)
	for b in buttons:b.visible=mode==0
	back_page.visible=mode==1 and _page>0
	next_page.visible=mode==1 and _page+1<_pages()
	queue_redraw()

func present()->void:
	show()
	_set_text(0,"安卓 3D 正式版   "+str(ProjectSettings.get_setting("application/config/version"))+"     ·     浩科优化版\n\n"+
		"基于 Dungeon Crawl Stone Soup 0.34.1 改编，非官方原版。\n"+
		"原作 © 1997–2025 Linley Henzell、DCSS 开发团队及贡献者。\n"+
		"游戏采用 GPL-2.0-or-later 许可，按原样提供，无任何担保。\n"+
		"升级 10 大 3D 圣境、8 款高模怪物、10 种攻击特效，修复姿态与建角进图。\n\n"+
		("断网也能游玩。仅在大厅或手动检查时获取签名更新信息。\n" if lobby.updates else "支持离线游玩。本版通过安装包更新，不自动下载或上报游戏数据。\n")+
		"存档仅保存在本机。更新请直接覆盖安装，卸载或清除数据会丢失存档。")

func back()->void:
	if _mode!=0:present()
	else:
		hide()
		_license=""

func _manual()->void:
	if lobby.updates:lobby.updates.checkNow()
	else:
		_set_text(3,"适用于安卓 9 及以上的 64 位设备。\n\n"+
			"1. 在地牢内点右上角菜单，选择「存档退出」。\n"+
			"2. 可先用「关于」里的「存档校验」记下摘要。\n"+
			"3. 打开新版 3D 安装包，选择更新。保留原应用和数据。\n"+
			"4. 回到大厅点「继续」，或从「存档」中选择角色。\n\n"+
			"本应用包名   org.develz.crawl.haoke.slice3d\n"+
			"若安装时出现签名冲突，请停止操作。不要卸载原应用或清除数据。")

func _link(url:String)->void:
	if OS.shell_open(url)!=OK:_set_text(0,"无法打开浏览器。\n"+url)

func _licenses()->void:
	if _license=="":_license=FileAccess.get_file_as_string(CREDITS)
	_page=0
	_turn(0)

func _pages()->int:
	return maxi(ceili(float(_license.length())/PAGE_SIZE),1)

func _turn(amount:int)->void:
	_page=clampi(_page+amount,0,_pages()-1)
	_set_text(1,_license.substr(_page*PAGE_SIZE,PAGE_SIZE))

func _fingerprint()->void:
	# A stable, order-independent snapshot. Read one file per frame on request.
	# No filenames, credentials or hashes go over the network or into a log.
	var root:String=lobby.game._client.save_dir
	var folder:=DirAccess.open(root)
	if root.is_empty() or not folder:
		_set_text(2,"无法读取本机存档目录。")
		return
	var names:=PackedStringArray()
	for item in folder.get_files():
		if item.ends_with(".cs"):names.append(item)
	if names.is_empty():
		_set_text(2,"本机还没有可继续的旅程。")
		return
	_set_text(2,"正在读取 %d 份存档…"%names.size())
	var ticket:=_audit
	var hashes:=PackedStringArray()
	for f:String in names:
		await get_tree().process_frame
		if not is_visible_in_tree() or _mode!=2 or ticket!=_audit:return
		var digest:=FileAccess.get_sha256(root.path_join(f))
		if digest.length()!=64:
			_set_text(2,"部分存档暂时无法读取，请返回大厅后重试。")
			return
		hashes.append(digest)
	hashes.sort()
	var combined:="\n".join(hashes).sha256_text()
	_set_text(2,"共读取 %d 份地牢存档。\n\n"%hashes.size()+
		"本机存档内容摘要   ·   SHA-256\n"+combined.left(32)+"\n"+combined.substr(32)+"\n\n"+
		"直接覆盖安装后，在首次读档前核对两行摘要。两行都相同，表示存档内容一致。\n"+
		"继续游戏、存档退出或另开新局后，摘要会随存档内容改变。")
