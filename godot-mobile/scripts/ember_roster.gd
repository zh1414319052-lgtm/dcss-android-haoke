extends RefCounted
## Shared by the Godot atlas baker, rectangular cards and circular HUD.
const NAMES:=["dwarf","bull","elf","archer","drake","tengu","kobold"]
const COLUMNS:=4
const SIDE:=256

static func dimensions()->Vector2i:
	return Vector2i(COLUMNS,ceili(float(NAMES.size())/COLUMNS))*SIDE

static func valid(index:int)->bool:
	return index>=0 and index<NAMES.size()

static func cell(index:int)->Rect2i:
	@warning_ignore("integer_division")
	return Rect2i((index%COLUMNS)*SIDE,(index/COLUMNS)*SIDE,SIDE,SIDE)

static func uv(index:int)->Rect2:
	var tile:=cell(index)
	var size:=Vector2(dimensions())
	return Rect2(Vector2(tile.position)/size,Vector2(tile.size)/size)
