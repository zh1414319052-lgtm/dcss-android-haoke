extends RefCounted
## A small local field journal. DCSS saves remain the sole authority.
## Snapshots are taken from public player packets and the visible scene, never
## by entering a command. Network deltas and repeated end messages may refer
## to the same turn; the last, fatal blow may have NO new turn number.
const Origins=preload("res://scripts/ember_origins.gd")
const Gear=preload("res://scripts/ember_gear.gd")
const Route=preload("res://scripts/ember_route.gd")
const Hold=preload("res://scripts/ember_grasp.gd")
const Sigils=preload("res://scripts/ember_sigils.gd")
const FILE:="user://ember_journal_v1.json"
const LIMIT:=18
const Index=preload("res://scripts/ember_bestiary.gd")
const Words=preload("res://scripts/ember_text.gd")
const MOBILE_HINT:="方向移动，撞敌攻击　·　中心等待　·　长按场景查看详情"
const WINDOWS:=7
const MAX_ACTIVE:=48
const MAX_SIZE:=3145728
var pages:Array=[]
var live:Dictionary={}
var book:Dictionary={}
var _kit_seen:Dictionary={}
var run:Dictionary={}
var frames:Array=[]
var lines:Array=[]
# Mid-turn hits arrive before the next decision packet. Keep them out of the
# decision timeline and retain the last known geometry for a terminal blow.
var _interim:Dictionary={}
var _hero_pos:=Vector2i.ZERO
var _terrain_key:=""
var _last_flushed:=0
var _dirty:=false
var _finished:=false
var _new_session:=false
var _first:=true
var _ready_to_capture:=false
var _stats:Dictionary={}
var _alerts:Array=[]
var _gain_turn:=-1
var _intent:=""
var _intent_turn:=-1
var _origin_key:=0
var _tally:=preload("res://scripts/ember_tally.gd").new()
const COMMANDS:={
	46:"原地等待",53:"休息",9:"迎战",111:"自动探索",44:"拾取",103:"拾取",100:"放下物品",60:"上行",62:"下行",
	102:"预备动作",112:"预备动作",70:"投掷或使用",118:"使用主手",122:"选择法术",90:"选择法术",-1:"点地行走",
	97:"使用能力",77:"记忆法术",113:"饮用药水",114:"阅读卷轴",86:"唤起物品",119:"更换主手",39:"切换武器",
	101:"穿戴装备",99:"卸下装备",79:"开门",67:"关门"
}
# dart and stone each encode several native ammo subtypes. Use the public
# Fire/Throw line for their names, never infer a subtype from the FX alone.
const SHOT_NAMES:={"net":"投网","arrow":"射击","bolt":"发射弩箭","javelin":"投掷标枪"}
const SHOTS:={"投网":"投网","标枪":"投掷标枪","回旋镖":"投掷回旋镖","飞镖":"投掷飞镖","石子":"投掷石子","大石块":"投掷大石块"}
const ITEM_VERBS:={"换上武器":"换上","穿上防具":"穿上","戴上饰品":"戴上","收起武器":"收起","脱下防具":"脱下","摘下饰品":"摘下","饮用":"饮用","阅读":"阅读","唤起":"唤起","拾取":"拾取","放下":"放下"}
const STEPS:=[Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP,Vector2i.RIGHT,Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]
const DIRECTIONS:=["西","南","北","东","西北","东北","西南","东南"]
var _at_turn:=-1
var _hinted:=false
var _start_count:=0
var writable:=true

func _init()->void:
	if not FileAccess.file_exists(FILE):return
	var source:=FileAccess.open(FILE,FileAccess.READ)
	if source==null or source.get_length()>MAX_SIZE:
		writable=false
		return
	var bytes:=source.get_length()
	var text:=source.get_as_text()
	source.close()
	var json:=JSON.new()
	if text.length()==0 or text.to_utf8_buffer().size()!=bytes or json.parse(text)!=OK:
		writable=false
		return
	var payload:Variant=json.data
	if not payload is Dictionary or not valid_int(payload.get("version"),1,2) or not payload.get("history") is Array or not payload.get("live") is Dictionary:
		writable=false
		return
	if payload.history.size()>LIMIT or payload.live.size()>MAX_ACTIVE:writable=false
	var old_layout:=int(payload.version)==1
	var kit_offset:=Index.NAMED if old_layout else Index.KIND_COUNT
	var leaf_count:=kit_offset+Index.KIT_COUNT
	var leaves:Variant=payload.get("book",{})
	if not leaves is Dictionary or leaves.size()>leaf_count:writable=false
	if leaves is Dictionary:
		var occupied:Dictionary={}
		for n in leaf_count:
			if not leaves.has(str(n)):continue
			var leaf:Variant=leaves[str(n)]
			if not _leaf_ok(leaf) or occupied.has(int(leaf.number)):
				writable=false
				continue
			occupied[int(leaf.number)]=true
			var id:=n if n<kit_offset else Index.KIND_COUNT+n-kit_offset
			book[str(id)]=leaf
		if leaves.size()!=book.size():writable=false
	var seen:Dictionary={}
	for entry in payload.history:
		if pages.size()>=LIMIT:break
		if _valid(entry,true) and not seen.has(entry.uid):
			if old_layout or not entry.has("opponent"):_upgrade(entry)
			if entry.exit!="dead" or entry.get("map_rev","")!=Route.REV or not Route.valid(entry.get("map_code")):
				entry.erase("map_code")
				entry.erase("map_rev")
			if not memory_ok(entry.get("echo")):entry.erase("echo")
			_clean_guide(entry.lines)
			pages.append(entry)
			seen[entry.uid]=true
		else:writable=false
	for id in payload.live:
		if live.size()>=MAX_ACTIVE:break
		var page:Variant=payload.live[id]
		if _valid(page,false) and page.name==id and not seen.has(page.uid):
			page.erase("map_code")
			page.erase("map_rev")
			if not memory_ok(page.get("echo")):page.erase("echo")
			_clean_guide(page.lines)
			live[id]=page
			seen[page.uid]=true
		else:writable=false
	if old_layout:_restore_sightings()
	var records:Variant=payload.get("records",{})
	if records is Dictionary:
		for i in range(-1,Origins.ROLES.size()):
			if not records.has(str(i)):continue
			var item:Variant=records[str(i)]
			if item is Dictionary and valid_int(item.get("score"),0,9007199254740991) and valid_int(item.get("depth"),0) and valid_int(item.get("xl"),0):_stats[str(i)]=item
		if _stats.size()!=records.size():writable=false
	else:writable=false
	var count:Variant=payload.get("started",0)
	if valid_int(count,0,99999999):_start_count=int(count)
	else:writable=false

func _restore_sightings()->void:
	# V1 used 32..71 for equipment. Rebuild named sightings exclusively from
	# recorded visible foes, never from a report, invisible cell or bestiary.
	var archive:Array=pages+live.values()
	archive.sort_custom(func(a:Dictionary,b:Dictionary):return int(a.begin)<int(b.begin))
	for entry in archive:
		for frame in entry.tape:
			for foe in frame.foes:
				var n:=Index.foe_id(foe[2])
				if n<Index.NAMED or book.has(str(n)):continue
				var at:=str(frame.at)
				if at.begins_with("D") and at.substr(1).is_valid_int():at="地牢第 %d 层"%int(at.substr(1))
				book[str(n)]={"name":str(entry.name).left(42),"place":at,"turn":int(frame.turn),"uid":str(entry.uid).left(84),"number":book.size()+1}

static func _leaf_ok(entry:Variant)->bool:
	if not entry is Dictionary or not valid_int(entry.get("number"),1,Index.KIND_COUNT+Index.KIT_COUNT) or not valid_int(entry.get("turn"),0):return false
	if not entry.get("place") is String or not entry.get("uid") is String or not entry.get("name") is String:return false
	return entry.place.length()<=66 and not entry.name.is_empty() and entry.name.length()<=42 and not entry.uid.is_empty() and entry.uid.length()<=84

# Only carry an adversary from a confirmed fatal line and the player's view.
static func opponent(page:Dictionary)->int:
	if page.get("exit")!="dead" or not page.get("tape") is Array:return -1
	var n:=int(Words.fatal(str(page.get("original",""))).n)
	if n<0:return -1
	for frame in page.tape:
		for foe in frame.foes:
			if Index.foe_id(foe[2])==n:return n
	return -1

static func _upgrade(entry:Dictionary)->void:
	entry["opponent"]=opponent(entry)
	if entry.exit!="dead":return
	var part:=Words.fatal(entry.original)
	if "」" in entry.cause and (part.n>=0 or "葬身火海" in entry.cause or "生命耗尽" in entry.cause):
		var revised:=str(entry.cause).get_slice("」",0)+"」"+str(part.phrase)+"。"
		entry.report=str(entry.report).replace(entry.cause,revised)
		entry.cause=revised
	var words:=Words.new()
	for line in entry.lines:line[1]=words.public_line(line[1])
	entry.tip=_advice(entry)[0]

func last_foe()->int:
	if pages.is_empty() or pages[0].exit!="dead":return -1
	var n:=int(pages[0].get("opponent",-1))
	return n if n>=0 and n<Index.KIND_COUNT and book.has(str(n)) and opponent(pages[0])==n else -1

static func valid_int(value,lo:=-2147483648,hi:=2147483647)->bool:
	if typeof(value) not in [TYPE_FLOAT,TYPE_INT]:return false
	return is_finite(float(value)) and value>=lo and value<=hi and float(value)==floorf(float(value))

static func _valid(page,ended:bool)->bool:
	if not page is Dictionary:return false
	for key in ["name","uid","species","title","place","gear","milestone","weapon","why"]:
		if not page.get(key) is String or page[key].length()>256:return false
	for k in ["opponent","rival"]:
		if page.has(k) and not valid_int(page[k],-1,Index.KIND_COUNT-1):return false
	if not ended and (page.has("exit") or page.has("previous") or page.has("score")):return false
	if page.has("sigil") and (not page.sigil is String or page.sigil.length()>72):return false
	if page.has("growth") and (not page.growth is String or page.growth.length()>52):return false
	if page.has("look") and (not page.look is String or page.look.length()>64):return false
	if page.has("max_mp") and not valid_int(page.max_mp,0):return false
	if page.has("rival_seen") and not page.rival_seen is bool:return false
	if page.has("rematch_turn") and not valid_int(page.rematch_turn,-1):return false
	for key in ["role","turn","depth","peak","xl","floor","gold","slain","finds","load_at","hp","max_hp","runes","icon"]:
		if not valid_int(page.get(key)):return false
	if page.uid.is_empty() or not valid_int(page.get("begin"),0,9007199254740991) or page.xl<1 or page.peak<page.xl:return false
	if page.turn<0 or page.max_hp<1 or page.icon< -1 or page.icon>99:return false
	if page.role< -1 or page.role>=Origins.ROLES.size() or page.name=="" or not page.get("tape") is Array or not page.get("lines") is Array:return false
	if page.tape.size()>WINDOWS or page.lines.size()>20:return false
	for frame in page.tape:
		if not frame is Dictionary or not frame.get("cells") is String or frame.cells.length()!=81 or not frame.get("foes") is Array or not frame.get("at") is String:return false
		for k in ["hp","max","mp","turn","x","y","near","poison"]:
			if not valid_int(frame.get(k)):return false
		if frame.has("grip") and not valid_int(frame.grip,1,Hold.HANDS):return false
		if frame.has("action") and (not frame.action is String or frame.action.length()>16):return false
		if frame.foes.size()>28 or frame.at.length()>32 or frame.max<1 or frame.turn<0:return false
		for foe in frame.foes:
			if not foe is Array or foe.size()!=3 or not valid_int(foe[0],-256,256) or not valid_int(foe[1],-256,256) or not foe[2] is String or foe[2].length()>48:return false
	for text in page.lines:
		if not text is Array or text.size()!=2 or not text[1] is String or text[1].length()>178 or not valid_int(text[0],0):return false
	if ended:
		if page.get("exit","") not in ["dead","won","bailed out","quit"]:return false
		for key in ["cause","tip","record","report","original"]:
			if not page.get(key) is String or page[key].length()>(5200 if key in ["report","original"] else 300):return false
		for key in ["score","end","alt"]:
			if not valid_int(page.get(key),0,9007199254740991):return false
		if page.alt<0 or page.alt>=6:return false
	return true

func _persist()->void:
	if not _dirty or not writable:return
	for entry in pages:
		if not _valid(entry,true):
			writable=false
			return
	for id in live:
		if not _valid(live[id],false) or live[id].name!=id:
			writable=false
			return
	var output:={"version":2,"history":pages,"live":live,"records":_stats,"started":_start_count,"book":book}
	var content:=JSON.stringify(output)
	if content.to_utf8_buffer().size()>MAX_SIZE:
		writable=false
		return
	var file:=FileAccess.open(FILE+".pending",FileAccess.WRITE)
	if file==null:
		writable=false
		return
	file.store_string(content)
	file.flush()
	var ok:=file.get_error()==OK
	file.close()
	if not ok or DirAccess.rename_absolute(ProjectSettings.globalize_path(FILE+".pending"),ProjectSettings.globalize_path(FILE))!=OK:
		writable=false
		return
	_dirty=false

func flush()->void:
	if not run.is_empty() and not _finished:
		run.tape=frames
		run.lines=lines
		live[run.name]=run
		_last_flushed=int(run.turn)
		_dirty=true
		while live.size()>MAX_ACTIVE:
			var stale:=""
			for id in live:
				if id!=run.name and (stale=="" or live[id].begin<live[stale].begin):stale=id
			if stale=="":break
			live.erase(stale)
	_persist()

func reset()->void:
	_tally.clear()
	run={}
	frames=[]
	_interim={}
	lines=[]
	_terrain_key=""
	_ready_to_capture=false
	_last_flushed=0
	_finished=false
	_first=true
	_alerts.clear()
	_gain_turn=-1
	_intent=""
	_intent_turn=-1
	_origin_key=0
	_at_turn=-1
	_hinted=false
	_kit_seen.clear()

func discover(n:int)->void:
	if not Index.allowed(n) or not active() or book.has(str(n)):return
	book[str(n)]={"place":place_string(run).left(66),"name":str(run.name).left(42),"turn":int(run.turn),"uid":run.uid,"number":book.size()+1}
	_dirty=true

func note_kit(inv:Dictionary)->void:
	if not active():return
	for item:Dictionary in inv.values():
		if int(item.get("quantity",1))<=0 or str(item.get("name","")).is_empty():continue
		var key:=Gear.fingerprint(item)
		if _kit_seen.has(key):continue
		if _kit_seen.size()>128:_kit_seen.clear()
		_kit_seen[key]=true
		discover(Index.id_of_kit(Gear.profile(item)))

func new_entries(uid:String)->Array[int]:
	var ids:Array[int]=[]
	for k:String in book:
		if book[k].uid==uid:ids.append(int(k))
	ids.sort_custom(func(a:int,b:int):return int(book[str(a)].number)>int(book[str(b)].number))
	return ids

func record_for(role:int)->Dictionary:
	return _stats.get(str(role),{"depth":0,"score":0,"xl":0})

# Only a small summary of the chosen loss is carried into a seeded challenge.
# A replay never copies inventory, map cells or monster state into the live world.
static func memory_ok(row)->bool:
	if not row is Dictionary or row.size()!=10:return false
	for key in ["score","depth","peak","turn"]:
		if not valid_int(row.get(key),0,9007199254740991 if key=="score" else 2147483647):return false
	if not valid_int(row.get("role"),-1,Origins.ROLES.size()-1) or not valid_int(row.get("foe"),-1,Index.KIND_COUNT-1):return false
	if not valid_int(row.get("x"),-2048,2048) or not valid_int(row.get("y"),-2048,2048):return false
	return row.get("at") is String and row.at.length()<=32 and row.get("seen") is bool

static func challenge(row:Dictionary)->Dictionary:
	if row.get("exit","")!="dead" or row.get("map_rev","")!=Route.REV or not Route.valid(row.get("map_code")):return {}
	var frame:Dictionary=row.tape.back() if not row.tape.is_empty() else {}
	var memory:={"role":int(row.role),"score":int(row.score),"depth":int(row.depth),"peak":int(row.peak),"turn":int(row.turn),
		"foe":opponent(row),"at":str(frame.get("at","")),"x":int(frame.get("x",0)),"y":int(frame.get("y",0)),"seen":false}
	return {"code":row.map_code,"memory":memory} if memory_ok(memory) else {}

func begin(p:Dictionary,role:int,fresh:bool,look:="",memory:Dictionary={})->void:
	reset()
	var id:=str(p.name)
	if id=="":return
	var restored:bool=not fresh and live.has(id) and int(live[id].turn)<=int(p.turn) and live[id].species==p.species
	if restored:
		run=live[id]
		frames=run.tape
		lines=run.lines
		_hinted=int(p.turn)>0
	else:
		var epoch:=Time.get_unix_time_from_system()
		run={"uid":str(int(epoch*1000.))+"-"+str(Time.get_ticks_usec()),"name":id,"role":role,"begin":int(epoch),
			"load_at":int(p.turn),"species":str(p.species),"title":str(p.title),"place":str(p.place),
			"turn":int(p.turn),"floor":int(p.depth),"peak":int(p.xl),"depth":0,"xl":int(p.xl),"gold":int(p.gold),
			"runes":int(p.haoke_runes),"hp":int(p.hp),"max_hp":int(p.hp_max),"slain":0,"finds":0,
			"gear":"","icon":-1,"milestone":"","weapon":"","why":"","tape":[],"lines":[]}
	_new_session=fresh and int(p.turn)==0
	if not look.is_empty():run["look"]=look.left(64)
	if _new_session:
		_start_count=mini(_start_count+1,99999999)
		run["rival"]=last_foe()
		if memory_ok(memory):
			run["echo"]=memory.duplicate(true)
			run["rival"]=int(memory.foe) if book.has(str(int(memory.foe))) else -1
		run["rival_seen"]=false
		run["rematch_turn"]=-1
	stat(p)
	note_kit(p.inv)
	flush()

func active()->bool:
	return not run.is_empty() and not _finished

func stat(p:Dictionary)->void:
	if not active() or p.name!=run.name:return
	if not _first:
		if int(p.xl)>int(run.peak):
			var level:="升至 %d 级" % int(p.xl)
			if _gain_turn==int(p.turn) and run.get("growth","")!="":level+="    ·    "+run.growth
			_gain_turn=-1
			run.milestone=level
			var prev_hp:=int(run.max_hp)
			var prev_mp:=int(run.get("max_mp",p.mp_max))
			var hp:="生命上限 %d → %d"%[prev_hp,int(p.hp_max)] if prev_hp!=int(p.hp_max) else "生命上限 %d"%prev_hp
			var mp:="魔力上限 %d → %d"%[prev_mp,int(p.mp_max)] if prev_mp!=int(p.mp_max) else "魔力上限 %d"%prev_mp
			_alerts.append(["level",level,hp+"    ·    "+mp])
		if int(p.haoke_runes)>int(run.runes):
			run.milestone="已取得 %d 枚符文" % int(p.haoke_runes)
			_alerts.append(["level","符文入手",run.milestone])
		if p.branch_code=="D" and int(p.depth)>maxi(int(run.depth),1):
			run.milestone="踏入地牢第 %d 层" % int(p.depth)
			var best:=int(record_for(int(run.role)).depth)
			var reason:="比前几局走得更深" if best>0 and best+1==int(p.depth) else "记住上行楼梯的位置，危险时原路撤离。"
			if run.has("echo"):
				var prior:=int(run.echo.depth)
				reason="走得比上次更远了。上次最深到第 %d 层。"%prior if prior>0 and int(p.depth)==prior+1 else "记住上行楼梯的位置，危险时原路撤离。"
			_alerts.append(["floor",run.milestone,reason])
	run.title=str(p.title)
	run.turn=int(p.turn)
	run.floor=int(p.depth)
	run.place=str(p.place)
	if p.branch_code=="D":run.depth=maxi(int(run.depth),int(p.depth))
	run.xl=int(p.xl)
	run.peak=maxi(int(p.xl),int(run.peak))
	run.hp=int(p.hp)
	run.max_hp=maxi(1,int(p.hp_max))
	run["max_mp"]=maxi(0,int(p.mp_max))
	run.gold=int(p.gold)
	run.runes=int(p.haoke_runes)
	var weapon:Dictionary=p.inv.get(str(int(p.weapon_index)),{})
	run.weapon=str(Gear.profile(weapon).name) if not weapon.is_empty() else ""
	_first=false

func growth(text:String,turn:int)->void:
	if not active():return
	run["growth"]=text
	_gain_turn=turn
	on_line(text,turn,11)
	for alert in _alerts:
		if alert[0]=="level" and alert[1].begins_with("升至"):
			_gain_turn=-1
			alert[1]+="    ·    "+text
			run.milestone=alert[1]
			return

func note_gear(item:Dictionary,found:bool)->void:
	if not active():return
	if found:
		run.finds+=1
	run.gear=str(item.name).left(100)
	run.icon=int(item.icon)
	run.why="发现" if found else "换上"

func on_fx(fx:Dictionary,world:Node)->void:
	if not active():return
	var kind:=str(fx.get("kind",""))
	if bool(fx.get("player",false)) and _intent_turn==int(run.turn) and not _intent.is_empty():
		if kind=="ranged_hit" and _origin_key in [9,70,102,112,118]:
			var projectile:=str(fx.get("proj",""))
			if projectile in ["dart","stone"]:
				if _intent not in SHOTS.values():_intent="远程攻击"
			else:_intent=SHOT_NAMES.get(projectile,_intent)
		elif kind=="melee_hit" and _origin_key in [9,118]:
			_intent="近战攻击"
		elif kind=="melee_hit" and _intent.begins_with("向") and not _intent.ends_with("攻击"):
			_intent+="攻击"
	if kind=="kill" and bool(fx.get("player",false)):
		var at:=Vector2i(int(fx.get("x",-1)),int(fx.get("y",-1)))
		for claim in _tally.hit(world,at,int(run.turn)):_credit(claim[0],int(claim[1]))

func _credit(who:String,turn:int)->void:
	run.slain+=1
	var n:=Index.foe_id(who)
	if n>=0 and n==int(run.get("rival",-1)) and int(run.get("rematch_turn",-1))<0:
		run["rematch_turn"]=turn
		run["rival_seen"]=true
		run.milestone="再战得胜 · "+Index.NAMES[n]
		_alerts.append(["rematch","这一次，你赢了","再遇"+Index.NAMES[n]+"，你闯过了上次的难关。",{"enemy":n}])
	elif int(run.slain)==1:
		run.milestone="首次击败"+who
		_alerts.append(["victory","击败"+who,"先确认四周安全，再检查脚下的战利品。",{"enemy":n}])

static func _clean_guide(rows:Array)->void:
	# Old records may mix a welcome hint and a real discovery on the same line.
	for i in range(rows.size()-1,-1,-1):
		var text:=str(rows[i][1]).replace(MOBILE_HINT,"").strip_edges()
		if text.is_empty():rows.remove_at(i)
		else:rows[i][1]=text

func on_line(semantic:String,turn:int,channel:int)->void:
	if not active() or semantic=="" or turn<0:return
	if channel==17:
		for claim in _tally.receipt(semantic,turn):_credit(claim[0],int(claim[1]))
		return
	if _intent_turn==turn and _origin_key in [9,70,102,112,118]:
		if (channel==2 and semantic.begins_with("投掷　")) or (channel==0 and semantic.begins_with("你投掷")):
			_intent="投掷"
			for name:String in SHOTS:
				if name in semantic:
					_intent=SHOTS[name]
					break
	if channel not in [0,3,4,5,6,7,8,9,10,11,22]:return
	var text:=semantic.strip_edges().replace("* * *","").replace(MOBILE_HINT,"").strip_edges()
	if text=="" or text.length()>150 or "查看指令" in text or "地图种子" in text or "欢迎" in text or "游戏种子" in text:return
	if lines.size()>0 and lines.back()[1]==text and int(lines.back()[0])==turn:return
	lines.append([turn,text.left(105)])
	while lines.size()>18:lines.pop_front()

static func place_string(page:Dictionary)->String:
	return Origins.place_string(page)

static func tile(c:Dictionary)->String:
	if int(c.get("hv",0))!=2:return " "
	var feature:=str(c.get("hf","unseen"))
	if feature=="unseen":return " "
	if "wall" in feature or "rock" in feature or "tree" in feature:return "#"
	if "door" in feature:return "+"
	if feature=="lava":return "v"
	if feature in ["water_deep","sea_edge"]:return "~"
	if "stairs" in feature or "branch" in feature:return "="
	return "."

# A command belongs to the decision it started from. Attach only after time
# advanced, or on a terminal event at the same turn. Free menus are excluded.
func note_request(code:int,turn:int,forced:=false,w:Node=null)->void:
	if not active():return
	_tally.clear()
	_intent_turn=turn
	_origin_key=code
	_intent=COMMANDS.get(code,"")
	var movement:=code+96 if forced else code
	if _intent.is_empty() and movement>=97 and movement<=122:
		var i:="hjklyubn".find(String.chr(movement))
		if i<0:return
		# Use visible intent at key-down, not the later motion or damage event:
		# misses and zero-damage swings have no melee_hit packet.
		var attack:=forced
		if not forced and w!=null:
			var grid:Vector2i=w._dcss_grid+STEPS[i]
			var mid:int=w.get_live_monster_id_at_grid(grid)
			if mid!=0 and w._monsters.has(mid):
				attack=Index.hostile_in_view(w,mid,w._monsters[mid])
		_intent="向"+DIRECTIONS[i]+("攻击" if attack else "")

# Record the choice at the point the native action is requested. Never
# serialize a free menu, a cancel, a description or the target preview.
# Leave the pending label on the previous decision until time advances.
func note_choice(verb:String,label:String,turn:int)->void:
	if not active() or _intent_turn!=turn or turn!=int(run.turn):return
	if verb=="发动":
		if _origin_key!=97:return
	elif verb not in ITEM_VERBS or _origin_key not in [105,119,113,114,86,101,99,100,103,44]:return
	var what:=Gear.name_only(label).get_slice("\n",0).strip_edges()
	if verb in ["阅读","饮用"] and " " in what and what.left(1).is_valid_int() and what.get_slice(" ",0).is_valid_int():
		# The menu count is a stack size. This choice spends one item.
		what=what.substr(what.find(" ")+1).strip_edges()
	if what=="" or "<" in what or ">" in what:return
	var prefix:String=ITEM_VERBS.get(verb,verb)
	var move:=prefix+(" " if what.unicode_at(0)<128 else "")+what
	_intent=move if move.length()<=16 else move.left(15)+"…"

func note_loot(item:Dictionary,n:int)->void:
	# The inventory delta can be part of the turn increment packet itself.
	if not active() or _origin_key not in [44,103] or _intent!="拾取" or n<=0:return
	if n>1:
		_intent="拾取多件装备"
		return
	var title:=Gear.name_only(str(item.get("name","")))
	if title!="":
		var txt:="拾取 "+title
		_intent=txt if txt.length()<=16 else txt.left(15)+"…"

func note_order(verb:String,turn:int)->void:
	if not active() or _origin_key!=116 or _intent_turn!=turn or turn!=int(run.turn):return
	_intent=verb.left(16)

func note_cast(spell:String,turn:int)->void:
	if not active() or turn!=_intent_turn or _intent!="选择法术" or spell.is_empty():return
	_intent="施放"+spell.left(14)

func _bind_request(terminal:=false)->void:
	if _intent.is_empty() or frames.is_empty():return
	if int(run.turn)<=_intent_turn and not terminal:return
	if int(frames.back().turn)==_intent_turn:frames.back()["action"]=_intent
	_intent=""

static func decision(page:Dictionary,i:int)->String:
	var tape:Array=page.get("tape",[])
	if i<0 or i>=tape.size():return ""
	var step:Dictionary=tape[i]
	if i==tape.size()-1 and page.get("exit","")=="dead" and int(step.get("hp",1))<=0:
		if i==0:return ""
		var prior:Dictionary=tape[i-1]
		if int(step.turn)-int(prior.turn) not in [0,1]:return ""
		step=prior
	# Archives can predate action capture. Never fill a gap from a log
	# message or infer an input from two snapshots with similar positions.
	return str(step.get("action","")).strip_edges()

static func waits(page:Dictionary,i:int)->int:
	var n:=0
	while i>=0 and i<page.tape.size():
		var frame:Dictionary=page.tape[i]
		if int(frame.near)<1 or frame.get("action","")!="原地等待":break
		if i<page.tape.size()-1 and int(page.tape[i+1].turn)-int(frame.turn)>1:break
		n+=1
		i-=1
	return n

func capture(p:Dictionary,w:Node,force:=false,resolving:=false)->void:
	if not active() or p.name!=run.name or str(p.name)=="" or w.cells.is_empty():return
	var pos:Vector2i=w._dcss_grid
	if int(w.cells.get(pos,{}).get("hv",0))!=2:return
	var turn:=int(p.turn)
	_bind_request()
	var place:=str(p.branch_code)+str(int(p.depth))
	var grip:=Hold.read(p.get("statuses",[]))
	if not force and turn==_at_turn and _hero_pos==pos and _terrain_key==place and not frames.is_empty():
		var prev_frame:Dictionary=frames.back()
		if int(prev_frame.get("grip",0))==grip and int(prev_frame.hp)==int(p.hp) and int(prev_frame.mp)==int(p.mp):return
	_hero_pos=pos
	_terrain_key=place
	_at_turn=turn
	var cells:=""
	for dy in range(-4,5):
		for dx in range(-4,5):cells+=tile(w.cells.get(pos+Vector2i(dx,dy),{}))
	var foes:=[]
	var near:=0
	var rival:=int(run.get("rival",-1))
	var spotted:=false
	var rival_actor:=0
	var rival_distance:=99
	var nearest:=99
	var shown:=-1
	var shown_actor:=0
	for mid in w._monsters:
		var md:Dictionary=w._monsters[mid]
		if not Index.hostile_in_view(w,mid,md):continue
		var delta:Vector2i=md.grid-pos
		var dist:=maxi(absi(delta.x),absi(delta.y))
		if dist<=1:near+=1
		var n:=Index.foe_id(str(md.zh))
		discover(n)
		if n>=0 and n==rival and dist<rival_distance:
			spotted=true
			rival_distance=dist
			rival_actor=int(mid)
		if dist<nearest:
			nearest=dist
			shown=n
			shown_actor=int(mid)
		if foes.size()<28:foes.append([delta.x,delta.y,str(md.zh).left(22)])
	var frame:={"turn":turn,"x":pos.x,"y":pos.y,"at":place,"hp":maxi(int(p.hp),0),"max":maxi(int(p.hp_max),1),"mp":int(p.mp),
		"poison":int(p.poison_survival),"cells":cells,"foes":foes,"near":near}
	if grip>0:frame["grip"]=grip
	if not frames.is_empty() and int(frames.back().turn)==turn:
		if resolving or (int(frames.back().hp)!=frame.hp and int(frames.back().hp)>0):
			_interim=frame
			return
		frames[frames.size()-1]=frame
	else:frames.append(frame)
	_interim={}
	while frames.size()>WINDOWS:frames.pop_front()
	if not _ready_to_capture:
		_ready_to_capture=true
		if _new_session:
			var prompt:="点「探索」自动找路，遇敌时会停下。"
			if _start_count>1:prompt="找到下行楼梯，前往地牢第 2 层。"
			var prev:=int(record_for(int(run.role)).depth)
			if prev>=2:prompt="此前走到地牢第 %d 层，留条退路再深入。" % prev
			if rival>=0:prompt="上局败给了"+Index.NAMES[rival]+"。这次，换个打法试试。"
			if run.has("echo"):
				prompt="上次走到地牢第 %d 层。换条路试试。"%int(run.echo.depth)
				if rival>=0:prompt="上次败给了"+Index.NAMES[rival]+"，留意退路。"
				_alerts.append(["arrive","同图再战   ·   "+Origins.caption(p.name),prompt])
			else:_alerts.append(["arrive",Origins.caption(p.name),prompt])
	if spotted and not run.get("rival_seen",false) and int(run.get("rematch_turn",-1))<0:
		_hinted=true
		run["rival_seen"]=true
		var nudge:=str(Index.FOES[rival][0])
		if rival==6 and str(Sigils.chosen(p,run).get("en",""))=="Foxfire":
			nudge="留出让狐火绕行的空地"
		_alerts.append(["encounter","再遇"+Index.NAMES[rival],nudge,{"enemy":rival,"rematch":true,"actor":rival_actor}])
	elif not _hinted and not foes.is_empty() and int(run.role)>=0 and turn<=80:
		_hinted=true
		var first_tip:=str(Origins.ROLES[int(run.role)].hint)
		if shown==6 and str(Sigils.chosen(p,run).get("en",""))=="Foxfire":
			first_tip="在开阔处放狐火，别等球蟒贴身"
		_alerts.append(["encounter","初遇",first_tip,{"enemy":shown,"actor":shown_actor}])
	if turn-_last_flushed>=48:flush()

func has_alerts()->bool:
	return not _alerts.is_empty()

func alerts()->Array:
	var pending:=_alerts
	_alerts=[]
	return pending

func _closing_frame()->void:
	if frames.is_empty():return
	_bind_request(true)
	var last:Dictionary=frames.back()
	if int(last.hp)<=0:return
	# A lethal hit is delivered before the teardown player packet. Record it
	# as a second state of this turn, never as a fictitious extra action.
	var closing:Dictionary=(_interim if not _interim.is_empty() and int(_interim.turn)==int(run.turn) else last).duplicate(true)
	closing.erase("action")
	closing.hp=0
	closing.turn=int(run.turn)
	frames.append(closing)
	while frames.size()>WINDOWS:frames.pop_front()

static func _advice(page:Dictionary)->Array:
	var role:=int(page.role)
	var who:=0 if role!=0 else 3
	match str(page.exit):
		"won":return ["你已经带着宝珠回来了。下一次，可以试着换一种出身。",3 if role!=3 else 2]
		"bailed out":return ["你平安离开了地牢。下次试试下行楼梯，继续寻找符文。",4 if role!=4 else 1]
		"quit":return ["想换个节奏？远程可以先出手，盾战更适合稳步探索。",who]
		"disconnect":return ["本次连接中断。回到大厅，检查原版存档是否仍在。",who]
	var final:Dictionary=page.tape.back() if not page.tape.is_empty() else {}
	var previous:=final
	if page.tape.size()>=2:previous=page.tape[page.tape.size()-2]
	var near:=maxi(int(final.get("near",0)),int(previous.get("near",0)))
	var caught:=int(previous.get("grip",0))>0
	if caught and previous.get("action","")=="原地等待" and int(previous.get("poison",-1))!=0:
		if role==2:return ["被缠住后，你选择了等待。试试朝空地挣脱。下次在开阔处先放狐火。",0]
		return ["最后一次等待时你已被缠住。可以朝空地尝试挣脱，或直接攻击贴身的敌人。",who]
	if "勒死" in page.cause or "遭缠绕" in page.cause:
		if role==2:return ["球蟒缠住你之前，先在开阔处放出狐火。被缠住时，原地等待也会受伤。" if int(page.get("opponent",-1))==6 else "被缠住后会持续受伤。贴身之前，先在开阔处施放狐火。",0]
		return ["被缠住时，等待也会受伤。尽早解决缠住你的敌人，或尝试挣脱。",3 if role!=3 else 4]
	if "毒发" in page.cause or (int(previous.get("poison",-1))==0 and int(previous.get("hp",0))>0):
		return ["毒素已经威胁生命。下次先检查背包里有没有能解毒的治疗药水。",who]
	var named:=int(page.get("opponent",-1))
	if named>=Index.NAMED and named<Index.KIND_COUNT:return [Index.FOES[named][1],who]
	if near>0 and waits(page,page.tape.size()-2)>=2:
		if role==2:return ["敌人贴身时，你接连选择了等待。试试在它们靠近前，先用狐火拦住去路。",0]
		return ["敌人贴身时，你接连选择了等待。试试先退到窄道口，或朝敌人的方向攻击。",who]
	if near>=2:
		return ["最后有 %d 个敌人贴身。趁包围还没合拢，先退到门后逐个打。"%near,0 if role!=0 else 4]
	if role in [2,5] and int(previous.get("mp",1))<1:
		return ["法力已经耗尽。下次留一次施法的余量，先拉开距离再补魔。",3]
	if role==2 and near>0:
		return ["狐火需要空间。敌人还在远处时就施法，别等它把你逼进角落。",0]
	if role==3 and near>0:
		return ["近身后弓手很难甩开敌人。趁还有距离先开弓，危急时查看幻蝶卷轴。",4]
	if role==6:
		if near>0:return ["拉开距离再引爆冰杖。退无可退时，先用魅惑杖争取一位帮手。",0]
		return ["魔杖次数有限。火焰留给落单的威胁，成群时再动用冰爆。",5]
	if near==0 and not final.get("foes",[]).is_empty():
		return ["远处仍有威胁。试着绕到墙后切断视线，再决定迎击还是撤退。",3 if role!=3 else 5]
	if role==1:return ["狂暴结束会减速。别一路追进陌生区域，先清出一条退路。",4]
	if role==4:return ["长柄武器隔一格就能刺到敌人，试试在它贴身前用「迎战」。",3]
	for i in range(page.tape.size()-2, -1,-1):
		var point:Dictionary=page.tape[i]
		if float(point.hp)>0. and float(point.hp)<float(point.max)*.4:
			return ["你曾在低血量下继续交手。下次提前检查药水和撤退路线。",who]
	return ["第一次遇到强敌，先点目标查看能力，再决定要不要靠近。",who]

func map_code(page:Dictionary,folder:String)->String:
	var code:=Route.read(page,folder)
	if not code.is_empty() and (page.get("map_code","")!=code or page.get("map_rev","")!=Route.REV):
		page["map_code"]=code
		page["map_rev"]=Route.REV
		_dirty=true
	return code

static func challenge_summary(page:Dictionary)->String:
	var prev:Dictionary=page.echo
	if int(page.depth)>int(prev.depth):return "同图再战    第 %d 层 → 第 %d 层"%[int(prev.depth),int(page.depth)]
	if int(page.peak)>int(prev.peak):return "同图再战    %d 级 → %d 级"%[int(prev.peak),int(page.peak)]
	if int(page.score)>int(prev.score):return "同图再战    得分 %d → %d"%[int(prev.score),int(page.score)]
	var last:=int(prev.foe)
	if last>=0 and last==int(page.get("rival",-1)) and int(page.get("rematch_turn",-1))>=0:
		return "同图再战    击败了"+str(Index.NAMES[last])
	return "同图再战    上次止步于第 %d 回合"%int(prev.turn)

func finish(kind:String,cause:String,score:int,report:String,raw_body:String,folder:="")->Dictionary:
	if run.is_empty():return {}
	var id:=kind
	if id=="death":id="dead"
	if id not in ["dead","won","bailed out","quit","disconnect"]:return {}
	if id=="disconnect" and not _finished:
		flush()
		var interrupted:=run.duplicate(true)
		interrupted.merge({"exit":id,"end":int(Time.get_unix_time_from_system()),"score":0,"cause":cause,
			"tip":"","alt":0,"record":"","report":report.left(3800),"original":""},true)
		interrupted.tip=_advice(interrupted)[0]
		return interrupted
	if not _finished:
		if id=="dead":
			_closing_frame()
			run.hp=0
		run["exit"]=id
		run["end"]=int(Time.get_unix_time_from_system())
		run["record"]=""
		run["previous"]=record_for(int(run.role)).duplicate()
		_finished=true
	run["score"]=maxi(score,int(run.get("score",0)))
	if id=="dead" and not folder.is_empty():map_code(run,folder)
	run["cause"]=cause.left(166)
	run["report"]=report.left(3800)
	if raw_body!="" or not run.has("original"):run["original"]=raw_body.left(5050)
	run.tape=frames
	run.lines=lines
	run["opponent"]=opponent(run)
	var advice:=_advice(run)
	run["tip"]=advice[0]
	run["alt"]=advice[1]
	var old:Dictionary=run.previous
	var slug:=str(int(run.role))
	if id in ["won","dead"] and run.has("echo"):
		run.record=challenge_summary(run)
	elif id in ["won","dead"]:
		var improved:bool=int(old.depth)>0 or int(old.score)>0
		if improved and int(run.depth)>int(old.depth):
			run.record="最深地牢  %d → %d 层" % [int(old.depth),int(run.depth)]
		elif improved and int(run.score)>int(old.score):
			run.record="最高分  %d → %d" % [int(old.score),int(run.score)]
		elif improved and int(run.peak)>int(old.xl):
			run.record="最高等级  %d → %d" % [int(old.xl),int(run.peak)]
		_stats[slug]={"score":maxi(int(old.score),int(run.score)),"depth":maxi(int(old.depth),int(run.depth)),"xl":maxi(int(old.xl),int(run.peak))}
	live.erase(run.name)
	if pages.is_empty() or pages.front().uid!=run.uid:
		pages.push_front(run)
		while pages.size()>LIMIT:pages.pop_back()
	else:pages[0]=run
	_dirty=true
	_persist()
	return run

# Pick a concrete, non-lethal turn that can still be examined on this tape.
# Never reconstruct objects outside the captured field, or simulate the future.
static func turning_point(page:Dictionary)->Dictionary:
	if page.get("exit","")!="dead" or page.tape.size()<2:return {}
	var score:=0
	var result:={}
	for i in page.tape.size()-1:
		var f:Dictionary=page.tape[i]
		if int(f.hp)<1:continue
		var prior:Dictionary=page.tape[i-1] if i>0 else {}
		var rate:=float(f.hp)/maxf(1.,float(f.max))
		var loss:=int(prior.get("hp",f.hp))-int(f.hp)
		var tag:=""
		var value:=0
		if int(f.get("grip",0))>0 and (i==0 or int(prior.get("grip",0))==0) and int(f.poison)!=0:
			value=9
			tag=str(Hold.LABELS[int(f.grip)])
		elif int(f.poison)==0 and (i==0 or int(prior.poison)!=0):
			value=10
			tag="毒素威胁生命"
		elif int(f.near)>=2 and (i==0 or int(prior.near)<2):
			value=8
			tag="%d 个敌人贴身"%int(f.near)
		elif loss>0 and rate<=.4 and int(prior.hp)>.4*int(prior.max):
			value=7
			tag="生命跌到四成以下"
		elif loss>0:
			value=mini(6,1+floori(float(loss)*10./maxf(1.,float(f.max))))
			tag="生命减少 %d"%loss
		elif int(f.mp)==0 and int(prior.get("mp",0))>0 and int(page.role) in [2,5]:
			value=4
			tag="魔力耗尽"
		if value>score:
			result={"i":i,"label":tag}
			score=value
	return result
