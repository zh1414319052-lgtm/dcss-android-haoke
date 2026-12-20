extends RefCounted
## Only these exact names (plus an optional numeric save suffix) designate
## presets. A custom character is never inferred from equipment or species.
const NAMES:={
	"HaokeDwarf":"铁须勇士", "HaokeBerse":"血角战狂", "HaokeMage":"星火法师",
	"HaokeHunt":"荒野游侠", "HaokeDrac":"龙裔武者", "HaokeTengu":"疾风天狗",
	"HaokeHero":"石汤旅者","HaokeWand":"霜火巧匠",
}
const ROLES:=[
	{
		"name":"HaokeDwarf", "title":"山地矮人 · 战士", "call":"铁须勇士","class":"盾战",
		"tag":"初次推荐", "loadout":"战斧   ·   鳞甲   ·   小圆盾",
		"line":"想过这扇门？排好队。",
		"tactic":["退到门后，等敌人逐个靠近。","朝相邻的敌人移动，就能挥斧。"],
		"hint":"敌人多时，退到门后逐个迎战。",
		"sp_match":["山地矮人","高山矮人","Mountain Dwarf"],"job_match":["战士","Fighter"],"wpn_match":["战斧","war axe"]
	},
	{
		"name":"HaokeBerse", "title":"牛头人 · 狂战士","call":"血角战狂","class":"狂战",
		"tag":"近战爆发","loadout":"手斧   ·   兽皮甲   ·   特罗格",
		"line":"怒火要留给最难砍的那一个。",
		"tactic":["强敌贴身，再用「能力」发动狂暴。","狂暴过后会减速，先留好退路。"],
		"hint":"贴近强敌后可用「能力」狂暴，留意之后的减速。",
		"sp_match":["牛头人","Minotaur"],"job_match":["狂战士","Berserker"],"wpn_match":["手斧","hand axe"]
	},
	{
		"name":"HaokeMage","title":"暗精灵 · 火元素师","call":"星火法师","class":"火法",
		"tag":"召火追敌","loadout":"狐火术   ·   长袍   ·   魔力药水",
		"line":"点两簇火，让它们自己去狩猎。",
		"tactic":["在空地施放「狐火术」，让火焰追敌。","贴着墙角，很容易挡住狐火的去路。"],
		"hint":"去开阔处点「施法」，狐火会自己追敌。",
		"sp_match":["暗精灵","幽暗精灵","深渊精灵","Deep Elf"],"job_match":["火元素师","火元素使","Fire Elementalist"]
	},
	{
		"name":"HaokeHunt","title":"人类 · 猎人","call":"荒野游侠","class":"猎人",
		"tag":"远程先手","loadout":"短弓   ·   皮甲   ·   幻蝶卷轴",
		"line":"箭比脚步更早到达。",
		"tactic":["趁敌人还远，先用「射击」开弓。","快被包围时，可读幻蝶卷轴解围。"],
		"hint":"让敌人走进射线，再点「射击」抢先出手。",
		"sp_match":["人类","Human"],"job_match":["猎人","Hunter"]
	},
	{
		"name":"HaokeDrac","title":"龙裔 · 角斗士","call":"龙裔武者","class":"长柄",
		"tag":"隔格突刺","loadout":"三叉戟   ·   投网   ·   标枪",
		"line":"你还差一步，我的戟已经到了。",
		"tactic":["相隔一格时，点「迎战」用三叉戟突刺。","点「投网」瞄准，也能从「投掷」选标枪。"],
		"hint":"敌人离你两格时，试试用三叉戟「迎战」。",
		"sp_match":["龙裔","Draconian"],"job_match":["角斗士","Gladiator"],"wpn_match":["三叉戟","trident"]
	},
	{
		"name":"HaokeTengu","title":"天狗 · 风元素师","call":"疾风天狗","class":"风法",
		"tag":"折返雷击","loadout":"电击术   ·   长袍   ·   魔力药水",
		"line":"一道闪电，可以经过同一个敌人两次。",
		"tactic":["把敌人引到墙边，瞄准它施放电击术。","闪电能反弹，别让自己站在回路上。"],
		"hint":"敌人靠墙时用「电击术」，留意反弹路线。",
		"sp_match":["天狗","Tengu"],"job_match":["风元素师","风元素使","气元素使","Air Elementalist"]
	},
	{
		"name":"HaokeWand","title":"狗头人 · 巧匠","call":"霜火巧匠","class":"巧匠",
		"tag":"三杖开局","loadout":"火焰杖   ·   魅惑杖   ·   冰爆杖",
		"line":"这一根，留给一整屋的恶客。",
		"tactic":["落单用火焰，成群试试冰爆。","离爆点远些，小心伤到自己。"],
		"hint":"点「魔杖」选一根，瞄准后再确认。冰爆也会伤到自己。",
		"sp_match":["狗头人","Kobold"],"job_match":["巧匠","技师","工匠","Artificer"]
	}
]

static func base_name(id:String)->String:
	for key:String in NAMES:
		if id==key:return key
		if id.begins_with(key):
			var rest:=id.substr(key.length())
			if rest.length()<=7 and rest.is_valid_int() and str(int(rest))==rest and int(rest)>1:return key
	return ""

static func index(id:String)->int:
	var root:=base_name(id)
	if root!="":
		for i in ROLES.size():
			if ROLES[i].name==root:return i
	return -1

static func caption(id:String)->String:
	var root:=base_name(id)
	if root=="":return id
	return NAMES[root]+(" "+id.substr(root.length()) if root!=id else "")

static func vacancy(root:String,listed:Array,dir:String)->String:
	if dir.is_empty() or root.is_empty():return ""
	var folder:=DirAccess.open(dir)
	if not folder:return ""
	var taken:={}
	for entry in listed:taken[str(entry.name).to_lower()]=true
	for file in folder.get_files():
		if file.to_lower().ends_with(".cs"):taken[file.get_basename().to_lower()]=true
	for n in range(1,taken.size()+2):
		var key:=root+("" if n==1 else str(n))
		if key.length()>20:return ""
		if not taken.has(key.to_lower()):return key
	return ""

static func matching_key(buttons:Array,names:Array)->int:
	# Description text may name OTHER races or jobs. Use only the primary
	# label, excluding the shortcut and any separately coloured aptitude.
	for want in names:
		for b in buttons:
			if not b is Dictionary:continue
			var labels=b.get("labels",[])
			var main:=str(labels[0] if labels is Array and not labels.is_empty() else b.get("label",""))
			main=DcssClient._strip_dcss_tags(main).strip_edges()
			var mark:=main.find(" - ")
			if mark==1:main=main.substr(4).strip_edges()
			if main.to_lower()==str(want).to_lower() and int(b.get("hotkey",0))>0:
				return int(b.hotkey)
	return 0


static func place_string(page:Dictionary)->String:
	var where:=str(page.get("place","地牢"))
	if where in ["主地牢","Dungeon",""]:where="地牢"
	var num:=int(page.get("floor",0))
	return where+("第 %d 层"%num if num>0 else "")
