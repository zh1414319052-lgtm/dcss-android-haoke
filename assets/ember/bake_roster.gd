extends SceneTree
## Builds a compact face atlas so the full illustrations never need to
## coexist in video memory. Run using --headless --path godot-mobile --script.
const Roster=preload("res://scripts/ember_roster.gd")
const NAMES:=Roster.NAMES
const BOUNDS := [
	Rect2i(646,47,610,610),Rect2i(667,116,682,682),
	Rect2i(742,53,480,480),Rect2i(782,24,550,550),
	Rect2i(798,9,501,501),Rect2i(747,158,530,530),
	Rect2i(646,18,642,642)]
func _initialize():
	if NAMES.size()!=BOUNDS.size():
		quit(1)
		return
	var size:=Roster.dimensions()
	var atlas:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8)
	for i in NAMES.size():
		var source:=Image.load_from_file(ProjectSettings.globalize_path("res://assets/ember/"+NAMES[i]+".png"))
		if source==null or source.get_size()!=Vector2i(1536,1024):
			quit(1)
			return
		var tile:=source.get_region(BOUNDS[i])
		tile.convert(Image.FORMAT_RGB8)
		var cell:=Roster.cell(i)
		tile.resize(cell.size.x,cell.size.y,Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(tile,Rect2i(Vector2i.ZERO,cell.size),cell.position)
	print("Roster atlas ",atlas.get_size())
	quit(atlas.save_png(ProjectSettings.globalize_path("res://assets/ember/roster.png")))
