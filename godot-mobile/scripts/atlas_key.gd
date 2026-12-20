extends RefCounted
## The two map sizes and the first-floor guide share one legend. Icons are paths,
## so their silhouettes survive downscaling and don't depend on emoji fonts.
const Art=preload("res://scripts/ember_art.gd")
const DARK=Color("071322")
const DOWN=Color("62ffcb")
const UP=Color("8ed3ff")
const EXIT=Color("ffac77")
const SIDE=Color("d5a2ff")
const HERO=Color("ffda73")
const HOSTILE=Color("ff604b")
const NONE=Vector2i(-999,-999)
const WAYPOINTS=["stairs_down","stairs_up","escape_up"]
const PLACES=["hatch_down","hatch_up","branch_down","branch_up","temple","portal_down","portal_up","transporter","abyss","shop","altar","trap","statue"]
const TITLES={
	"hatch_down":["单向下行口","Hatch down"],"hatch_up":["单向上行口","Hatch up"],"hatch":["单向口","Hatch"],
	"stairs_down":["下行楼梯","Downstairs"],"stairs_up":["上行楼梯","Upstairs"],
	"escape_up":["地牢出口","Dungeon exit"],"branch_down":["分支入口","Branch entrance"],
	"branch_up":["分支出口","Branch return"],"temple":["神庙","Temple"],"shop":["商店","Shop"],
	"portal_down":["传送门","Portal"],"portal_up":["返回传送门","Return portal"],
	"transporter":["传送器","Transporter"],"abyss":["深渊之门","Abyss gate"],
	"altar":["祭坛","Altar"],"trap":["陷阱","Trap"],"statue":["雕像","Statue"],
	"door_open":["敞开的门","Open door"],"door_closed":["关着的门","Closed door"],
	"door_clear":["透明门","Clear door"],"door_sealed":["封印门","Sealed door"],
	"door_runed":["符文门","Runed door"],"wall":["墙壁","Wall"],"hero":["你","You"],
	"tree":["树木","Tree"],"water_shallow":["浅水","Shallows"],"water_deep":["深水","Deep water"],
	"sea_edge":["海岸","Coast"],"lava":["熔岩","Lava"],"lava_edge":["熔岩岸","Lava shore"],
	"fountain":["喷泉","Fountain"],"floor":["地面","Floor"],"hostile":["敌人","Enemy"],
	"friend":["友军","Ally"],"neutral":["中立生物","Neutral"],"item":["物品","Item"],
	"cloud":["云雾","Cloud"],"mark":["墙上标记","Chalk mark"],"passage":["分支","Branch"],
	"door":["门","Door"],"water":["水域","Water"],"portal":["传送","Portal"]
}
static var zh:=OS.get_locale_language().to_lower()=="zh"

static func say(cn:String,en:String)->String:
	return cn if zh else en

# Commands are not terrain. Altars, transporters and hatches can use the
# same command as a staircase. Public feature IDs: dungeon-feature-type.h,
# TAG_MAJOR_VERSION 34. Only use them for already revealed cells.
static func feature(c:Dictionary)->String:
	var k:=str(c.get("hf","unseen"))
	if k not in ["stairs_down","stairs_up"]:return k
	var id:=int(c.get("f",0))
	if k=="stairs_down":
		if id==45:return "hatch_down"
		if str(c.get("hs","")).begins_with("altar_"):return "altar"
		if c.get("hl","")=="传送阵":return "transporter"
		if id>0 and (id<42 or id>44):return "portal_down"
	else:
		if id==49:return "hatch_up"
		if id>0 and (id<46 or id>48):return "portal_up"
	return k

static func title(k:String)->String:
	if k.begins_with("wall_"):k="wall"
	if k.begins_with("fountain_"):k="fountain"
	return TITLES.get(k,TITLES.floor)[0 if zh else 1]

static func hue(k:String)->Color:
	match k:
		"stairs_down":return DOWN
		"stairs_up":return UP
		"escape_up":return EXIT
		"hatch_down","hatch_up","hatch":return Color("ffcb63")
		"hero":return HERO
		"shop","door":return Color("ffcc71")
		"altar","temple":return Color("ffd6ab")
		"trap","lava":return Color("ff9250")
		"friend":return Color("a0f67e")
		"neutral","statue":return Color("bbcde4")
		"hostile","elite":return HOSTILE
		"item":return Color("fff0bc")
		"water","fountain":return Color("62d4f8")
		"mark":return Color.WHITE
	return SIDE

static func _path(c:CanvasItem,p:Vector2,r:float,pts:Array,tint:Color,w:=0.)->void:
	var path:=PackedVector2Array()
	for j in range(0,pts.size(),2):path.append(p+Vector2(pts[j],pts[j+1])*r)
	if w>0.:c.draw_polyline(path,tint,w,true)
	else:c.draw_colored_polygon(path,tint)

static func badge(c:CanvasItem,p:Vector2,k:String,r:float)->void:
	var tint:=hue(k)
	var w:=maxf(1.3,r*.145)
	var down:=k.ends_with("down")
	match k:
		"hero":
			c.draw_circle(p,r*1.37,Color("ffb73638"),true,-1.,true)
			c.draw_circle(p,r*1.12,DARK,true,-1.,true)
			c.draw_arc(p,r*.96,0.,TAU,32,tint,w,true)
			_path(c,p,r,[0,-.78,.5,0,0,.77,-.5,0],Color("fff3c7"))
			_path(c,p,r,[0,-.78,.5,0,0,.77],Color("efa740"))
		"stairs_down","stairs_up","branch_down","branch_up","passage":
			c.draw_circle(p,r*1.14,DARK,true,-1.,true)
			c.draw_arc(p,r*.95,0.,TAU,28,tint,w,true)
			# Double chevron, with the lower tip pointing down for descent.
			var d:=1. if (down or k=="passage") else -1.
			for y in [-.49,-.02]:
				_path(c,p,r,[-.52,y*d,0,(y+.44)*d,.52,y*d],tint,maxf(1.65,r*.215))
		"hatch_down","hatch_up","hatch":
			c.draw_circle(p,r*1.1,DARK,true,-1.,true)
			var sign_y:=-1. if k=="hatch_up" else 1.
			_path(c,p,r,[-.62,-.23*sign_y,0,.44*sign_y,.62,-.23*sign_y],tint,w*1.5)
			c.draw_line(p+Vector2(-.65,-.63*sign_y)*r,p+Vector2(.65,-.63*sign_y)*r,tint,w)
		"escape_up":
			c.draw_circle(p,r*1.12,DARK,true,-1.,true)
			c.draw_arc(p+Vector2(0,-.14*r),.54*r,PI,TAU,18,tint,w,true)
			_path(c,p,r,[-.54,-.14,-.54,.58,.54,.58,.54,-.14],tint,w)
			c.draw_circle(p,r*.16,tint)
		"hostile","elite","friend","neutral":
			c.draw_circle(p,r*1.14,Color("200d17"),true,-1.,true)
			if k=="elite":
				_path(c,p,r,[-.83,-.6,-.35,-.15,0,-.88,.35,-.15,.83,-.6,.6,.57,-.6,.57],Color("ffab4f"))
			elif k=="friend":
				c.draw_line(p-Vector2.UP*r*.7,p+Vector2.UP*r*.7,tint,.55*r)
				c.draw_line(p-Vector2.RIGHT*r*.7,p+Vector2.RIGHT*r*.7,tint,.55*r)
			else:
				c.draw_circle(p,r*.74,tint,true,-1.,true)
				if r>5. and k=="hostile":c.draw_circle(p+Vector2(-.16,-.24)*r,.21*r,Color("ffe3ae"))
		"item","mark":
			_path(c,p,r,[0,-1.3,1.1,0,0,1.3,-1.1,0],DARK)
			_path(c,p,r,[0,-.93,.78,0,0,.93,-.78,0],tint)
		_:
			c.draw_circle(p,r*1.1,DARK,true,-1.,true)
			match k:
				"shop":
					_path(c,p,r,[-.76,-.12,-.52,-.61,.52,-.61,.76,-.12],tint)
					_path(c,p,r,[-.49,.04,-.49,.57,.49,.57,.49,.04],tint,w)
					c.draw_line(p,p+Vector2.DOWN*r*.53,tint,w)
				"altar","temple":
					_path(c,p,r,[-.83,-.23,0,-.8,.83,-.23],tint)
					for x in [-.42,0.,.42]:c.draw_line(p+Vector2(x,-.08)*r,p+Vector2(x,.5)*r,tint,w)
					c.draw_line(p+Vector2(-.7,.57)*r,p+Vector2(.7,.57)*r,tint,w)
				"trap":
					_path(c,p,r,[0,-.87,.82,.57,-.82,.57],tint)
					if r>6.:c.draw_line(p-Vector2.DOWN*.32*r,p+Vector2.DOWN*.25*r,DARK,w)
				"door":
					c.draw_rect(Rect2(p-Vector2(.47,.7)*r,Vector2(.94,1.4)*r),tint,false,w)
					c.draw_circle(p+Vector2(.21,.09)*r,w*.79,tint)
				"lava","water","fountain":
					for y in [-.27,.22]:_path(c,p,r,[-.75,y+.08,-.35,y-.1,.27,y+.08,.74,y-.13],tint,w)
				"statue":_path(c,p,r,[0,-.76,.47,.12,.64,.64,-.64,.64,-.47,.12],tint)
				_:
					c.draw_arc(p,r*.67,-1.8,3.88,22,tint,w,true)
					_path(c,p,r,[0,-.48,.3,0,0,.48,-.3,0],tint)
