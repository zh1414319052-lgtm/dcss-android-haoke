extends SceneTree
## Original launcher crest, project typeface, and in-game title lettering.
const Gallery=preload("res://scripts/vault_gallery.gd")
const Crest=preload("res://icon.png")
const Ink=Color("070e17")
const Sz:=Vector2i(1600,900)
func _initialize():call_deferred("bake")

func _paint(o:Control):
	o.draw_rect(Rect2(Vector2.ZERO,Sz),Ink)
	var p:=Vector2(800,335)
	o.draw_texture_rect(Crest,Rect2(p-Vector2.ONE*360,Vector2.ONE*720),false)
	for i in range(515,211,-1):
		o.draw_arc(p,float(i),0.,TAU,128,Color(Ink,1.-pow(1.-smoothstep(215.,355.,i),.45)),2.5,true)
	for s in [-1,1]:
		var v:=Vector2(s,0.)
		var start:=p+v*222.
		for i in 156:
			var pos:=start+v*i*2.0
			o.draw_line(pos,pos+v*2.,Color(Gallery.GOLD,.81-.005*i),1.5,true)
		Gallery._star(o,start,4.,9.,Gallery.GOLD)
		Gallery._star(o,start+v*13.,2.,4.,Gallery.GOLD)
		Gallery._star(o,start+v*106.,2.,3.,Gallery.GOLD)

func bake():
	var view:=SubViewport.new()
	view.size=Sz
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var layer:=Control.new()
	layer.size=Sz
	layer.draw.connect(_paint.bind(layer))
	view.add_child(layer)
	var title:=Control.new()
	title.scale=Vector2.ONE*1.22
	title.size=Vector2(800.,191.)
	title.position=Vector2(312.,545.)
	title.draw.connect(Gallery.lettering.bind(title))
	view.add_child(title)
	for i in 4:await RenderingServer.frame_post_draw
	var out:Image=view.get_texture().get_image()
	out.convert(Image.FORMAT_RGB8)
	var err:=out.save_png(ProjectSettings.globalize_path("res://assets/moonvault/threshold.png"))
	print("SPLASH ",out.get_size()," saved=",err)
	quit(err)
