extends RefCounted
## Recover a public seed from a completed, matching DCSS report. The character
## archive and the native preferences always belong to DCSS. Never write either.
const REV:="0.34.1-6-g729204b"
const MAX_CODE:="18446744073709551615"
const NORMAL:="地牢爬行（标准模式）"
const CHALLENGE:="自定义种子模式"
const FOCUS:='<span class="fg0 bg0">'
const PLAIN:='<span class="fg15 bg0">'
enum {IDLE,PREFIX,NAME,MODE,DIALOG,FIELD,ECHO}
var confirmed:=""
var phase:=IDLE
var elapsed:=0.
var _id:=""
var _digits:=""
var _gen:=-1
var _focus:=false
var _field:=false

# A seed may be larger than INT64_MAX. Never pass it through int, JSON Number
# or float. Zero would silently request a fresh random map.
static func valid(code:Variant)->bool:
	if not code is String or code.is_empty() or code.length()>20 or code.begins_with("0"):return false
	for i in code.length():
		var n:int=code.unicode_at(i)
		if n<48 or n>57:return false
	return code.length()<20 or code<=MAX_CODE

static func from_report(header:String,page:Dictionary)->String:
	var lines:=header.replace("\r","").split("\n",true,19)
	if lines.size()<6:return ""
	var first:=lines[0].strip_edges()
	var suffix:=" version "+REV+" (webtiles) character file."
	var seeded:=first=="Seeded DCSS"+suffix
	if not seeded and first!="Dungeon Crawl Stone Soup"+suffix:return ""
	var line:=lines[2].strip_edges()
	if not line.begins_with("Game seed: "):return ""
	if seeded!=line.ends_with(" (custom seed)"):return ""
	var code:=line.trim_prefix("Game seed: ").trim_suffix(" (custom seed)")
	if not valid(code):return ""
	var hero:="%d %s the "%[int(page.score),str(page.name)]
	if not lines[4].strip_edges().begins_with(hero):return ""
	var count:=int(page.turn)
	var end:=" (%d %s)."%[count,"turn" if count==1 else "turns"]
	for i in range(5,mini(lines.size(),19)):
		var s:=lines[i].strip_edges()
		if s.begins_with("The game lasted ") and s.ends_with(end):return code
	return ""

static func read(page:Dictionary,folder:String)->String:
	if page.get("exit","")!="dead":return ""
	if page.get("map_rev","")==REV and valid(page.get("map_code")):return page.map_code
	var id:=str(page.get("name",""))
	var epoch:=int(page.get("end",0))
	if folder=="" or epoch<=0 or epoch>32503680000 or id.is_empty() or id.length()>32:return ""
	for ch in id:
		if not "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ".contains(ch):return ""
	# The core uses local end time to the second. Try a short, bounded window,
	# even in a folder with years of runs. Never guess from the last played file.
	var local:=epoch+int(Time.get_time_zone_from_system().bias)*60
	for skew in [0,-1,-2,-3,1]:
		var t:=Time.get_datetime_dict_from_unix_time(local+skew)
		var stamp:="%04d%02d%02d-%02d%02d%02d"%[t.year,t.month,t.day,t.hour,t.minute,t.second]
		var path:=folder.path_join("morgue-"+id+"-"+stamp+".txt")
		if not FileAccess.file_exists(path) or absi(int(FileAccess.get_modified_time(path))-epoch)>4:continue
		var f:=FileAccess.open(path,FileAccess.READ)
		if f==null:continue
		# The English header is ASCII and precedes the translated stat block.
		var header:=f.get_buffer(mini(f.get_length(),3072)).get_string_from_ascii()
		f.close()
		var code:=from_report(header,page)
		if not code.is_empty():return code
	return ""

# Drive the real startup menu. Each transition requires a specific native
# acknowledgement. Unrelated CRT patches, focus changes and old UI generations
# can never submit a seed. User input never controls a native key here.
func active()->bool:
	return phase!=IDLE

func reset()->void:
	phase=IDLE
	confirmed=""
	elapsed=0.
	_id=""
	_digits=""
	_gen=-1
	_focus=false
	_field=false

func begin(id:String,code:String,cl)->bool:
	if active() or id.length()<2 or not valid(code):return false
	reset()
	phase=PREFIX
	_id=id
	_digits=code
	# After a loss the CRT may already show the old name with the old
	# mode highlighted. Editing the name changes focus to the default.
	# Keep one character on screen before submitting the remaining keys.
	cl.send_key(21)
	cl.send_text(id.left(1))
	return true

func on_screen(cl)->void:
	if phase not in [PREFIX,NAME,MODE]:return
	var lines:PackedStringArray=cl._crt_markup
	if lines.size()<7 or not lines[0].contains(REV):return
	var name_line:=lines[3].strip_edges()
	if phase==PREFIX:
		if name_line.ends_with(PLAIN+_id.left(1)):
			phase=NAME
			cl.send_text(_id.substr(1))
		return
	if not name_line.ends_with(PLAIN+_id):return
	var normal:=lines[5].strip_edges()
	var seed:=lines[6].strip_edges()
	if normal.ends_with(PLAIN+NORMAL) and seed==FOCUS+CHALLENGE:
		if FileAccess.file_exists(str(cl.save_dir).path_join(_id+".cs")):return
		phase=DIALOG
		cl.send_key(13)
	elif phase==NAME and normal.ends_with(FOCUS+NORMAL) and seed==PLAIN+CHALLENGE:
		phase=MODE
		cl.send_key(-253) # CK_DOWN on the packaged Android core

func random_dialog()->void:
	# If a previous desktop run left its mode selector on Custom, the ordinary
	# lobby buttons still mean random. DCSS explicitly reserves zero for this.
	reset()
	_digits="0"
	phase=DIALOG

func on_dialog(m:Dictionary)->void:
	if phase!=DIALOG or m.get("type")!="seed-selection" or not str(m.get("title","")).contains(REV):return
	_gen=int(m.get("generation_id",-1))
	if _gen>=0:phase=FIELD

func on_state(m:Dictionary,cl)->void:
	if phase!=FIELD and phase!=ECHO:return
	if m.get("msg")!="ui-state-sync" or int(m.get("generation_id",-1))!=_gen:return
	if m.has("has_focus"):_focus=m.has_focus and m.get("widget_id")=="seed"
	if m.get("widget_id")!="seed":return
	if phase==FIELD:
		if m.get("text") is String and not m.get("from_webtiles",false):_field=true
		if not _focus or not _field:return
		phase=ECHO
		cl.send_raw({"msg":"ui_state_sync","generation_id":_gen,"widget_id":"seed","text":_digits})
	elif _focus and m.get("from_webtiles",false) and m.get("text")==_digits and int(m.get("cursor",-1))==_digits.length():
		var accepted:=_digits
		reset()
		confirmed=accepted
		cl.send_key(13)

func expired(dt:float)->bool:
	if not active():return false
	elapsed+=minf(dt,.25)
	return elapsed>5.
