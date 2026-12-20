extends RefCounted
## Illustrated notes for the fire and air starting books. Game state is taken
## only from the visible menu, learned list, level and current MP.
const SHEET=preload("res://assets/ember/sigils.png")
const FIRE=preload("res://assets/ember/phoenix.png")
const EN:=["Foxfire","Scorch","Inner Flame","Volatile Blastmotes","Flame Wave","Shock","Static Discharge","Swiftness","Airstrike"]
const ZH:=["狐火术","灼烧术","焚心内焰","易爆轰尘","烈焰波","电击术","静电释放","迅捷术","疾风打击"]
const SHORT:=["狐火","灼烧","内焰","轰尘","焰波","电击","静电","迅捷","疾风"]
const SCHOOLS:=["咒法 / 火焰","火焰","妖术 / 火焰","火焰 / 传送","咒法 / 火焰","咒法 / 气系","咒法 / 气系","气系","气系"]
const NOTES:=[
	["召出两簇狐火，自动追击附近的敌人。","给两侧留出空位。别和狐火交换位置，它会熄灭。"],
	["随机灼烧一个敌人，受伤者会暂时降低火焰抗性。","只剩一名强敌时，更容易把火力集中在它身上。"],
	["让敌人受击时放出火焰，死亡时爆炸。","先拉开距离，别被爆炸波及。"],
	["身边的爆尘碰到生物或明火会爆炸并推开邻近生物。","施放后尽快离开爆尘，自己也能引爆它。"],
	["火焰向四周扩散，适合对付一群靠近的敌人。","原地等待可让火浪继续扩大，记得留足魔力。"],
	["向指定方向放电，闪电会在墙面反弹。","找好角度，去程和回程都能打到同一个敌人。"],
	["电流从身边的目标跳向相邻的生物。","电流也可能跳回你身上。"],
	["借风加速移动，结束后会暂时行动迟缓。","尽量在加速结束前到达安全的位置。"],
	["让狂风撕扯一个敌人，周围空位越多伤害越高。","等目标离开墙角或走出人群。"]
]
const TINT:=[Color("ffac5d"),Color("ffcc78"),Color("f893ba"),Color("d6a1ff"),Color("ff945a"),Color("86eaff"),Color("a7b3ff"),Color("84fbd8"),Color("8ee8ef")]
const Y:=[0.,405.,810.,1254.]

static func picture(i:int)->Texture2D:
	return FIRE if i==0 or i==4 else SHEET

static func region(i:int)->Rect2:
	if i==0 or i==4:
		var edge:=FIRE.get_width()*.5
		return Rect2(0. if i==0 else edge,0.,edge,FIRE.get_height()).grow(-3.)
	var row:=floori(i/3.)
	return Rect2(418.*(i%3),Y[row],418.,Y[row+1]-Y[row]).grow(-5.)

static func n_of(s:String)->int:
	var n:=EN.find(s)
	return ZH.find(s) if n<0 else n

static func letter(k:int)->bool:
	return (k>=97 and k<=122) or (k>=65 and k<=90)

# JSON numbers arrive as floats. Never coerce a malformed key into a
# different, valid letter or let a partial identity inherit a previous pin.
static func whole(n)->bool:
	return (n is int or n is float) and is_finite(float(n)) and absf(float(n))<1000000. and float(n)==floor(float(n))

static func valid(sp)->bool:
	if not sp is Dictionary or not whole(sp.get("k")) or not letter(int(sp.k)):return false
	if not sp.get("en") is String or sp.en.strip_edges().is_empty() or sp.en.length()>72 or not sp.get("zh") is String:return false
	for k in ["mp","fail","tgt","el"]:
		if not whole(sp.get(k)):return false
	return int(sp.mp)>=0 and int(sp.fail)>=0 and int(sp.fail)<=100

static func chosen(p:Dictionary,run:Dictionary)->Dictionary:
	if not p.get("haoke_spells") is Array or not p.get("name") is String or p.name.is_empty():return {}
	if run.get("name")!=p.name or not run.get("sigil","") is String:return {}
	var pin:String=run.get("sigil","")
	if pin=="-":return {}
	var prior:Dictionary={}
	var seen:={}
	for sp in p.haoke_spells:
		if not valid(sp) or seen.has(int(sp.k)) or seen.has(sp.en):return {}
		seen[int(sp.k)]=true
		seen[sp.en]=true
		if pin==sp.en or (pin=="" and prior.is_empty() and sp.en in ["Foxfire","Shock"]):prior=sp
	return prior

static func complete(m:Dictionary,items:Array)->bool:
	if not whole(m.get("total_items")) or not whole(m.get("chunk_start")) or items.is_empty():return false
	return int(m.chunk_start)==0 and int(m.total_items)==items.size()

static func title(m:Dictionary)->String:
	var raw=m.get("title","")
	return DcssClient._strip_dcss_tags(str(raw.get("text","") if raw is Dictionary else raw)).strip_edges()

static func is_cast(m:Dictionary)->bool:
	if m.get("tag")!="spell":return false
	var s:=title(m).to_lower()
	return s.begins_with("your spells (cast)") or s.begins_with("法术 （施放）") or s.begins_with("法术（施放）")

static func is_memory(m:Dictionary)->bool:
	if m.get("tag")!="spell":return false
	var s:=title(m).to_lower()
	return s.begins_with("法术 （记忆）") or s.begins_with("法术（记忆）") or s.begins_with("spells (memorise)")

static func hotkey(it)->int:
	if not it is Dictionary or not it.get("hotkeys") is Array or it.hotkeys.is_empty() or not whole(it.hotkeys[0]):return 0
	if not whole(it.get("level")) or int(it.level)<2:return 0
	var k:=int(it.hotkeys[0])
	return k if letter(k) else 0

static func plain(it:Dictionary,k:int)->String:
	var raw:=DcssClient._strip_dcss_tags(str(it.get("text",""))).strip_edges()
	if raw.length()>=3 and raw[0]==String.chr(k) and raw[1]==" " and raw[2] in ["-","+"]:raw=raw.substr(3).strip_edges()
	elif raw.begins_with("+ ") or raw.begins_with("- "):raw=raw.substr(2).strip_edges()
	return raw

static func in_menu(it:Dictionary,sp:Dictionary)->bool:
	if not valid(sp) or hotkey(it)!=int(sp.k) or not it.get("text") is String:return false
	if it.hotkeys.size()!=1:return false
	var raw:=plain(it,int(sp.k))
	for name in [sp.en,sp.zh]:
		if name!="" and (raw==name or raw.begins_with(name+"  ") or raw.begins_with(name+"\t")):return true
	return false

static func read(it:Dictionary,learn:bool,p:Dictionary)->Dictionary:
	var k:=hotkey(it)
	if not letter(k):return {}
	var raw:=plain(it,k)
	var re:=RegEx.new()
	if re.compile(r"^(.+?)\s{2,}(.+?)\s{2,}([<>]?\d+%)\s+([1-9])$")!=OK:return {}
	var parts:=re.search(raw)
	if learn:
		if not parts:return {}
		var name:=parts.get_string(1)
		var id:=n_of(name)
		var rank:=int(parts.get_string(4))
		return {"k":k,"name":ZH[id] if id>=0 else name,"id":id,"school":parts.get_string(2),"rank":rank,"rate":parts.get_string(3),"mp":-1,"target":false,"unready":rank>int(p.xl),"en":""}
	for sp in p.get("haoke_spells",[]):
		if not valid(sp) or not in_menu(it,sp):continue
		var id:=EN.find(sp.en)
		var rank:=int(parts.get_string(4)) if parts else 0
		var name:String=sp.zh if sp.zh!="" else sp.en
		var school:String=SCHOOLS[id] if id>=0 else (parts.get_string(2) if parts else "")
		return {"k":k,"name":name,"id":id,"school":school,"rank":rank,"rate":parts.get_string(3) if parts else str(int(sp.fail))+"%","mp":int(sp.mp),"target":int(sp.tgt)!=0,"unready":int(sp.mp)>int(p.mp),"en":sp.en}
	return {}

static func translate(message:String)->String:
	if message.begins_with("Memorise "):
		var rx:=RegEx.new()
		rx.compile(r"^Memorise (.{1,75}), consuming (\d+) spell levels? and leaving (\d+)\?$")
		var found:=rx.search(message)
		if found:
			var nm:=found.get_string(1)
			var n:=EN.find(nm)
			return "记忆「%s」？消耗 %s 级法术位，还剩 %s 级。" % [ZH[n] if n>=0 else nm,found.get_string(2),found.get_string(3)]
	return message
