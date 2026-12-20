extends RefCounted
## The CRT retains letter bindings, values, the active tab and the edited field.
## The percentages are deliberately not normalised by the front end.
const STEEL=preload("res://assets/ember/martial.png")
const ARCANE=preload("res://assets/ember/arcane.png")
const DODGE=preload("res://assets/ember/dodge.png")
const WEAPONS:=["格斗","锤与连枷","斧类","长柄武器","法杖","徒手搏击","投掷","短刃","长刃","远程武器","护甲","闪避","盾牌","潜行","分配","开销"]
const SCHOOLS:=["施法","咒法学","妖术学","召唤学","死灵学","锻造学","传送学","炼金学","火焰魔法","寒冰魔法","气系魔法","土系魔法","变形学","祈祷神力","魔具激发","目标"]
const STAT:={"训练":"经验占比","开销":"经验开销","目标":"训练目标"}
const ROW:=r"(?<!\S)([A-Za-z0-9])\s+([+*\-])\s+([\p{L}·/]+(?:\s+[&\p{L}/]+)*?)\s+(\d{1,2}(?:\.\d+)?)\s+"
const APT:=r"([+\-]?\d{1,2})(?:\s+(\+4))?(?=\s|$)"
const VALUE:={"训练":r"(?:(\d+%)\s+)?","开销":r"(?:(\d+(?:\.\d+)?|--)\s+)?","目标":r"(?:(--|[\d.,]{1,5})\s+)?"}
var _rx:={}
var _header:=RegEx.create_from_string(r"技能\s+等级\s+(训练|目标|开销)\s+资质")
var _bright:=RegEx.create_from_string(r'<span class="fg15 bg0">\s*([^<]+)')
var _has_key:=RegEx.create_from_string(r"(?<!\S)([A-Za-z0-9])\s+[+*\-]\s+[\p{L}]")
var _input:=RegEx.create_from_string(r'<span class="fg\d+ bg4">')
var _buff:=RegEx.create_from_string(r'<span class="fg10 bg0">\s*([A-Za-z0-9])\s+[+*\-]\s+')
var _caution:=RegEx.create_from_string(r'<span class="fg12 bg0">')

func _init()->void:
	for field in VALUE:_rx[field]=RegEx.create_from_string(ROW+VALUE[field]+APT)

static func symbol(o:CanvasItem,name:String,r:Rect2,mod:=Color.WHITE)->void:
	if name=="闪避":
		o.draw_texture_rect(DODGE,r,false,mod)
		return
	var tile:=WEAPONS.find(name)
	var sheet:Texture2D=STEEL
	if tile<0:
		tile=SCHOOLS.find(name)
		sheet=ARCANE
	if tile<0:
		tile=14
		sheet=STEEL
	var step:=sheet.get_size()*.25
	var region:=Rect2(Vector2(tile%4,floori(tile/4.))*step,step).grow(-3.)
	o.draw_texture_rect_region(sheet,r,region,mod)

static func _flag(active:Dictionary,first:String,second:String)->String:
	if active.has(first)==active.has(second):return ""
	return first if active.has(first) else second

func parse(lines:PackedStringArray,metadata:PackedStringArray)->Dictionary:
	if lines.is_empty():return {}
	var header:=_header.search(lines[0])
	if header==null:return {}
	var field:=header.get_string(1)
	var stat:RegEx=_rx[field]
	var rows:=[]
	var names:={}
	var binds:={}
	var options:={}
	var edit:={}
	var warning:=""
	var choices:=""
	for line in lines.size():
		var s:=lines[line]
		if s.strip_edges()=="" or line==0:continue
		var raw:=metadata[line] if line<metadata.size() else ""
		if "[" in s and "]" in s:
			choices+=s+"\n"
			for token in _bright.search_all(raw):options[token.get_string(1).strip_edges()]=true
			continue
		var markers:=_has_key.search_all(s)
		var pieces:=[]
		for at in markers.size():
			var finish:int=markers[at+1].get_start() if at+1<markers.size() else s.length()
			var cell:=stat.search(s,markers[at].get_start(),finish)
			if cell==null:return {}
			pieces.append(cell)
		if pieces.is_empty():
			if "Your training target must be 27 or below!" in s:warning="训练目标不能超过 27 级。"
			elif _caution.search(raw)!=null:warning=s.strip_edges().left(64)
			# Do not discard unknown or mastered entries, e.g. a special XP menu.
			elif "27 " in s or (_header.search(s)!=null):return {}
			continue
		var editing:=_input.search(raw)
		var x:=-1 if editing==null else DcssClient._strip_dcss_tags(raw.left(editing.get_end())).length()
		var bonus:={}
		for token in _buff.search_all(raw):bonus[token.get_string(1)]=true
		for m in pieces:
			var key:String=m.get_string(1)
			var name:String=m.get_string(3)
			if names.has(name) or binds.has(key):return {}
			names[name]=true
			binds[key]=true
			var row:={"key":key,"state":m.get_string(2),"name":name,"level":m.get_string(4),"value":m.get_string(5),"apt":m.get_string(6),"manual":m.get_string(7),"bonus":bonus.has(key)}
			if x>=m.get_end(4) and x<m.get_start(6):
				if field!="目标" or not edit.is_empty():return {}
				edit=row
			rows.append(row)
	if rows.is_empty() or rows.size()>52 or "[!]" not in choices:return {}
	# Blank spaces lose bg4 in WebTiles. A non-edited empty target is
	# always "--"; require exactly one blank in the native target picker.
	if field=="目标" and "[a-z]" in choices and "设定技能目标" in choices and edit.is_empty():
		for row in rows:
			if not row.value.is_empty():continue
			if not edit.is_empty():return {}
			edit=row
	rows.sort_custom(func(a,b):return _order(a.key)<_order(b.key))
	var result:={"stat":field,"rows":rows,"edit":edit,"note":warning,"switches":choices,
		"split":_flag(options,"自动","手动"),"list":_flag(options,"常用","全部技能"),
		"level":_flag(options,"加成后","基础等级"),"pick":"[a-z]" in choices and "设定技能目标" in choices,
		"help":"查看技能详情" in choices}
	return result

static func _order(k:String)->int:
	return "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789".find(k)
