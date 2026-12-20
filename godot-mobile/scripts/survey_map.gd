extends RefCounted
# The native dungeon uses absolute cell coordinates. Keep one RGBA texel per
# discovered cell, and only expand the part that fits inside the HUD.
const BiomeKit=preload("res://scripts/biome_kit.gd")
const SIDE:=96
const ALL:=Rect2i(0,0,SIDE,SIDE)
var _paper:=Image.create(SIDE,SIDE,false,Image.FORMAT_RGBA8)
var _inks:Dictionary={}
var _pending:Dictionary={}
var _overflow:Dictionary={}
var _low:Vector2i
var _high:Vector2i
var _ready:=false
var _last_view:=Rect2i()
var _pitch:=0
var _photo:ImageTexture
var _bounds_valid:=false

func reset()->void:
	_paper.fill(Color.TRANSPARENT)
	_inks.clear()
	_pending.clear()
	_overflow.clear()
	_bounds_valid=false
	_ready=false

func dirty(g:Vector2i)->void:
	_pending[g]=true

func _colour(_world:Node,key:Vector2i,c:Dictionary,vis:int)->Color:
	var hf := str(c.get("hf", "floor"))
	var bi := clampi(_world.get_cell_biome(key), 0, BiomeKit.BIOME_MINIMAP_FLOOR.size() - 1)
	var bcol := BiomeKit.BIOME_MINIMAP_FLOOR[bi]
	var col := Color(bcol.r * 0.48, bcol.g * 0.48, bcol.b * 0.50) if vis == 1 else bcol
	if hf.begins_with("wall_"):
		col = Color("203545") if vis == 1 else Color("4e7691")
	elif hf == "floor" and bi == 0:
		col = Color("585555") if vis == 1 else Color("baac90")
	elif hf == "water_shallow":
		col = Color(0.28, 0.66, 0.78)
	elif hf == "water_deep" or hf == "sea_edge":
		col = Color(0.10, 0.24, 0.54)
	elif hf == "lava" or hf == "lava_edge":
		col = Color(0.95, 0.24, 0.06)
	elif hf == "shop":
		col = Color(1.0, 0.84, 0.24)
	elif hf == "temple":
		col = Color(1.0, 0.96, 0.72)
	elif hf.begins_with("portal") or hf == "transporter":
		col = Color(0.82, 0.44, 1.0)
	elif hf == "abyss":
		col = Color(1.0, 0.24, 0.58)
	elif hf == "altar":
		col = Color(0.96, 0.72, 0.34)
	elif hf.begins_with("stairs") or hf.begins_with("branch") or hf == "escape_up":
		col = Color(0.36, 0.92, 1.0)
	elif hf == "tree":
		col = Color(0.26, 0.52, 0.28)
	elif hf == "trap":
		col = Color(0.96, 0.42, 0.18) if str(c.get("hs", "")) != "trap_disp_off" else Color(0.46, 0.48, 0.52)
	elif hf.begins_with("door"):
		col = Color(1.0, 0.74, 0.22) if str(c.get("hs", "")) == "door_runed" else Color(0.76, 0.54, 0.26)
	if vis>=2 and c.get("hm") is Dictionary and passive(c.hm) and hf=="floor":
		return Color("528665")
	return col

func passive(mon:Dictionary)->bool:
	return HeroWeaponCatalog.is_passive_flora(str(mon.get("sym","")),str(mon.get("zh","")))

func _update(w:Node)->void:
	for g:Vector2i in _pending:
		if not w._explored_cells.has(g):continue
		if not _bounds_valid:
			_low=g
			_high=g
			_bounds_valid=true
		else:
			_low=_low.min(g)
			_high=_high.max(g)
		var state:Dictionary=w.cells.get(g,{})
		var seen:=int(state.get("hv",0))
		if seen>=2 and (state.get("hc") is Dictionary or (state.get("hm") is Dictionary and not passive(state.hm))):
			_inks[g]=true
		else:_inks.erase(g)
		var shade:=_colour(w,g,state,seen) if seen>0 else Color.TRANSPARENT
		if not ALL.has_point(g):
			if seen>0:_overflow[g]=shade
			else:_overflow.erase(g)
		elif _paper.get_pixelv(g).to_rgba32()!=shade.to_rgba32():
			_paper.set_pixelv(g,shade)
			_ready=false
	_pending.clear()

func pitch(w:Node,sz:Vector2,hg:Vector2i)->float:
	if not _pending.is_empty():_update(w)
	if not _bounds_valid or w._explored_cells.size()>=640:return 4.
	var reach:=Vector2(3.2,2.6).max(Vector2((_low-hg).abs().max((_high-hg).abs())))
	return clampf(floorf(minf(sz.x / (reach.x * 2. + 1.6), sz.y / (reach.y * 2. + 1.6))),4.,20.)

func paint(on:Control,hg:Vector2i,origin:Vector2,cell:float)->Dictionary:
	# Same strict right/bottom exclusion as the original per-tile drawing.
	var span:=Vector2.ONE*cell
	var first:=hg-Vector2i((origin/cell).floor())
	var end:=hg+Vector2i(((on.size-span-origin)/cell).ceil())
	var view:=Rect2i(first,end-first).intersection(ALL)
	var px:=int(cell)
	if view.has_area():
		if not _ready or view!=_last_view or _pitch!=px:
			var crop:=_paper.get_region(view)
			var size:=view.size*px
			crop.resize(size.x,size.y,Image.INTERPOLATE_NEAREST)
			if px>=7:
				for x in range(px-1,size.x,px):crop.fill_rect(Rect2i(x,0,1,size.y),Color.TRANSPARENT)
				for y in range(px-1,size.y,px):crop.fill_rect(Rect2i(0,y,size.x,1),Color.TRANSPARENT)
			if _photo==null:_photo=ImageTexture.create_from_image(crop)
			elif _photo.get_size()!=Vector2(size):_photo.set_image(crop)
			else:_photo.update(crop)
			_last_view=view
			_pitch=px
			_ready=true
		on.draw_texture(_photo,origin+Vector2(view.position-hg)*cell)
	for pos:Vector2i in _overflow:
		if Rect2i(first,end-first).has_point(pos):
			on.draw_rect(Rect2(origin+Vector2(pos-hg)*cell,Vector2.ONE*(px-1 if px>=7 else px)),_overflow[pos])
	return _inks
