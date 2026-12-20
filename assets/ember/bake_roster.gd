extends SceneTree
## Builds a compact face atlas so the full illustrations never need to
## coexist in video memory. Run using --headless --path godot-mobile --script.
const NAMES := ["dwarf","bull","elf","archer","drake","tengu","kobold"]
const BOUNDS := [
	Rect2i(646,47,610,610),Rect2i(667,116,682,682),
	Rect2i(742,53,480,480),Rect2i(773,60,525,525),
	Rect2i(798,9,501,501),Rect2i(747,158,530,530),
	Rect2i(646,18,642,642)]
func _initialize():
	var atlas:=Image.create_empty(256*4,256*2,false,Image.FORMAT_RGB8)
	for i in NAMES.size():
		var source:=Image.load_from_file(ProjectSettings.globalize_path("res://assets/ember/"+NAMES[i]+".png"))
		if source==null or source.get_size()!=Vector2i(1536,1024):
			quit(1)
			return
		var tile:=source.get_region(BOUNDS[i])
		tile.convert(Image.FORMAT_RGB8)
		tile.resize(256,256,Image.INTERPOLATE_LANCZOS)
		atlas.blit_rect(tile,Rect2i(0,0,256,256),Vector2i(i%4*256,floori(i/4.)*256))
	print("Roster atlas ",atlas.get_size())
	quit(atlas.save_png(ProjectSettings.globalize_path("res://assets/ember/roster.png")))
