extends SceneTree
# One native texture with mip levels per complexion. Runtime memory is
# bounded even on the smallest GLES phone. Retain the source at full detail.
func _initialize():
	var args=OS.get_cmdline_user_args()
	var folder=get_script().resource_path.get_base_dir()
	for variant in args:
		var pic=Image.load_from_file(folder+"/"+variant+"_paint.png")
		if pic==null or pic.is_empty():quit(2);return
		pic.convert(Image.FORMAT_RGB8)
		var size=1024 if variant=="weave" else 512
		pic.resize(size,size,Image.INTERPOLATE_LANCZOS)
		pic.generate_mipmaps()
		var texture=ImageTexture.create_from_image(pic)
		var path="res://assets/ember/tailor/"+variant+"_complexion.res"
		var err=ResourceSaver.save(texture,path,ResourceSaver.FLAG_COMPRESS)
		if err or not pic.has_mipmaps():push_error("Invalid face pigment "+variant);quit(3);return
		print("PAINT ",variant," ",pic.get_size()," mips ",pic.get_mipmap_count())
	quit(0)
