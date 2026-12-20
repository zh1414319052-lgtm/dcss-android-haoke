extends SceneTree
## Pack the existing project artwork at Android launcher resource densities.
## Android displays the central ~72 dp of its 108 dp adaptive icon canvas.
func _initialize() -> void:
	var dst:=OS.get_cmdline_user_args()[0]
	var art:=Image.load_from_file(ProjectSettings.globalize_path("res://icon.png"))
	if art==null or art.get_width()!=1024 or art.get_height()!=1024:
		quit(1)
		return
	art.convert(Image.FORMAT_RGBA8)
	var flat:=art.get_region(Rect2i(160,160,704,704))
	for dp in [48,72,96,144,192]:
		var sz:=roundi(dp*2.25)
		emit(dst,"icon",dp,flat)
		emit(dst,"icon_foreground",sz,art)
		var bg:=Image.create_empty(sz,sz,false,Image.FORMAT_RGBA8)
		bg.fill(Color("0e1a21"))
		emit(dst,"icon_background",sz,bg)
		var mask:=art.duplicate() as Image
		mask.resize(sz,sz,Image.INTERPOLATE_LANCZOS)
		for y in sz:
			for x in sz:
				var c:=mask.get_pixel(x,y)
				mask.set_pixel(x,y,Color(1,1,1,smoothstep(.245,.53,c.get_luminance())))
		emit(dst,"icon_monochrome",sz,mask)
	emit(dst,"splash_icon",432,art)
	var blank:=Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
	blank.fill(Color.TRANSPARENT)
	emit(dst,"splash_branding_image",8,blank)
	quit(0)

func emit(dst:String,kind:String,side:int,src:Image) -> void:
	var pic:=src.duplicate() as Image
	if pic.get_width()!=side:pic.resize(side,side,Image.INTERPOLATE_LANCZOS)
	var path:=dst.path_join(kind+"_"+str(side)+".webp")
	var err:=pic.save_webp(path,false,1.)
	if err!=OK:
		push_error("Cannot write launcher resource "+path)
		quit(1)
