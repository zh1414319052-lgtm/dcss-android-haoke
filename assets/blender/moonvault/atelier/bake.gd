extends SceneTree
## Bake offline bind meshes as compressed native Godot resources. No import
## plug-in, Python dependency, procedural triangulation or scan at game time.
func _initialize()->void:
	var opts:=OS.get_cmdline_user_args()
	var source:=opts[0]
	var target:=opts[1]
	var count:=0
	var faces:=0
	var size:=0
	var list:=FileAccess.get_file_as_string(source+"/list.txt").replace("\r","")
	for key in list.split("\n",false):
		if not key.is_valid_filename():
			printerr("Invalid pattern name")
			quit(2)
			return
		var info:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(source+"/"+key+".json"))
		var input:=FileAccess.open(source+"/"+key+".bin",FileAccess.READ)
		var n:=int(info.n)
		var tris:=int(info.tris)
		var a:=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=input.get_buffer(n*12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL]=input.get_buffer(n*12).to_vector3_array()
		a[Mesh.ARRAY_COLOR]=input.get_buffer(n*16).to_color_array()
		a[Mesh.ARRAY_TEX_UV]=input.get_buffer(n*8).to_vector2_array()
		a[Mesh.ARRAY_TEX_UV2]=input.get_buffer(n*8).to_vector2_array()
		if info.skin:
			a[Mesh.ARRAY_BONES]=input.get_buffer(n*16).to_int32_array()
			a[Mesh.ARRAY_WEIGHTS]=input.get_buffer(n*16).to_float32_array()
		a[Mesh.ARRAY_INDEX]=input.get_buffer(tris*12).to_int32_array()
		if input.get_position()!=input.get_length():
			printerr("Size mismatch ",key)
			quit(1)
			return
		var mesh:=ArrayMesh.new()
		mesh.resource_name=key
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_name(0,key)
		for k in info.meta:mesh.set_meta(k,info.meta[k])
		var where:=target+"/"+key+".res"
		var err:=ResourceSaver.save(mesh,where,ResourceSaver.FLAG_COMPRESS)
		if err!=OK or mesh.get_surface_count()!=1:
			printerr("Could not bake ",key," ",err)
			quit(1)
			return
		size+=FileAccess.open(where,FileAccess.READ).get_length()
		count+=1
		faces+=tris
	print("SEWN ",count," pieces ",faces," faces ",size," bytes")
	quit(0 if count>0 else 1)
