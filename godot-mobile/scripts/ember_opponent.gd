extends RefCounted
## Read only the values exposed by describe-monster in this particular panel.
## Do not replace approximate HP / pip ratings by bestiary database values.
const Catalog=preload("res://scripts/ember_bestiary.gd")
const THREAT:={"Minor":"轻微","Low":"较低","High":"很高","Lethal":"致命"}
const LEVEL:={"Minor":0,"Low":1,"High":2,"Lethal":3}
const ALIASES:={"哥布林":"地精","见习女术士杰西卡":"杰西卡","狐火术":"狐火"}
const CLASS:={"Natural":"自然生物","Nonliv.":"非生命体","Demonic":"恶魔","Holy":"神圣生物","Undead":"亡灵","Plant":"植物","Evil":"邪恶生物","Nonliving":"非生命体"}
const SIZE:={"Tiny":"微型","V. Small":"极小型","Small":"小型","Medium":"中型","Large":"大型","Big":"巨型","Giant":"超巨型","Huge":"巨大","Little":"极小型"}
const INTEL:={"Human":"人类智能","Animal":"动物智能","Mindless":"无思维"}
const PIPS:={"AC":"护甲","EV":"闪避","SH":"格挡","Will":"意志","Regen":"再生"}
const WARDS:={"rF":"火焰","rC":"寒冷","rPois":"毒素","rNeg":"负能量","rElec":"电击","rCorr":"腐蚀","rSteam":"蒸汽"}
const MOVE:={"Bite":"啃咬","Hit":"打击","Claw":"爪击","Claw and gore":"爪击与角撞","Gore":"角撞","Peck":"啄击","Kick":"踢击","Sting":"蜇刺","Pounce":"扑击","Tail-slap":"尾击","Constrict":"缠绕","Butt":"顶撞","Touch":"触碰","Slap":"拍击","Engulf":"吞没","Punch":"拳击","Tentacle-slap":"触须抽击","Trample":"践踏","Trunk-slap":"象鼻抽击","Headbutt":"头槌","Snap":"撕咬","Slam":"重击","Weapon":"武器","Shoot":"射击","Spit":"喷吐","Reach":"长柄攻击","Ranged":"远程","Throw":"投掷","Launch":"发射"}
const METHODS:={"hands":"徒手","hand":"徒手","claws":"利爪","off-hand punch":"副手拳击","off-hand claw":"副手爪击","off-hand":"副手","tentacles":"触须","unarmed attack":"徒手攻击","fists":"拳头","kick":"踢击","headbutt":"头槌","bite":"啃咬","tail-slap":"尾击","peck":"啄击","punch":"拳击","horns":"双角","hooves":"蹄击","talons":"利爪"}
const STATUS:={"Ally target":"友方目标","Sleeping":"沉睡","Wandering":"游荡","Entangled":"被束缚","Held":"受困","Netted":"被网住","Caught":"受困","Fleeing":"逃窜","Awake":"清醒","Poisoned":"中毒","Hasted":"加速","Slowed":"减速","Confused":"混乱","Injured":"受伤","Berserk":"狂暴","Constricted":"被缠绕","Distracted":"分心","Paralysed":"麻痹","Invisible":"隐身","Petrifying":"正在石化","Petrified":"石化","Summoned":"召唤物","Friendly":"友方","Unaware":"尚未察觉","Blind":"失明","Dazed":"眩晕","Weak":"虚弱","Drained":"被吸取","Burning":"燃烧","Asleep":"沉睡","Frightened":"恐惧","Enchanted":"受魔法影响","Charmed":"被魅惑"}
# Child descriptions use the encyclopaedia titles. Most other spell
# names are in the game's own extracted entity lexicon.
const SPELL_HEADINGS:={"Pain":"苦痛术","Haste":"加速术","Slow":"迟缓术","Blink":"瞬移术"}
var entities:Dictionary={}
var _source_path:=""
func names_at(data_dir:String)->void:
	if data_dir.is_empty() or _source_path==data_dir:return
	_source_path=data_dir
	entities.clear()
	var file:=FileAccess.open(data_dir.path_join("dat/zh/entities.tsv"),FileAccess.READ)
	if file==null or file.get_length()>512*1024:return
	for s in file.get_as_text().split("\n",false):
		var fields:=s.split("\t",false,2)
		if fields.size()>=2:entities[fields[0]]=fields[1].strip_edges()
	file.close()

const DESCRIPTIONS:={
	"can 敞开的门":"能开门","can open doors":"能开门","can see invisible":"能看穿隐身","can 看穿隐身":"能看穿隐身",
	"can fly":"可以飞行","cannot move":"无法移动","can travel through water":"可以在水中行动","can swim":"会游泳",
	"is incapable of using stairs":"无法使用楼梯","is resistant to drowning":"不易溺水","is immune to drowning":"免疫溺水",
	"is immune to torment and blinding; and resistant to miasma and drowning":"免疫折磨和致盲，抵抗瘴气和溺水",
	"is cold-blooded and may be slowed by cold attacks":"是冷血生物，受到寒冷攻击时可能减速",
	"is insubstantial and immune to ensnarement":"没有实体，无法用网困住",
	"is currently targeted by your foxfire":"正在被你的狐火追击","is currently targeting you":"正在以你为目标",
	"is summoned":"是召唤生物","cannot regenerate":"无法自行恢复生命","will follow you up or down stairs":"会跟随你上下楼",
	"is susceptible to silver":"惧怕银质武器","is mindless":"没有思维","is immune to poison":"免疫毒素","can use weapons and armour":"能使用武器和护甲",
}
var field:=RegEx.create_from_string(r"(?:^|[ \t])(Max HP|Will|AC|EV|SH|Threat|Class|Size|Int|Regen|rF|rC|rPois|rNeg|rElec|rCorr|rSteam):\s*")
var spaces:=RegEx.create_from_string(r"\s{2,}")
var mine:=RegEx.create_from_string(r"^(?:(?:You have (?:about )?)|(?:你(?:about|大约|约)?了?\s*))[0-9]{1,3}%\s*to hit")
var hits:=RegEx.create_from_string(r"([0-9]{1,3})%\s*to hit(?: with (?:your )?)?")
var target:=RegEx.create_from_string(r"^(?:It|He|She|They|它|他|她|他们|它们)\s*(?:has|have|有)?\s*(?:about|大约|约)?\s*([0-9]{1,3})% to hit (?:you|你)[.。]?$")
var notice:=RegEx.create_from_string(r"([0-9]{1,3})% chance to notice (?:you|你) each turn")
var attack:=RegEx.create_from_string(r"^(.+?)\s{2,}([0-9].*?)(?:\s{2,}(\S.*))?$")
var qualified:=RegEx.create_from_string(r"^(?:It|He|She|They|它|他|她|他们|它们)\s*(.*?)[.。]?$")
var movement:=RegEx.create_from_string(r"^Speed:\s*([0-9]{1,5})%(.*)$")
var books:=RegEx.create_from_string(r"^[A-Za-z]$")

static func title_of(s:String)->String:
	s=DcssClient._strip_dcss_tags(s).strip_edges().trim_suffix(".").trim_suffix("。").strip_edges()
	for prefix in ["A ","An ","The ","a ","an ","the "]:
		if s.begins_with(prefix):
			s=s.substr(prefix.length()).strip_edges()
			break
	s=ALIASES.get(s,s)
	var id:=Catalog.foe_id(s)
	return Catalog.NAMES[id] if id>=0 else s

func _properties(line:String,row:Dictionary)->bool:
	var found:=field.search_all(line)
	if found.is_empty() or found[0].get_start()>0:return false
	for i in found.size():
		var key:=found[i].get_string(1)
		var before:=found[i].get_end()
		var stop:=line.length() if i+1==found.size() else found[i+1].get_start()
		var v:=line.substr(before,stop-before).strip_edges()
		if key in PIPS or key in WARDS:v=v.replace("none","无").replace("None","无").replace("/turn"," / 回合").replace("inf","∞")
		if not v.is_empty():row[key]=v
	return true

func _chances(line:String,row:Dictionary)->bool:
	var outgoing:=target.search(line)
	if outgoing and int(outgoing.get_string(1))<=100:
		row.theirs=outgoing.get_string(1)+"%"
		return true
	var chance:=notice.search(line)
	if chance and int(chance.get_string(1))<=100:
		row.notice=chance.get_string(1)+"%"
		return true
	if not mine.search(line):return false
	var matches:=hits.search_all(line)
	for i in matches.size():
		var m:=matches[i]
		if int(m.get_string(1))>100:return false
		var stop:=line.length() if i+1==matches.size() else matches[i+1].get_start()
		var method:=line.substr(m.get_end(),stop-m.get_end()).strip_edges().trim_suffix("。").trim_suffix(".").trim_suffix(" and").trim_suffix(",")
		method=method.replace(" (at present)","（当前）").replace(" at this distance","（当前距离）").replace(" (while incapacitated)","（对方失去行动能力时）")
		var label:=method.get_slice("（",0).strip_edges()
		if label in METHODS:method=METHODS[label]+method.substr(label.length())
		row.strikes.append([method,m.get_string(1)+"%"])
	return true


static func _attack_name(value:String)->String:
	var prefix:=value.split(" ",false,1)[0].trim_suffix(":")
	if prefix in MOVE:
		value=MOVE[prefix]+value.substr(prefix.length())
	return value.replace(": ","   ").replace(" x"," ×").replace(" (x"," (×")

static func _effect(value:String)->String:
	return value.replace("Begin ongoing constriction","持续缠绕").replace("Constrict","缠绕").replace(" dam)"," 点伤害）").replace(" (max ","（最高 ").replace(" damage)"," 点伤害）").replace(" (","（").replace(")","）").replace("Poison","中毒").replace("Acid","强酸").replace("Fire","火焰").replace("Cold","寒冷").replace("Electricity","电击").replace("Blink","闪烁").replace("Drain","吸取").replace("Reach","长柄").replace("Confusion","混乱").replace("Paralysis","麻痹").replace("Slow","减速").replace("Pounce","扑击").replace("Trample","践踏").replace("Drown","溺水").replace("Vampiric","吸血").replace("Venom","毒素")

static func _book_heading(raw:String)->String:
	if "unaffected by silence" in raw:return "法术与能力"
	if "affected by silence and antimagic" in raw:return "受沉默和反魔法影响"
	if "affected by silence" in raw:return "受沉默影响"
	return "法术与能力"

static func spell_effect(raw:String)->String:
	var out:=PackedStringArray()
	for part in DcssClient._strip_dcss_tags(raw).strip_edges().trim_prefix("(").trim_suffix(")").split(",",false):
		var term:=part.strip_edges()
		if term.ends_with("%") and term.trim_suffix("%").is_valid_int():out.append("击穿意志 "+term)
		elif term.contains("d") and term.get_slice("d",0).is_valid_int() and term.get_slice("d",1).is_valid_int():out.append("伤害 "+term)
		elif not term.is_empty():out.append(term)
	return "   ·   ".join(out)

func _magic(packet:Dictionary,row:Dictionary)->void:
	var groups=packet.get("spellset",[])
	if not groups is Array:return
	for book in groups:
		if not book is Dictionary or not book.get("spells") is Array:continue
		var label:=str(book.get("label","")).strip_edges()
		var section:={"label":label,"heading":_book_heading(label),"spells":[]}
		for info in book.spells:
			if not info is Dictionary:continue
			var title:=DcssClient._strip_dcss_tags(str(info.get("title",""))).strip_edges()
			if title.is_empty():continue
			var letter:=str(info.get("letter",""))
			var reach:=str(info.get("range_string",""))
			var range0:=DcssClient._strip_dcss_tags(reach).strip_edges().trim_prefix("(").trim_suffix(")")
			var sig:={"raw":title,"name":SPELL_HEADINGS.get(title,entities.get(title,title)),"key":letter if books.search(letter) else "",
				"effect":spell_effect(str(info.get("effect",""))),"range":range0,"near":"<lightred>" in reach or "<red>" in reach}
			sig.original=DcssClient._strip_dcss_tags(str(info.get("effect",""))+"   "+reach).strip_edges()
			section.spells.append(sig)
		if not section.spells.is_empty():row.books.append(section)

static func _status(raw:String)->String:
	var out:=PackedStringArray()
	for word in DcssClient._strip_dcss_tags(raw).split("\n",false):
		var s:=word.strip_edges()
		if s.trim_suffix(":") in STATUS:
			s=STATUS[s.trim_suffix(":")]
		if not s.is_empty():out.append(s)
	return "\n".join(out)

func page(m:Dictionary)->Dictionary:
	var label:=title_of(str(m.get("title","")))
	if label=="":label="生物资料"
	var row:={"title":label,"id":Catalog.foe_id(label),"values":{},"strikes":[],"attacks":[],"speed":"",
		"theirs":"","notice":"","lore":[],"traits":[],"unclear":[],"status":_status(str(m.get("status",""))),
		"quote":DcssClient._strip_dcss_tags(str(m.get("quote",""))).strip_edges(),"books":[]}
	var inside:=false
	var stats:=false
	var content:=DcssClient._strip_dcss_tags(str(m.get("body",m.get("text",""))))
	for raw in content.split("\n"):
		var line:=raw.strip_edges().replace("， ","，").replace("。 ","。")
		if line.is_empty():
			inside=false
			continue
		if line.begins_with("SPELLSET_PLACEHOLDER") or line.begins_with("To read a description,"):continue
		if line.begins_with("Attack") and "Max Damage" in line:
			inside=true
			continue
		if inside:
			var match0:=attack.search(line)
			if match0:
				row.attacks.append([_attack_name(match0.get_string(1)),_effect(match0.get_string(2)),_effect(match0.get_string(3))])
				continue
			inside=false
		if _properties(line,row.values):
			stats=true
			continue
		if _chances(line,row):continue
		var speed:=movement.search(line)
		if speed:
			row.speed=speed.get_string(1)+"%"
			for qualifier in ["faster","slower"]:
				if "normally travels "+qualifier+" than you" in line:row.speed+=("   ·   通常比你快" if qualifier=="faster" else "   ·   通常比你慢")
			var swim:=line.get_slice("(swim: ",1).get_slice(")",0)
			if swim.ends_with("%"):row.speed+="   ·   游泳 "+swim
			continue
		var tail:=qualified.search(line)
		var action:=tail.get_string(1) if tail else ""
		if action in DESCRIPTIONS:
			row.traits.append(DESCRIPTIONS[action])
		elif action.begins_with("is currently targeting "):
			var prey:=title_of(action.trim_prefix("is currently targeting "))
			if not prey.is_empty():row.traits.append("正在追踪"+prey)
		elif not stats and not line.begins_with("It deals "):
			row.lore.append(spaces.sub(line," ",true))
		elif line.begins_with("It deals ") and line.ends_with(" fire damage."):
			row.traits.append("造成 "+line.trim_prefix("It deals ").trim_suffix(" fire damage.")+" 火焰伤害")
		else:
			row.unclear.append(line)
	_magic(m,row)
	return row

func spell_body(raw:String)->String:
	var lines:=raw.split("\n")
	for i in lines.size():
		var s:=lines[i].strip_edges()
		if s.begins_with("Range :") or s.begins_with("Range:"):
			var v:=s.get_slice(":",1).strip_edges()
			if v=="N/A":lines[i]="<lightcyan>无指定射程</lightcyan>"
			elif v.is_valid_int():lines[i]="<lightcyan>射程    "+v+" 格</lightcyan>"
		elif s.begins_with("Chance to defeat your Will:"):
			lines[i]="<yellow>击穿你的意志    "+s.get_slice(":",1).strip_edges()+"</yellow>"
	return "\n".join(lines)
