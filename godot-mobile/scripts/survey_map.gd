extends RefCounted
## The compact and expanded maps sample this same 96 x 96 terrain sheet.
## Only core-revealed cells enter it. Actors, loot and clouds expire with LOS.
const Biomes=preload("res://scripts/biome_kit.gd")
const Key=preload("res://scripts/atlas_key.gd")
const SIDE:=96
const ALL:=Rect2i(0,0,SIDE,SIDE)
var _paper:=Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
var _pending:Dictionary={}
var _overflow:Dictionary={}
var known:Dictionary={}
var marks:Dictionary={}
var live:Dictionary={}
var sites:Dictionary={}
var bounds:=Rect2i()
var texture:ImageTexture
var _dirty:=true
var generation:=0

func reset()->void:
	_paper.fill(Color.TRANSPARENT)
	known.clear()
	marks.clear()
	live.clear()
	sites.clear()
	_pending.clear()
	_overflow.clear()
	bounds=Rect2i()
	_dirty=true
	generation+=1

func dirty(g:Vector2i)->void:
	_pending[g]=true

static func passive(mon:Dictionary)->bool:
	return HeroWeaponCatalog.is_passive_flora(str(mon.get("sym","")),str(mon.get("zh","")))

static func actor(c:Dictionary)->String:
	if int(c.get("hv",0))<2 or not c.get("hm") is Dictionary or passive(c.hm):return ""
	var att:=int(c.hm.get("att",0))
	if att>=3:return "friend"
	if att>0:return "neutral"
	return "elite" if bool(c.hm.get("uniq",false)) else "hostile"

func _terrain(w:Node,g:Vector2i,c:Dictionary,k:String,seen:bool)->Color:
	var kind:=1
	var bi:=clampi(int(w.get_cell_biome(g)),0,Biomes.BIOME_MINIMAP_FLOOR.size()-1)
	var col:=Color("c0b18d").lerp(Biomes.BIOME_MINIMAP_FLOOR[bi],.29)
	if k.begins_with("wall_"):
		kind=2
		col=Color("46677a")
		if k=="wall_clear" or k=="wall_crystal":col=Color("5596a8")
		elif k=="wall_grate":col=Color("648491")
	elif k.begins_with("door"):
		kind=7 if k=="door_open" else 6
		col=Color("ffe794") if k=="door_open" else Color("efa14c")
		if c.get("hs","")=="door_runed" or k=="door_sealed":col=Color("ff7651")
	elif k=="water_shallow":
		kind=3
		col=Color("3daac2")
	elif k=="water_deep" or k=="sea_edge":
		kind=4
		col=Color("265995")
	elif k=="lava" or k=="lava_edge":
		kind=5
		col=Color("ed531b")
	elif k=="tree" or (seen and k=="floor" and c.get("hm") is Dictionary and passive(c.hm)):
		kind=8
		col=Color("459165")
	# The texture's alpha byte is a material index, not display opacity.
	col.a8=kind+(32 if seen else 0)
	return col

func _include(g:Vector2i)->void:
	if not bounds.has_area():bounds=Rect2i(g,Vector2i.ONE)
	else:bounds=bounds.merge(Rect2i(g,Vector2i.ONE))

func sync(w:Node)->void:
	if _pending.is_empty() and not _dirty:return
	var shrink:=false
	for g:Vector2i in _pending:
		var cell:Dictionary=w.cells.get(g,{})
		var vis:=int(cell.get("hv",0))
		var k:=Key.feature(cell) if vis>0 else "unseen"
		var colour:=Color.TRANSPARENT
		var old:String=marks.get(g,"")
		if vis<=0 or not w._explored_cells.has(g) or k=="unseen":
			if known.erase(g):shrink=true
			marks.erase(g)
			live.erase(g)
		else:
			if not known.has(g):_include(g)
			known[g]=k
			colour=_terrain(w,g,cell,k,vis>=2)
			if k in Key.WAYPOINTS or k in Key.PLACES:marks[g]=k
			elif k.begins_with("fountain_") and k!="fountain_dry":marks[g]="fountain"
			else:marks.erase(g)
			if vis>=2 and (cell.get("hi") is Dictionary or cell.get("hc") is Dictionary or cell.get("hm") is Dictionary):
				live[g]=true
			else:live.erase(g)
		if old!=marks.get(g,""):
			if old in Key.WAYPOINTS:sites[old].erase(g)
			if marks.get(g,"") in Key.WAYPOINTS:
				if not sites.has(k):sites[k]=[]
				sites[k].append(g)
		if not ALL.has_point(g):
			if colour.a8!=0:_overflow[g]=colour
			else:_overflow.erase(g)
		elif _paper.get_pixelv(g).to_rgba32()!=colour.to_rgba32():
			_paper.set_pixelv(g,colour)
			_dirty=true
	_pending.clear()
	if shrink:
		bounds=Rect2i()
		for g:Vector2i in known:_include(g)
	if _dirty:
		if texture==null:texture=ImageTexture.create_from_image(_paper)
		else:texture.update(_paper)
		_dirty=false

func draw_land(o:Control,zero:Vector2,step:float)->void:
	if texture==null:return
	var uv:=Rect2(-zero/step,o.size/step).intersection(Rect2(ALL))
	if uv.has_area():o.draw_texture_rect_region(texture,Rect2(zero+uv.position*step,uv.size*step),uv,Color.WHITE,false,false)
	for g:Vector2i in _overflow:
		var pt:=zero+Vector2(g)*step
		if Rect2(Vector2.ZERO,o.size).grow(step).has_point(pt):
			o.draw_rect(Rect2(pt,Vector2.ONE*step),Color(_overflow[g],.9))
