extends RefCounted
## Display copy only. Never edit native history, key bindings or save data.
const Index=preload("res://scripts/ember_bestiary.gd")
const DIRECT:={
	"slain":"击杀","killed":"击杀","mangled":"击杀","demolished":"击杀","annihilated":"击杀",
	"constricted to death":"勒死","killed from afar":"远程击杀","headbutted":"撞死","rolled over":"碾死",
	"frozen to death":"冻死","incinerated":"烧死","drowned":"溺杀","blown up":"炸死",
	"blasted":"击杀","smitten":"击杀","shot":"射杀","stabbed":"刺死","impaled":"刺穿",
	"crushed":"压死","mauled":"击杀","bitten":"咬死","devoured":"吞噬","vaporised":"击杀",
	"struck down":"击杀","disjoined":"击杀","thrown":"摔死","drained of all life":"吸尽生命"
}
const OUTCOMES:={
	"constricted to death":"遭缠绕而死","constriction":"遭缠绕而死","succumbed to poison":"毒发身亡",
	"poisoned":"毒发身亡","frozen to death":"被冻死","incinerated":"被烧死",
	"burnt to a crisp":"被烧死","turned to ash by lava":"落入熔岩","took a swim in molten lava":"落入熔岩",
	"drowned":"溺水身亡","asphyxiated":"窒息而亡","turned to stone":"被石化","petrified":"被石化",
	"drained of all life":"被吸尽生命","rotted away":"因腐烂而死","killed by wild magic":"死于失控的魔法",
	"killed themself":"被自己的攻击击中","shot themself":"被自己的攻击击中","killed from afar by themself":"被自己的攻击击中",
	"killed by a reflected":"被反射的攻击击中","blew themself up":"被自身的爆炸波及","blown up":"被炸死",
	"killed by an exploding":"被爆炸波及","killed by mirror damage":"死于反伤","killed by divine wrath":"死于神罚",
	"fell down a flight of stairs":"摔下楼梯","fell down through a gate":"跌入了传送门",
	"splashed":"被酸液腐蚀","succumbed to barbed spike wounds":"因倒刺失血而死","tarried too long":"被佐特吞噬",
	"killed from afar":"遭远程攻击而死","shot with ":"被远程武器射杀"
}

# DDV_ONELINE and DDV_VERBOSE both put the cause on its own line.
# A hero's name, class (e.g. Firebug), wielded brand, trophy list or place
# may also include "fire", "poison" etc. They cannot supply the cause.
static func death_line(raw:String)->String:
	for s in raw.left(5000).split("\n",false):
		var row:=s.strip_edges().to_lower()
		if row.is_empty() or row.begins_with("...") or row.begins_with("("):continue
		if row.begins_with("the game lasted ") or row.begins_with("best crawlers"):break
		if "(level " in row or " hps)" in row or row.begins_with("began as ") or row.begins_with("was a") or row.begins_with("was the ") or row.begins_with("goodbye,"):continue
		if row.left(1).is_valid_int():continue
		return row.get_slice(" on level ",0).get_slice(" (",0).strip_edges().trim_suffix(".")
	return ""

static func fatal(raw:String,names:Callable=Callable())->Dictionary:
	var row:=death_line(raw)
	var at:=row.rfind(" by ")
	if at>0:
		var verb:=row.left(at)
		var noun:=row.substr(at+4).get_slice(" in ",0).strip_edges().trim_prefix("a ").trim_prefix("an ").trim_prefix("the ")
		var how:=str(DIRECT.get(verb,""))
		if verb.begins_with("shot with ") or verb.begins_with("shot from "):how="射杀"
		if verb.begins_with("hit by ") and verb.ends_with(" thrown"):how="投掷的武器击杀"
		if how!="":
			var n:=Index.foe_id(noun)
			var who:=str(Index.NAMES[n]) if n>=0 else (str(names.call(noun)) if names.is_valid() else "")
			if who!="" and noun not in ["you","themself","wild magic","poison","lava","fire","divine wrath","mirror damage"]:
				return {"n":n,"phrase":"被"+who+how}
	for prefix:String in OUTCOMES:
		if row.begins_with(prefix):return {"n":-1,"phrase":OUTCOMES[prefix]}
	if row.begins_with("succumbed to ") and "poison" in row:return {"n":-1,"phrase":"毒发身亡"}
	if " trap" in row:return {"n":-1,"phrase":"误触致命陷阱"}
	return {"n":-1,"phrase":"生命耗尽，冒险就此终结"}

# Some incoming sentences are partly translated already, sometimes inside
# colour tags. Match the actual English verb and keep the visible subject.
var subject:=RegEx.create_from_string("(?i)(?<![a-z])(?:the|an?) +([^<.。，；！!\\n]+?) +(?=grabs you|constricts you|loses its grip|releases its grip|bites you|hits you|misses you|closely misses you|barely misses you|attacks you|attacks but|sees you)")
var escape:=RegEx.create_from_string("You escape (?:the )?([^<.!]+?)'s grasp[.。]")
var gold:=RegEx.create_from_string(" ?[(（]gained ([0-9]+)[)）]")
var enemy_near:=RegEx.create_from_string("(?i)There (?:is (?:a |an )?monster|are monsters)(?: nearby!|就在附近[！!]|在附近[！!])")
const ATTRIBUTE:={"stronger":"更有力了","weaker":"力量减弱了","clever":"更聪明了","stupid":"头脑有些迟钝","agile":"更敏捷了","clumsy":"动作有些笨拙","dopey":"有些头昏","weakened":"有些虚弱"}
const SHORT:={
	"grabs you":"缠住了你","constricts you":"正在勒紧你","loses its grip on you":"松开了你",
	"releases its grip on you":"放开了你","bites you":"咬了你","hits you":"击中了你",
	"closely misses you":"差一点就击中你","barely misses you":"险些击中你","misses you":"没有击中你",
	"attacks you":"攻击了你","attacks but does no damage":"发动攻击，却没能造成伤害","sees you":"发现了你"
}
# Only translate public HUD lights. Their original ids still drive combat and replay.
const LIGHTS:={
	"agi":"灵巧","brill":"聪慧","dim":"法术衰减","touch":"混乱之触","fire":"着火","fire+":"燃烧+","fire++":"燃烧++",
	"might":"力量增强","mighty":"力量增强","will/2":"意志减半","will+":"意志增强","will++":"意志大增",
	"para":"麻痹","stone":"石化","petr":"石化中","weak":"虚弱","fragile":"脆弱","slay":"嗜血",
	"tele":"即将传送","-tele":"禁传送","-move":"禁移动","-potion":"禁饮","-scroll":"禁读","-cast":"禁施法",
	"constr":"被缠绕","sil":"静默","slowm":"移速降低","mesm":"着迷","-blink":"闪现冷却",
	"fast+slow":"快慢相抵","drain":"受吸取","water":"涉水","lava":"熔岩","resist":"抗性增强",
	"fear":"恐惧","horr":"惊骇","stealth":"潜行","hero":"英勇","finesse":"精妙","mark":"被标记",
	"barbs":"倒刺","sick":"患病","attr":"吸引","frozen":"冰冻","rpois-":"弱毒","rp-":"弱毒",
	"rf-":"弱火","rf+":"抗火+","rc+":"抗寒+","relec+":"抗电+","-swift":"步履沉重","-breath":"吐息冷却",
	"corr":"腐蚀","vertigo":"眩晕","sap":"魔力受损","regen":"再生","-regen":"禁再生","contam":"魔法污染",
	"cleave":"横扫","blood":"血甲","ambros":"神酒","-hop":"跳跃冷却","elixir":"灵药","quad":"四倍伤害"
}
static func status_word(word:String)->String:
	match word.to_lower():
		"acrobatic","acrobat":return "灵巧闪避"
		"flying","fly","flight":return "飞行"
		"swift","swiftness":return "迅捷"
		"slowed","slow":return "迟缓"
		"hasted","haste","fast":return "加速"
		"poisoned","pois":return "中毒"
		"held","caught":return "受困"
		"berserk","zerk","berserking":return "狂暴"
		"-berserk","on berserk cooldown":return "狂暴冷却"
		"confused","conf":return "混乱"
		"invisible","invis":return "隐形"
		"exhausted","exh":return "力竭"
	return LIGHTS.get(word.to_lower(),word)

var obstruction:=RegEx.create_from_string("Your line (?:of|之) fire to *(?:the )?([^<>.。\\n]{1,80}?) is blocked by *(?:an? |the )?([^<>.。\\n]{1,75})[.。]")
const OBSTACLES:={"plant":"植物","tree":"树木","bush":"灌木","fungus":"真菌","wall":"墙壁","rock wall":"岩壁","stone wall":"石墙","translucent rock wall":"半透明岩壁","translucent stone wall":"半透明石墙","statue":"雕像","granite statue":"花岗岩雕像","closed door":"关着的门"}

func _obstructed(raw:String)->String:
	var m:=obstruction.search(raw)
	if m==null:return raw
	var target:=m.get_string(1).strip_edges()
	var thing:=m.get_string(2).strip_edges()
	var name0:String=OBSTACLES.get(thing,thing)
	if name0.is_empty() or name0.unicode_at(0)<128:name0="障碍物"
	if target.is_empty() or target.unicode_at(0)<128:target="目标"
	return raw.left(m.get_start())+name0+"挡在你和"+target+"之间。"+raw.substr(m.get_end())

const QUANTITIES:=["one","two","three","four","five","six","seven","eight","nine","ten","eleven","twelve"]

const SHOT:={"Arrow":"箭矢","Bolt":"弩箭","Stone":"石弹","Javelin":"标枪","Dart":"飞镖","Throwing net":"投网"}
const SHOT_ENDINGS:=["击中","差一点就击中","险些击中","未能击中","完全未能击中","被偏折弹开","没有击中","未击中","被格挡"]

func public_line(s:String)->String:
	s=s.replace("你向向下攀爬。","你沿楼梯向下走。").replace("你向向上攀爬。","你沿楼梯向上走。")
	s=s.replace("这里有向下的石阶在此处。","脚下是下行楼梯。").replace("这里有向上的石阶在此处。","脚下是上行楼梯。")
	s=s.replace("烈焰之puff","火束").replace("The mass of ice explodes!","冰团炸裂！").replace("The now-empty wand crumbles to dust.","魔杖耗尽魔力，化为尘土。").replace("You conserve a charge of your wand.","这次没有消耗魔杖的次数。")
	if s.contains("击中") or s.contains("被偏折弹开") or s.contains("被格挡"):
		for key:String in SHOT:
			if key in s:
				for outcome:String in SHOT_ENDINGS:
					s=s.replace(key+outcome,SHOT[key]+outcome)
	s=s.replace("你射击an arrow","你射出一支箭矢").replace("你射击a bolt","你射出一支弩箭").replace("你射击a stone","你掷出一枚石弹")
	# The target banner and the last-turn journal use the same public line.
	# Only match descriptions. Preserve target names, colour tags and odds.
	if " is blocked by" in s:s=_obstructed(s)
	if "瞄准" in s or "Aim:" in s:
		s=s.replace("Aim: ","瞄准：").replace("entangled in a net","被投网困住").replace("held in a net","被投网困住").replace("caught in a web","被蛛网困住").replace("entangled in a web","被蛛网困住")
		s=s.replace("hasn't noticed you","还没察觉你").replace("has not noticed you","还没察觉你").replace("wandering","游荡中")
	if "tail-slap" in s or "headbutt" in s or "peck" in s:
		s=s.replace("你的tail-slap","你的尾击").replace("你的headbutt","你的头槌").replace("你的peck","你的啄击")
		s=s.replace("You headbutt","你用头槌撞击了").replace("You tail-slap","你用尾巴抽打了").replace("You peck","你啄中了")
	if "发现了" in s and "件物品" in s:
		for i in QUANTITIES.size():
			var n:String=QUANTITIES[i]
			if n+"件物品" in s:
				s=s.replace("发现了"+n+"件物品","发现了"+str(i+1)+"件物品")
	s=s.replace("You continue memorising.","你继续记忆法术。").replace("zap击中","电弧击中").replace("zap没有击中","电弧没有击中").replace("zap未击中","电弧未击中").replace("There is not enough space to conjure foxfire!","没有足够的空间来召唤狐火！")
	if "突然感到" in s or " all of a sudden" in s:
		s=s.replace("你突然感到very mighty。","你突然感到力量澎湃。").replace("你突然感到mightier。","你感到力量越发充沛。")
		s=s.replace("You feel very mighty all of a sudden.","你突然感到力量澎湃。").replace("You feel mightier all of a sudden.","你感到力量越发充沛。")
	if "more" in s:
		s=s.replace("你突然觉得自己more 聪慧","你突然觉得自己更加聪慧").replace("你感到自己对怪物more 有吸引力","你感到自己对怪物更有吸引力")
	if "你感到" in s or "You feel " in s:
		for word:String in ATTRIBUTE:
			if word in s:
				for stem in ["你感到","你感到 ","You feel "]:
					s=s.replace(stem+word+"。","你感到"+ATTRIBUTE[word]+"。").replace(stem+word+".","你感到"+ATTRIBUTE[word]+"。")
	if "faded座神明祭坛" in s:s=s.replace("faded座神明祭坛（供奉未知god）","一座褪色的祭坛（供奉未知神明）")
	if "Your experience leads" in s:
		s=s.replace("Your experience leads to an increase in your attributes!","你可以选一项属性提升 2 点。").replace("Your experience leads to a dramatic increase in your attributes!","你可以选一项属性提升 4 点。")
	if "提升 (" in s or "Increase (" in s:
		for prompt in ["提升 (S)力量、(I)智力，还是 (D)敏捷？","Increase (S)trength, (I)ntelligence, or (D)exterity?"]:
			s=s.replace(prompt,"选择提升力量、智力或敏捷。")
	if "gained " in s:s=gold.sub(s,"（本次获得 $1 枚）",true)
	if "There " in s:s=enemy_near.sub(s,"附近还有敌人！",true)
	if " you" in s or " its grip" in s:
		s=subject.sub(s,"$1",true)
		for verb:String in SHORT:
			if verb in s:
				for end in [".","!","！","。",", but does no damage.","，但未能造成伤害。"]:
					if verb+end in s:
						var tail:="，但没能造成伤害。" if end.length()>1 else ("！" if end in ["!","！"] else "。")
						s=s.replace(verb+end,SHORT[verb]+tail)
				s=s.replace(verb,SHORT[verb])
	if "You escape " in s:s=escape.sub(s,"你挣脱了$1的束缚。",true)
	if "You continue " in s:
		s=s.replace("You continue putting on your ","你继续穿上").replace("You continue removing your ","你继续脱下")
	return s.replace("The zombie hands constrict you","亡者之手勒紧了你").replace("The grasping roots constrict you","树根缠紧了你").replace("The vines constrict you","藤蔓缠紧了你").replace("You attempt to break free.","你尝试挣脱。").replace("You can't do that while held in a net.","你被网住了，暂时做不到。").replace("飞镖 slug","飞镖蛞蝓").replace(" corpse","的尸体").replace("卷轴 labelled ","卷轴，标着 ").replace("HP 过低警告","生命垂危")
