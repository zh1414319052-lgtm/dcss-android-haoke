extends RefCounted
## Convert only the public portion of inventory packets to a presentation.
## Never inspect latent plus, flags or jewellery/consumable subtypes. An item
## can be described and used even if it isn't in the 0.34 comparison tables.
const GLEAM:=Color("9af7ef")
const Values=preload("res://scripts/ember_values.gd")
const Art=preload("res://scripts/ember_art.gd")
const Frame=preload("res://scripts/vault_gallery.gd")
const Weapons=preload("res://assets/ember/weaps.png")
const Armour=preload("res://assets/ember/prots.png")
const Satchel=preload("res://assets/ember/satchel.png")
const Heralds=preload("res://assets/ember/heralds.png")
const Guild=preload("res://assets/ember/guild.png")
const Skills:={"MACES_FLAILS":"锤与连枷","SHORT_BLADES":"短刃","LONG_BLADES":"长刃","AXES":"斧类","POLEARMS":"长柄武器","STAVES":"法杖","RANGED_WEAPONS":"远程武器"}
const Slots:={"BODY_ARMOUR":"身甲","CLOAK":"披肩","OFFHAND":"副手","BOOTS":"足部","GLOVES":"手部","HELMET":"头部","BARDING":"马铠","RING":"戒指","AMULET":"护符","WEAPON":"主手"}
const OPTIONS:=[
	["(w)ield","w","换上武器"],["(w)ear","w","穿上防具"],["(p)ut on","p","戴上饰品"],
	["(q)uaff","q","饮用"],["(r)ead","r","阅读"],["e(v)oke","v","唤起"],
	["(q)uiver","q","设为预备"],["qui(v)er","v","设为预备"],["(g)et","g","拾取"],
	["(u)nwield","u","收起武器"],["(t)ake off","t","脱下防具"],["(r)emove","r","摘下饰品"],
	["(s)kill target","s","设技能目标"],["(d)rop","d","放下"]
]
const WORN:=["（已穿戴）","（已装备）","（武器）","（左手）","（右手）","（手持）","（已佩戴）","(weapon)","(worn)","(left hand)","(right hand)","(in hand)"]
const TRAITS:={
	"AXES":"斧头也会砍向身旁的其他敌人，附带伤害较低。",
	"POLEARMS":"长柄武器能刺到两格外，留一格距离就有先手。",
	"RANGED_WEAPONS":"远处就能开火，重甲的负担也会拖慢射击。",
	"SHORT_BLADES":"短刃擅长偷袭，趁敌人沉睡或分心时靠近。",
	"LONG_BLADES":"长刃靠敏捷发挥威力，换刀前留意你的技能。",
	"BODY_ARMOUR":"高负重会影响闪避与施法，力量和护甲技能能缓解。",
	"OFFHAND":"副手会占用一只手，换双手武器前留意盾牌。",
}

static func icon(o:CanvasItem,id:int,r:Rect2,tint:=Art.GOLD)->void:
	Frame._metal(o,r.grow(2.),6.,Color(tint,.9),Color(tint,.38))
	Frame._metal(o,r,5.,Art.NIGHT,Art.INK)
	if id==35:
		o.draw_texture_rect_region(Heralds,r.grow(-2.),Rect2(Vector2.ZERO,Heralds.get_size()*.5).grow(-8.))
		return
	if id in [48,49,9,8]:
		var tile:=Vector2.ZERO if id==48 else (Vector2.RIGHT if id==49 else (Vector2.DOWN if id==9 else Vector2.ONE))
		var box:=Guild.get_size()*.5
		o.draw_texture_rect_region(Guild,r.grow(-2.),Rect2(tile*box,box).grow(-5.))
		return
	if id==50:id=9 # double-edged axe from the original sheet
	if id<0 or id>47:
		Art.Icons.new(o).draw_symbol("bag",r.get_center(),minf(r.size.x,r.size.y)*.62,tint)
		return
	var atlas:Texture2D=Weapons if id<16 else (Armour if id<32 else Satchel)
	var sz:=atlas.get_size()*.25
	var src:=Rect2(Vector2(id%4,floori((id%16)/4.))*sz,sz)
	o.draw_texture_rect_region(atlas,r.grow(-2.),src.grow(-5.))

static func _wp_icon(en:String,skill:String)->int:
	if en=="demon trident":return 49
	if en in ["great sword","triple sword"]:return 48
	match skill:
		"AXES":
			if en in ["battleaxe","executioner's axe"]:return 50
			return 8 if en=="hand axe" else 9
		"SHORT_BLADES":return 5 if en=="rapier" else 4
		"LONG_BLADES":return 7 if en in ["falchion","scimitar"] else 6
		"POLEARMS":return 11 if "trident" in en or "trishula" in en else 10
		"STAVES":return 14 if en=="staff" else 15
		"RANGED_WEAPONS":
			if en=="sling":return 37
			if en=="hand cannon":return 38
			return 13 if "crossbow" in en or "arbalest" in en else 12
		"MACES_FLAILS":
			if "club" in en:return 0
			if "flail" in en:return 2
			if "whip" in en:return 3
			return 1
	return -1

static func _arm_icon(en:String,slot:String)->int:
	match slot:
		"BODY_ARMOUR":
			if en=="robe":return 16
			if "leather" in en or "skin" in en:return 17
			return 19 if "plate" in en else 18
		"OFFHAND":return 20 if en=="buckler" else (27 if en=="orb" else 21)
		"HELMET":return 22 if en=="helmet" else 23
		"CLOAK":return 26
		"BOOTS":return 25
		"GLOVES":return 24
	return -1

static func by_text(label:String)->int:
	var s:=label.to_lower()
	for group in [
		[40,"尸体","尸骸","corpse"],[37,"投石索","投石器","sling"],[38,"手炮","hand cannon"],
		[32,"石子","大石块"," stones","large rock"],[33,"飞镖","吹箭","dart"],[34,"回旋镖","boomerang"],
		[35,"标枪","javelin"],[36,"投网","捕网","throwing net"],[39,"魔杖","wand"],
		[41,"魔法书","法术书","book"],[42,"金币","gold piece"],[43,"佐特宝珠","orb of zot"],
		[44,"符文","rune of"],[45,"疾风扇","fan of gales"],[47,"护身兽符","talisman"],
		[0,"木棒","club"],[3,"鞭","whip"],[2,"连枷","flail"],[1,"锤","mace"],
		[48,"巨剑","great sword","triple sword"],[49,"恶魔三叉戟","demon trident"],
		[4,"匕首","短剑","dagger"],[5,"细剑","rapier"],[6,"剑","sword"],[7,"弯刀","砍刀","宽刃刀","scimitar"],
		[50,"双手战斧","刽子手巨斧","battleaxe","executioner's axe"],
		[8,"手斧","hand axe"],[9,"斧","axe"],[11,"三叉","三股戟","trident"],[10,"长矛","阔刃矛","长柄刀","戟","spear"],
		[13,"弩","crossbow"],[12,"短弓","长弓","shortbow","longbow"],[14,"法杖","staff of"],
		[15,"长棍","战杖","棍棒","quarterstaff"],[16,"长袍","robe"],[17,"皮甲","leather"],[18,"鳞甲","锁甲","锁子甲","链甲","环甲","mail"],
		[19,"板甲","plate armour"],[20,"圆盾","buckler"],[21,"盾","shield"],[22,"头盔","helmet"],
		[23,"帽","hat"],[24,"手套","gloves"],[25,"靴","boots"],[26,"披风","斗篷","披巾","cloak"],
		[27,"法球","魔法宝珠","orb of"],[28,"戒指","指环","ring of"],[29,"护身符","项链","护符","amulet"],
		[30,"药水","potion"],[31,"卷轴","scroll"]]:
		for i in range(1,group.size()):
			if group[i] in s:return int(group[0])
	return -1

static func profile(item:Dictionary,label:="")->Dictionary:
	var base:=int(item.get("base_type",-1))
	var name0:=str(item.get("name","")) if label=="" else label
	var data:={"name":name0,"base":base,"icon":-1,"slot":"","stats":[],"skill":"","two":false,"en":"","col":int(item.get("col",-1))}
	match base:
		0,9:
			var w:Array=Values.WEAPONS.get(Values.STAFF if base==9 else int(item.get("sub_type",-1)),[])
			data.slot="WEAPON"
			if not w.is_empty():
				data.en=w[0]
				if w[0]=="battleaxe" and "战斧" in name0 and "双手战斧" not in name0:data.name=name0.replace("战斧","双手战斧")
				data.icon=_wp_icon(w[0],w[4])
				data.skill=w[4]
				data.two=w[5]=="NUM_SIZE_LEVELS"
				data.stats=[["基础伤害",w[1],1.,1],["基础命中",w[2],1.,1],["基础攻击延迟",w[3],.1,-1]]
		2:
			var a:Array=Values.ARMOUR.get(int(item.get("sub_type",-1)),[])
			if not a.is_empty():
				data.en=a[0]
				data.slot=a[3]
				data.icon=_arm_icon(a[0],a[3])
				if a[0]!="orb":
					data.stats=[["基础格挡" if a[3]=="OFFHAND" else "基础护甲",a[1],1.,1]]
					if a[3] in ["OFFHAND","BODY_ARMOUR"]:data.stats.append(["负重值",a[2],1.,-1])
		6:
			data.icon=by_text(name0)
			data.slot="RING" if data.icon==28 else ("AMULET" if data.icon==29 else "")
		1:data.icon=by_text(name0)
		3:data.icon=39
		5:data.icon=31
		7:data.icon=30
		8:data.icon=41
		10:data.icon=43
		11:data.icon=45 if "扇" in name0 or "fan of" in name0 else 46
		12:data.icon=40
		13:data.icon=42
		15:data.icon=44
		16:data.icon=47
	if data.icon==-1:data.icon=by_text(name0)
	# Parse only a visible, signed enchantment. Never derive it from item.plus.
	if base in [0,2] and data.stats.size()>0:
		var shown:=enchant_label(name0)
		if shown!="":data.stats.append(["附魔",int(shown),1.,1])
	return data

static func enchant_label(title:String)->String:
	var label:=title.strip_edges()
	var first:=label.get_slice(" ",0)
	if first.length()<2 or first.length()>4 or first.length()>=label.length():return ""
	if first[0] not in ["+","-"] or not first.is_valid_int():return ""
	return first

static func sheen(base:int,title:String)->float:
	if base not in [0,2]:return 0.
	var text:=enchant_label(title)
	var level:=int(text) if not text.is_empty() else 0
	return .55+.45*clampf(level/7.,0.,1.) if level>0 else 0.

static func lustre(item:Dictionary)->bool:
	return sheen(int(item.get("base",-1)),str(item.get("name","")))>0.

const NOISE_TEXT:={"Silent":"无声","Almost silent":"几乎无声","Quiet":"轻微","A bit loud":"稍响","Average":"一般","Loud":"响亮","Very loud":"很响","Very Loud":"很响","Extremely loud":"极响","Deafening":"震耳欲聋"}
static func item_description(s:String)->String:
	if "Noise:" not in s and "声响：" not in s:return s
	s=s.replace("Noise: ","声响：")
	for label:String in NOISE_TEXT:s=s.replace("声响："+label,"声响："+NOISE_TEXT[label])
	return s

static func name_only(s:String)->String:
	var txt:=DcssClient._strip_dcss_tags(s).strip_edges().trim_suffix(".").replace("（已备箭）","（当前预备）").replace("(quivered)","（当前预备）")
	if txt.length()>4 and txt.substr(1,3) in [" - "," + "," # "]:txt=txt.substr(4)
	for ending in WORN:
		if txt.ends_with(ending):return txt.trim_suffix(ending).strip_edges()
	return txt.strip_edges()

static func worn(text:String)->bool:
	var s:=text.strip_edges().trim_suffix(".")
	for suffix in WORN:
		if s.ends_with(suffix):return true
	return false

static func _item_for_row(raw:Dictionary,inv:Dictionary)->Dictionary:
	var hks=raw.get("hotkeys",[])
	if not hks is Array or hks.is_empty():return {}
	var letter:=int(hks[0])
	var tiles=raw.get("tiles",[])
	var top:int=int(tiles.back().get("t",-1)) if not tiles.is_empty() else -1
	var hit:={}
	for item:Dictionary in inv.values():
		if int(item.get("letter",-1))!=letter:continue
		var art:Array=item.get("tile",[])
		if top>=0 and not art.is_empty() and top!=int(art.back()):
			if name_only(str(raw.get("text","")))!=str(item.get("name","")):continue
		if not hit.is_empty():return {}
		hit=item
	return hit

static func menu_rows(items:Array,inv:Dictionary,floor_items:bool)->Array:
	var rows:=[]
	var group:=""
	for raw in items:
		if not raw is Dictionary:continue
		var text:=DcssClient._strip_dcss_tags(str(raw.get("text",""))).strip_edges()
		if text=="":continue
		if int(raw.get("level",2))<2:
			group=text.get_slice("（",0).get_slice(" (",0).strip_edges()
			if group in ["Carrion","尸体"]:group="遗骸"
			continue
		var choices:Array=raw.get("hotkeys",[])
		var k:=int(choices[0]) if not choices.is_empty() else 0
		var item:Dictionary={} if floor_items else _item_for_row(raw,inv)
		var prof:=profile(item,name_only(text).replace(" corpse","的尸体"))
		if int(prof.get("col",-1))<0 and raw.has("colour"):prof["col"]=int(raw.get("colour",-1))
		prof["key"]=k
		prof["group"]=group
		prof["worn"]=not floor_items and worn(text)
		prof["chosen"]=text.length()>=4 and text.substr(1,3) in [" + "," # "]
		prof["item_id"]=fingerprint(item)
		rows.append(prof)
	return rows

static func fingerprint(item:Dictionary)->String:
	# Exclude slot number, letter, ordering, hidden subtype and enchantment.
	if item.is_empty():return ""
	return str(int(item.get("base_type",-1)))+"|"+str(item.get("name","")).strip_edges()

static func gear_set(inv:Dictionary)->Dictionary:
	var counts:={}
	for item:Dictionary in inv.values():
		if int(item.get("base_type",-1)) not in [0,2,6,9] or str(item.get("name",""))=="":continue
		var id:=fingerprint(item)
		counts[id]=counts.get(id,0)+1
	return counts

static func gained(before:Dictionary,inv:Dictionary)->Array:
	var after:=gear_set(inv)
	var gains:=[]
	for item:Dictionary in inv.values():
		var key:=fingerprint(item)
		if int(after.get(key,0))>int(before.get(key,0)):
			var wanted:=profile(item)
			wanted["item_id"]=key
			gains.append(wanted)
			after[key]-=1
	return gains

static func equipped(rows:Array,focus:Dictionary)->Dictionary:
	# Extra rings and dual wielding have no single unambiguous comparison.
	if focus.get("worn",false) or focus.get("slot","") in ["","RING"]:return {}
	var result:={}
	for row:Dictionary in rows:
		if not row.worn or row.slot!=focus.slot:continue
		if not result.is_empty():return {}
		result=row
	return result

static func options(text:String)->Array:
	var actions:=[]
	for entry in OPTIONS:
		if entry[0] in text:actions.append(entry)
	return actions

static func signed_number(x:int)->String:
	return ("+" if x>0 else "")+str(x)

static func value(row:Array,delta:=false)->String:
	var n:=int(row[1])
	var s:=str(n) if float(row[2])==1. else ("%.1f" % (float(n)*float(row[2])))
	if (delta or row[0] in ["基础命中","附魔"]) and n>0:s="+"+s
	return s

static func metrics(gear:Dictionary,other:Dictionary)->Array:
	var result:=[]
	for row:Array in gear.get("stats",[]):
		var line:={"label":row[0],"now":"","next":value(row),"change":"","sign":0}
		for old:Array in other.get("stats",[]):
			if old[0]!=row[0]:continue
			var diff:=int(row[1])-int(old[1])
			line.now=value(old)
			line.sign=signi(diff*int(row[3]))
			line.change=value([row[0],diff,row[2]],true) if diff!=0 else "相同"
			break
		result.append(line)
	return result

# A comparison at pickup must use the actual slot, never a remembered name.
# Capturing just the text lets the ribbon outlive a later inventory patch.
static func quick_view(gear:Dictionary,p:Dictionary)->Dictionary:
	var summary:={"vs":"","picks":[],"note":""}
	if gear.get("slot","")=="WEAPON" and gear.get("two",false) and str(p.get("haoke_shield",""))!="":
		summary.note="双手武器  ·  先腾出副手"
		return summary
	var other:={}
	if gear.get("slot","")=="WEAPON" and int(p.get("offhand_index",-1))<0:
		var k:=int(p.get("weapon_index",-1))
		var held:Dictionary=p.get("inv",{}).get(str(k),{}) if k>=0 else {}
		if int(held.get("base_type",-1)) in [0,9]:other=profile(held)
	if not other.get("stats",[]).is_empty() and not gear.get("stats",[]).is_empty():
		summary.vs=other.name
		var changes:=metrics(gear,other)
		for key in ["基础伤害","基础攻击延迟","附魔","基础命中"]:
			for m:Dictionary in changes:
				if m.label!=key or m.sign==0:continue
				var short:String="基础延迟" if key=="基础攻击延迟" else key
				summary.picks.append([short+" "+str(m.change),m.sign])
				if summary.picks.size()==2:return summary
		if summary.picks.is_empty():summary.note="已知数值相同  ·  查看特性"
	else:
		for entry:Array in gear.get("stats",[]):
			summary.picks.append([str(entry[0])+" "+value(entry),0])
			if summary.picks.size()==2:break
	return summary

static func readable_origin(body:String)->String:
	var lines:=body.split("\n")
	for i in lines.size():
		if " on level " not in lines[i]:continue
		var place:=source_note(lines[i])
		if place!="":lines[i]="来源　"+place
	return "\n".join(lines)

static func text_plain(text:String)->String:
	return DcssClient._strip_dcss_tags(text.replace("->","→").replace("If you switch to wearing this armour:","如果换上这件护甲：").replace("It is an uncommon 药水.","这类药水不太常见。").replace("It is a rare 药水.","这类药水十分稀有。").replace("It is a common 药水.","这类药水比较常见。")).replace("_________________","").replace("It hits all enemies adjacent to the wielder, dealing less damage to those not targeted.","也会击中相邻的其他敌人，对它们造成较低伤害。").strip_edges()

static func source_note(text:String)->String:
	# Only the origin explicitly printed by the engine belongs on the card.
	for line in text.split("\n"):
		var ln:=str(line).strip_edges().trim_suffix(".")
		var marker:=" on level "
		if not marker in ln:continue
		var left:=ln.get_slice(marker,0).strip_edges()
		var level:=ln.get_slice(marker,1).get_slice(" ",0)
		if not level.is_valid_int():continue
		var where:=ln.get_slice(" of the ",1)
		if where=="Dungeon" or where=="主地牢":where="地牢"
		if where.is_empty() or where.length()>16:continue
		var place:=where+"第"+level+"层"
		if left.begins_with("You took it off "):
			return place+"   ·   "+left.trim_prefix("You took it off ").trim_prefix("a ").trim_prefix("an ").trim_prefix("the ")+"掉落"
		if left.begins_with("You found it"):return place+"   ·   探索所得"
		if left.begins_with("You bought it"):return place+"   ·   购得"
	return ""

static func insight(body:String,equip:Dictionary)->String:
	# Extract the core's already-displayed estimates. Do not simulate player AC
	# or use a made-up DPS score. The full description is always accessible.
	var details:=PackedStringArray()
	if equip.get("slot","")=="WEAPON":
		for part in [["综合伤害评级：","伤害评级"],["当前攻击延迟：","当前延迟"],["当前技能等级：","技能"]]:
			if not part[0] in body:continue
			var token:=body.get_slice(part[0],1).strip_edges().get_slice(" ",0).get_slice("\n",0).get_slice("；",0).trim_suffix(".")
			if token.is_valid_float():details.append(part[1]+" "+token)
		if "双手武器" in body:details.append("双手")
		elif "单手武器" in body:details.append("单手")
		elif equip.get("two",false):details.append("双手")
	elif not equip.get("worn",false):
		for raw in body.split("\n"):
			var line:=str(raw)
			if not "→" in line or not "(" in line:continue
			for pair in [["（AC）","护甲"],["（EV）","闪避"],["（SH）","格挡"],[" (AC)","护甲"],[" (EV)","闪避"],[" (SH)","格挡"]]:
				if not pair[0] in line:continue
				var diff:=line.get_slice("→",1).get_slice(")",0).strip_edges()
				if diff.is_valid_float():details.append(pair[1]+"预计 "+diff)
				break
			if details.size()>=3:break
	return "    ".join(details)

static func trait_text(item:Dictionary,other:Dictionary,shield:bool,body:String)->String:
	if item.get("slot","")=="WEAPON":
		if shield and ("双手武器" in body or item.get("two",false)):
			return "双手武器会占用副手，换装前先检查盾牌。"
		if item.get("en","")=="quick blade":return "速刃一次出手能连击两次，单击伤害只是一部分。"
		if not other.is_empty() and item.skill!=other.skill and Skills.has(other.skill) and Skills.has(item.skill):
			var current:=str(Skills[other.skill])
			match item.skill:
				"SHORT_BLADES":
					if other.skill=="AXES":return "换下斧头就不能横扫了。用短刃靠近熟睡的敌人，试试背刺。"
					return "从%s换成短刃，趁敌人熟睡或分心时贴近背刺。"%current
				"AXES":return "从%s换成斧类，攻击时也能劈中身边的其他敌人。"%current
				"POLEARMS":return "从%s换成长柄武器，敌人离你两格时就能尝试突刺。"%current
				"RANGED_WEAPONS":return "从%s换成远程武器，趁敌人还没贴身就开始射击。"%current
				"LONG_BLADES":return "从%s换成长刃，敏捷和长刃技能都会影响伤害。"%current
			if other.skill=="AXES":return "斧头换成%s后，普攻只打单个目标。守住窄道，逐个迎击。"%str(Skills[item.skill])
			return "从%s换成%s，留意新武器的技能等级和当前延迟。"%[current,Skills[item.skill]]
		return TRAITS.get(item.get("skill",""),"基础攻击延迟越低，出手越快。当前速度还受技能等影响。")
	if item.get("slot","")=="RING":return "可佩戴多枚戒指，替换位置由游戏中的实际选择决定。"
	return TRAITS.get(item.get("slot",""),"查看完整说明，留意附加效果和佩戴限制。")
