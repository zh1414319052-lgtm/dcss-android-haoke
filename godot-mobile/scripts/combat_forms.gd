extends RefCounted
## Key poses for standard strikes. Times are fractions of a single Crawl action.
## Each key holds a palm offset from the shoulders, blade pitch/yaw/bank, and
## upper body pitch/yaw/roll. No random calls, hit boxes or extra attacks.
const STAFF:=["qstaff","spear","trident","barbed","glaive","halberd","astaff","dstaff"]
const TWO:=["greataxe","greatsword","heavy_flail","great_mace","maul","spiked","giant_club"]
const EDGE:=["axe","hand_axe","greataxe","warpick"]
const LIGHT:=["jdagger","dagger","rapier","shortsword","wand"]
const WEIGHT:=["mace","warhammer","club","flail","heavy_flail","star","maul","great_mace","giant_club","spiked"]
const CYCLE:=[0,1,2,0,3,1,0,2,3,0,1,3,2,1]
const CASTER:=["Fire Elementalist","Air Elementalist","Earth Elementalist","Ice Elementalist","Conjurer","Hedge Wizard","Alchemist","Necromancer","Summoner","Enchanter"]
const NONE:=["","unarmed"]
const TWIN:=["glaive","halberd","spear","trident","barbed","qstaff"]
static func two_hand(key:String,shield:bool)->bool:
	return not shield and (key in TWIN or key in TWO or key=="crossbow")
static func style(key:String,job:String,guarded:bool,serial:int,sweep:bool,crit:bool)->String:
	var row:=[]
	var wild:=job=="Berserker"
	var arena:=job=="Gladiator"
	var quick:=job in ["Artificer","Hunter","Brigand"]
	var soft:=job in CASTER
	var defender:=job=="Fighter" or guarded
	if key in NONE:
		row=["jab","hook","palm","drive"] if not soft else ["palm","snap","jab","hook"]
	elif key in TWIN:
		if key in ["glaive","halberd"] or key=="qstaff":
			row=["scythe","point","pole_high","lever"]
		else:row=["point","lever","step","scythe"] if arena else ["step","point","pole_high","lever"]
	elif key in TWO:
		row=["hew","pivot","anvil","split"] if not wild else ["anvil","split","hew","pivot"]
	elif key in LIGHT:
		row=["needle","draw","quick","cross"] if quick else ["quick","cross","needle","draw"]
		if key=="rapier":row=["needle","lance","draw","quick"]
	elif key in EDGE:
		row=["split","wheel","return","hew"]
		if wild:row=["anvil","reap","pivot","lift"]
		elif defender:row=["hew","wheel","return","split"]
		elif quick:row=["lift","return","wheel","hew"]
	elif key in WEIGHT:
		row=["snap","lift","reap","hammer"] if quick else ["hammer","wheel","lift","split"]
		if wild:row=["anvil","pivot","hammer","reap"]
	elif key in ["astaff","dstaff"]:
		row=["staff","hammer","point","lever"]
	elif key=="whip":
		row=["snap","return","pivot","cross"]
	else:
		row=["cross","return","lance","lift"] if not defender else ["split","lance","cross","return"]
		if wild:row=["reap","cross","anvil","lift"]
	var index:int=CYCLE[serial%CYCLE.size()]
	if sweep and key in EDGE and index in [0,3]:return "reap" if wild else "wheel"
	if crit and index==2 and key in WEIGHT:return "anvil"
	return row[index]

static func key(p:Vector3,r:Vector3,torso:Vector3)->Array:
	return [p,r,torso]
static func between(a:Array,b:Array,u:float)->Array:
	return [a[0].lerp(b[0],u),a[1].lerp(b[1],u),a[2].lerp(b[2],u)]

## One pose while moving, another while squaring up to a visible enemy.
static func guard(tool:String,shield:bool,job:String,guard0:float,run:float,swing:float,breath:float,check:float)->Array:
	var busy:=guard0*(1.-run*.48)
	var hand:=Vector3(-.302,-.414,.202)
	var blade:=Vector3(.231,-.274,.107)
	var body:=Vector3(.0,.0,.0)
	if tool in TWIN and not shield:
		hand=Vector3(-.224,-.306,.284)
		blade=Vector3(.301,.974,.243)
		body.y=-.127
	elif tool in TWO and not shield:
		hand=Vector3(-.18,-.251,.359)
		blade=Vector3(.873,.702,-.22)
		body.y=.064
	elif tool in STAFF:
		hand=Vector3(-.327,-.31,.238)
		blade=Vector3(1.238,-.364,.025)
	elif tool in LIGHT:
		hand=Vector3(-.294,-.329,.237)
		blade=Vector3(.036,-.225,.361)
	elif tool in NONE:
		hand=Vector3(-.289,-.459,.111)
		blade=Vector3(.365,-.284,.123)
	elif tool in EDGE:
		hand=Vector3(-.342,-.357,.214)
		blade=Vector3(.163,-.538,-.083)
		if job=="Berserker":
			hand=Vector3(-.386,-.424,.151)
			blade=Vector3(-.229,-.538,.337)
	elif tool in WEIGHT:
		hand=Vector3(-.339,-.404,.183)
		blade=Vector3(-.317,-.51,.112)
	if shield:
		body.y-=.062*busy
		hand.x-=.027
	if job in CASTER:blade.z-=.121
	var support:=two_hand(tool,shield)
	var sway:=.22 if support else 1.
	hand+=Vector3(-.021*run+.021*swing,.118*busy+.012*breath+.028*run+.095*check,.11*busy+.078*swing*sway+.041*check)
	blade.x+=.212*busy+.034*breath-.14*run+.06*swing+.347*check
	blade.y+=.21*busy*sway-.078*run+.046*breath+.274*check
	blade.z+=.133*swing*sway-.116*check
	return key(hand,blade,body)

## Palm, weapon and trunk poses at coil, impact and follow-through. Keeping
## the edge plane in the score makes horizontal cuts lead with the edge too.
static func score(kind:String)->Array:
	match kind:
		"hew":return [
			key(Vector3(-.392,.058,.137),Vector3(1.39,-.549,.192),Vector3(-.081,-.413,-.043)),
			key(Vector3(-.145,-.133,.519),Vector3(-.153,-.018,.318),Vector3(.213,.317,-.089)),
			key(Vector3(-.035,-.354,.397),Vector3(-.477,.164,.166),Vector3(.25,.54,-.163))]
		"wheel":return [
			key(Vector3(-.49,-.234,.023),Vector3(.184,-1.206,-1.213),Vector3(.087,-.62,-.14)),
			key(Vector3(-.209,-.226,.489),Vector3(-.068,.091,-1.471),Vector3(.172,.251,.104)),
			key(Vector3(.017,-.24,.448),Vector3(.092,.864,-1.171),Vector3(.169,.736,.111))]
		"return":return [
			key(Vector3(-.081,-.238,.419),Vector3(.255,.921,1.615),Vector3(.116,.584,.076)),
			key(Vector3(-.139,-.177,.543),Vector3(.037,-.034,1.541),Vector3(.047,.256,.078)),
			key(Vector3(-.432,-.114,.256),Vector3(.349,-1.151,1.212),Vector3(.031,-.414,-.157))]
		"split":return [
			key(Vector3(-.196,.181,.254),Vector3(1.49,-.353,.041),Vector3(-.142,-.272,-.06)),
			key(Vector3(-.091,-.09,.538),Vector3(.064,-.044,.104),Vector3(.241,.248,-.122)),
			key(Vector3(-.146,-.393,.358),Vector3(-.643,-.137,.189),Vector3(.365,.394,-.107))]
		"anvil":return [
			key(Vector3(-.331,.337,.044),Vector3(1.843,.124,-.063),Vector3(-.219,-.478,-.147)),
			key(Vector3(-.118,-.086,.505),Vector3(.083,.015,.109),Vector3(.291,.417,-.124)),
			key(Vector3(-.056,-.374,.361),Vector3(-.758,.082,-.19),Vector3(.43,.61,-.136))]
		"reap":return [
			key(Vector3(-.519,-.316,-.083),Vector3(-.339,-1.33,-1.541),Vector3(.197,-.768,-.229)),
			key(Vector3(-.194,-.236,.506),Vector3(-.129,.081,-1.712),Vector3(.194,.371,.173)),
			key(Vector3(.093,-.039,.405),Vector3(.322,1.126,-1.644),Vector3(.022,.822,.318))]
		"pivot":return [
			key(Vector3(-.214,.102,.294),Vector3(1.041,.616,1.168),Vector3(-.178,.399,.157)),
			key(Vector3(-.103,-.126,.515),Vector3(.139,-.08,1.284),Vector3(.183,.282,.047)),
			key(Vector3(-.43,-.282,.224),Vector3(-.268,-1.018,1.252),Vector3(.252,-.529,-.189))]
		"lift":return [
			key(Vector3(-.39,-.452,.072),Vector3(-.448,-.876,-1.932),Vector3(.234,-.55,-.232)),
			key(Vector3(-.219,-.178,.49),Vector3(-.154,.071,-2.287),Vector3(.129,.319,.147)),
			key(Vector3(-.052,.073,.388),Vector3(.791,.286,-2.571),Vector3(-.114,.511,.174))]
		"hammer":return [
			key(Vector3(-.385,-.013,.148),Vector3(1.214,-.689,.0),Vector3(-.076,-.32,-.047)),
			key(Vector3(-.148,-.12,.503),Vector3(-.09,.019,.043),Vector3(.192,.31,-.068)),
			key(Vector3(-.195,-.275,.423),Vector3(-.424,-.165,.056),Vector3(.341,.374,-.103))]
		"lance","needle":return [
			key(Vector3(-.324,-.219,.146),Vector3(.024,.162,-.586),Vector3(.051,-.502,-.126)),
			key(Vector3(-.081,-.094,.594),Vector3(.024,.013,-.927),Vector3(.214,.566,.043)),
			key(Vector3(-.15,-.185,.384),Vector3(.042,-.115,-.599),Vector3(.111,.416,.047))]
		"draw":return [
			key(Vector3(-.148,-.363,.296),Vector3(.012,.49,1.432),Vector3(.159,.161,.066)),
			key(Vector3(-.187,-.249,.541),Vector3(.094,.026,1.778),Vector3(.21,.493,.119)),
			key(Vector3(-.452,-.163,.23),Vector3(.463,-.78,1.709),Vector3(-.004,-.33,-.141))]
		"quick":return [
			key(Vector3(-.24,.024,.237),Vector3(.225,-.04,.232),Vector3(-.012,-.351,-.139)),
			key(Vector3(-.079,-.061,.56),Vector3(-.16,-.026,.057),Vector3(.19,.471,-.031)),
			key(Vector3(-.155,-.238,.418),Vector3(-.193,-.22,.342),Vector3(.264,.34,-.154))]
		"cross":return [
			key(Vector3(-.427,-.073,.19),Vector3(.724,-.879,-.716),Vector3(.002,-.462,-.142)),
			key(Vector3(-.149,-.174,.527),Vector3(.109,.072,-.841),Vector3(.167,.317,-.033)),
			key(Vector3(-.041,-.344,.386),Vector3(-.26,.693,-.611),Vector3(.28,.742,.048))]
		"point","step":return [
			key(Vector3(-.243,-.348,.161),Vector3(.035,.47,.057),Vector3(.105,-.53,.074)),
			key(Vector3(-.097,-.199,.327),Vector3(.012,.124,.063),Vector3(.131,.278,-.017)),
			key(Vector3(-.19,-.273,.247),Vector3(.162,.396,.039),Vector3(.076,.044,.069))]
		"lever":return [
			key(Vector3(-.317,-.382,.196),Vector3(.654,.907,-.033),Vector3(.202,-.451,-.18)),
			key(Vector3(-.153,-.239,.351),Vector3(.236,.132,-.566),Vector3(.166,.231,.068)),
			key(Vector3(-.226,-.141,.323),Vector3(.637,.69,-.8),Vector3(.061,.431,.165))]
		"pole_high":return [
			key(Vector3(-.31,.052,.296),Vector3(1.006,.522,-.349),Vector3(-.122,-.382,-.076)),
			key(Vector3(-.15,-.118,.346),Vector3(-.125,.157,-.142),Vector3(.193,.261,-.133)),
			key(Vector3(-.134,-.254,.329),Vector3(-.356,.261,-.076),Vector3(.294,.351,-.137))]
		"scythe":return [
			key(Vector3(-.043,-.288,.342),Vector3(.094,1.24,1.417),Vector3(.133,.534,.227)),
			key(Vector3(-.141,-.235,.334),Vector3(.062,.014,1.318),Vector3(.159,.11,.084)),
			key(Vector3(-.32,-.177,.279),Vector3(.071,-.697,1.37),Vector3(.227,-.545,-.158))]
		"staff":return [
			key(Vector3(-.37,-.099,.156),Vector3(1.354,-.462,.079),Vector3(.01,-.271,-.139)),
			key(Vector3(-.218,-.168,.494),Vector3(.27,.12,.0),Vector3(.154,.304,.059)),
			key(Vector3(-.179,-.234,.401),Vector3(-.041,.388,-.259),Vector3(.237,.536,.141))]
		"palm","drive","jab":return [
			key(Vector3(-.262,-.193,.182),Vector3(1.144,-.317,.0),Vector3(.163,-.491,-.102)),
			key(Vector3(-.062,-.097,.576),Vector3(1.262,.0,.0),Vector3(.266,.58,.078)),
			key(Vector3(-.151,-.141,.403),Vector3(1.132,-.047,.0),Vector3(.121,.395,.044))]
		"hook":return [
			key(Vector3(-.464,-.19,.082),Vector3(.873,-.893,-.139),Vector3(.074,-.486,-.12)),
			key(Vector3(-.096,-.101,.518),Vector3(1.016,.031,-.515),Vector3(.149,.421,.121)),
			key(Vector3(.06,-.156,.344),Vector3(.776,.995,-.47),Vector3(.137,.789,.159))]
		_:return [
			key(Vector3(-.371,.093,.194),Vector3(.803,-.486,.237),Vector3(-.117,-.376,-.092)),
			key(Vector3(-.098,-.142,.549),Vector3(-.046,.028,-.128),Vector3(.241,.511,.027)),
			key(Vector3(-.103,-.277,.311),Vector3(-.254,.31,-.16),Vector3(.192,.376,.138))]


static func pose(rest:Array,kind:String,time:float,pitch:float,weight:float,role:String,tool:String,mode:String)->Array:
	if time<=.0001:return rest
	var list:=score(kind)
	var load0:Array=list[0]
	var hit:Array=list[1]
	var follow:Array=list[2]
	var linear:=kind in ["needle","quick","step","point","lance","jab","palm","drive"]
	var swift:=tool in LIGHT or tool in NONE
	var charge:=.231 if swift else (.308 if weight>.632 else .274)
	var end:=.633 if linear else .704
	var aim:=pitch-.036
	hit[1].x+=aim*(.73 if not linear else .961)
	hit[0].y+=aim*(.232 if not swift else .483)
	hit[2].x-=aim*.28
	follow[1].x+=aim*.33
	follow[0].y+=aim*.136
	# Weapon-specific path lengths and counterbalance.
	if kind=="drive":
		hit[0].y-=.135
		hit[2].x+=.189
		load0[0].y-=.173
	if kind=="palm":
		hit[0].y+=.101
		hit[1].x-=.197
		load0[0].x+=.106
		load0[2].y+=.248
	if kind=="step":
		load0[0].y+=.121
		load0[1].x+=.449
		hit[2].y+=.184
		hit[0].z+=.086
	if kind=="needle":
		load0[0].y+=.116
		hit[1].z-=.341
		hit[0].x-=.047
		follow[0].x-=.079
	if role=="Berserker":
		load0[2]*=1.132
		follow[2]*=1.103
		follow[0].z+=.051
	elif role in CASTER:
		load0[0].y+=.038
		load0[2].x-=.046
		follow[0].z-=.039
	elif role in ["Hunter","Artificer"]:
		load0[0].z+=.06
		follow[2]*=.842
	elif role=="Gladiator":
		load0[2].z-=.118
		follow[2].y+=.14
	if mode=="block":
		follow=between(hit,load0,.522)
		follow[0].y+=.086
		end=.598
	elif mode=="miss":
		follow[2].x+=.098
		follow[1].y+=.078
		end+=.059
	var res:Array
	if time<charge:
		var p:=time/charge
		res=between(rest,load0,smoothstep(.0,.97,p))
		res[0]+=Vector3(-.068,-.047,.019)*sin(PI*p)
		res[1].x-=sin(p*PI)*.27
	elif time<.49:
		var p:=inverse_lerp(charge,.49,time)
		var speed:=p*p*(1.844-.844*p)
		res=between(load0,hit,speed)
		var arc:=sin(PI*p)
		if not linear:
			res[0].z+=.121*arc
			res[0].x-=.079*arc if kind not in ["return","scythe"] else .0
			res[1].x+=.105*arc
		else:
			res[0].y+=.033*arc
			res[1].x-=.081*arc
	elif time<end:
		var p:=inverse_lerp(.49,end,time)
		res=between(hit,follow,p*(2.-p))
	else:
		var p:=inverse_lerp(end,1.,time)
		res=between(follow,rest,smoothstep(.0,1.,p))
		res[0].z+=.028*sin(PI*p)
		res[0].y-=sin(PI*p)*(.046 if linear else .093)
		res[1].x-=sin(PI*p)*.082
	return res
