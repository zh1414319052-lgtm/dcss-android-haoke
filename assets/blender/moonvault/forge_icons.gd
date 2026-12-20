extends SceneTree
## Rebuild the runtime atlas using Godot's actual vector drawing paths.
## godot --path godot-mobile --script ../assets/blender/moonvault/forge_icons.gd
const Brush=preload("res://scripts/vault_hud.gd")
const CAPTIONS:={"strike_sword":"攻击","strike_bow":"射","strike_fire":"施","strike_reticle":"确认","strike_empty":"缺魔","hour":"等待","grab":"拾取","up":"上层","down":"下层","crystal":"传送"}

func _initialize():
	call_deferred("bake")

func bake():
	var view:=SubViewport.new()
	view.size=Vector2i.ONE*Brush.PITCH*5
	view.transparent_bg=true
	view.disable_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	for id in Brush.STAMPS:
		var r=Brush.sample_rect(id)
		var sz=Brush.stamp_size(id)
		var plate:=Node2D.new()
		var scale0:float=r.size.x/(sz.x+Brush.BORDER*2.)
		plate.position=r.position+Vector2.ONE*Brush.BORDER*scale0
		plate.scale=Vector2.ONE*scale0
		view.add_child(plate)
		var placeholder=Button.new()
		placeholder.clip_text=true
		placeholder.visible=false
		placeholder.flat=true
		placeholder.add_theme_font_size_override("font_size",8)
		placeholder.size=sz
		placeholder.text=CAPTIONS.get(id,"")
		plate.add_child(placeholder)
		var brush=Brush.new()
		brush.host=placeholder
		brush.tracing=true
		brush.kind=id
		if id.begins_with("strike"):
			brush.primary=true
			brush.kind="strike"
		elif id in ["hour","grab","up","down","crystal"]:
			brush.kind="context"
			brush.lit=id!="hour"
		elif id=="spell_hot":
			brush.kind="spell"
			brush.lit=true
		elif id=="locked":
			brush.kind="unlock"
			brush.lit=true
		plate.add_child(brush)
	for i in 5:
		await RenderingServer.frame_post_draw
	var atlas:Image=view.get_texture().get_image()
	# A transparent framebuffer contains premultiplied colour. An imported
	# texture uses straight alpha. Correct only nonopaque edge pixels.
	var px:=atlas.get_data()
	for i in range(3,px.size(),4):
		var alpha:=int(px[i])
		if alpha>0 and alpha<255:
			for j in [1,2,3]:
				px[i-j]=mini(255,roundi(px[i-j]*255./alpha))
	atlas.set_data(atlas.get_width(),atlas.get_height(),false,Image.FORMAT_RGBA8,px)
	var err:=atlas.save_png(ProjectSettings.globalize_path(Brush.SHEET))
	print("ATLAS ",Brush.STAMPS.size()," icons, ",atlas.get_size()," saved=",err)
	quit(err)
