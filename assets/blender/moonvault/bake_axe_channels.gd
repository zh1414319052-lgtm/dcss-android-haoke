extends SceneTree
# From godot-mobile, run Godot --headless --script ../assets/blender/moonvault/bake_axe_channels.gd -- generate
# Omit "generate" to validate the compressed arithmetic data against the live fallback.
func _initialize()->void:
	var raw:=Image.create(512,128,false,Image.FORMAT_RGBA8)
	var masks:Array[Image]=[]
	var start:=Time.get_ticks_usec()
	for i in 4:
		var source:=BiomeKit.axe_mark(i+1,null)
		masks.append(source)
		raw.blit_rect(source,Rect2i(0,0,128,128),Vector2i(128*i,0))
	var cpu:=Time.get_ticks_usec()-start
	if "generate" in OS.get_cmdline_user_args():
		var err:=ResourceSaver.save(raw,BiomeKit.GASH_ATLAS,ResourceSaver.FLAG_COMPRESS)
		if err!=OK:
			printerr("WRITE ",err)
			quit(2)
			return
	start=Time.get_ticks_usec()
	var baked:=BiomeKit.axe_channels()
	if baked==null:
		printerr("Missing or invalid RGBA8 atlas")
		quit(3)
		return
	var out:Array[Image]=[]
	for i in 4:out.append(BiomeKit.axe_mark(i+1,baked))
	var elapsed:=Time.get_ticks_usec()-start
	for i in 4:
		if out[i].get_size()!=masks[i].get_size() or out[i].get_data()!=masks[i].get_data():
			printerr("DIFFERENT ",i+1)
			quit(4)
			return
	print("RESULT 4 masks 65536 pixels 262144 channels identical. generation_us ",cpu," packed_us ",elapsed)
	quit()
