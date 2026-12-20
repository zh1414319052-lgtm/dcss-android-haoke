extends RefCounted
## Render only equipment reported as worn by Crawl. All original actor scenes
## remain reusable by the monster pool. Never mutate a shared mesh or material.
const DIR:="res://assets/ember/tailor/"
const LOOM:=preload("res://shaders/loom.gdshader")
const HUES:={
	"dwarf":"b52724","minotaur":"c23b1e","elf":"764093","human":"127966",
	"drac":"2775ad","tengu":"356ab4","kobold_hero":"287c85"}
var w:Node3D
var sk:Skeleton3D
var rig:Node3D
var variant:=""
var _skin:Skin
var frame
var face_asset:Mesh
var _pieces:Dictionary={}
var _cloth:ShaderMaterial
var _glove:ShaderMaterial
var _portrait:ShaderMaterial
var fitted:=false
var hand_scale:=1.
var grip_right:Node3D
var grip_left:Node3D
var weapon_scale:=1.
var stave_offset:=.0
var span_hands:=.0
var bow_scale:=1.
var bow_mesh:MeshInstance3D
var shaft:MeshInstance3D
var reserve:MeshInstance3D
var bow_mat:ShaderMaterial
var _palms:Dictionary={}
var _finger_key:=["",""]
const SKIN:={"dwarf":"de8054","human":"e3a778","elf":"dac0aa","drac":"376fa2","minotaur":"86412d","tengu":"253659","kobold_hero":"f6dcb3"}

static func ready_for(key:String)->bool:
	var id:="drac" if key.begins_with("drac_") else key
	return SKIN.has(id) and ResourceLoader.exists(DIR+id+"_face.res") and ResourceLoader.exists(DIR+id+"_cuffs.res") and ResourceLoader.exists(DIR+id+"_shift.res")

var _gilt:ShaderMaterial
var _pack:Node3D
var _back:Mesh
var _key:=""
var _worn:Dictionary={}
var career:=""
var cape_on:=false
var bow:=false
var revision:=0

func _material(rare:bool=false)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=LOOM
	mat.set_shader_parameter("weave_map",preload("res://assets/ember/tailor/weave_complexion.res"))
	mat.set_shader_parameter("antiquity",1. if rare else .0)
	return mat

func detach()->void:
	if is_instance_valid(w) and is_instance_valid(w._mantle) and w._mantle.is_inside_tree() and w._mantle.get_parent()!=w._hero_root:
		w._mantle.reparent(w._hero_root,false)
		w._mantle.hide()
	_pieces.clear()
	sk=null
	rig=null
	_pack=null
	_back=null
	_skin=null
	frame=null
	face_asset=null
	_portrait=null
	fitted=false
	grip_left=null
	grip_right=null
	bow_mesh=null
	shaft=null
	reserve=null
	bow_mat=null
	_palms.clear()
	_finger_key=["",""]
	_key=""
	bow=false
	cape_on=false
	revision+=1


func rest(index:int)->Transform3D:
	if is_instance_valid(frame):return frame.rest[index]
	return sk.get_bone_global_rest(index)

func measure(world:Node3D)->void:
	sk=world._hero_skel
	variant=str(world._hero_species_key)
	if variant.begins_with("drac_"):variant="drac"
	fitted=ready_for(variant)
	_skin=sk.create_skin_from_rest_transforms()
	if fitted:
		face_asset=load(DIR+variant+"_face.res")
		frame=preload("res://scripts/traveller_frame.gd").new()
		frame.install(world,_skin,face_asset)
		world._hero_eye_y_add=maxf(.052,frame.adjust_eye)

func fit(world:Node3D)->void:
	w=world
	sk=w._hero_skel
	if not is_instance_valid(sk):return
	rig=w._hero_model
	variant=str(w._hero_species_key)
	if variant.begins_with("drac_"):variant="drac"
	_cloth=_material()
	_gilt=_material(true)
	if fitted:
		w._hero_head_meshes.clear()
		for mesh in rig.find_children("*","MeshInstance3D",true,false):
			if mesh.skin!=null:mesh.hide()
		_glove=_material()
		var color:=Color(SKIN[variant])
		var origin:=Color("e3a778")
		var b:=color
		var a:=origin
		_glove.set_shader_parameter("tint",Vector3(b.r/a.r,b.g/a.g,b.b/a.b))
	if is_instance_valid(w._hero_back_shield_attach):
		# Undo the import scale and the rest orientation once. A single rigid
		# moving coordinate frame carries the fixed band of cloth and case.
		var bone:=sk.find_bone("Spine2")
		if bone>=0:
			var rest:Transform3D=w._hero_root.global_transform.affine_inverse()*sk.global_transform*rest(bone)
			_pack=Node3D.new()
			_pack.name="ShoulderYoke"
			_pack.transform=Transform3D(rest.basis.inverse(),Vector3.ZERO)
			w._hero_back_shield_attach.add_child(_pack)
	refresh()

func wear(reading:Dictionary)->void:
	if _worn==reading:return
	_worn=reading.duplicate()
	career=str(_worn.get("job",""))
	refresh()

func _asset(slot:String,key:String,parent:Node3D,skinned:bool,rare:=false)->MeshInstance3D:
	var mi:=_pieces.get(slot) as MeshInstance3D
	if key=="":
		if is_instance_valid(mi):
			mi.hide()
			mi.mesh=null
			if mi.has_meta("pattern"):mi.remove_meta("pattern")
		return null
	if not is_instance_valid(mi):
		mi=MeshInstance3D.new()
		mi.name="Worn_"+slot
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin=1.06
		if skinned:
			mi.skeleton=NodePath("..")
			mi.skin=_skin
		parent.add_child(mi)
		_pieces[slot]=mi
	if str(mi.get_meta("pattern",""))!=key:
		var path:=DIR+key+".res"
		mi.mesh=load(path) if ResourceLoader.exists(path) else null
		if mi.mesh==null:
			mi.hide()
			push_warning("Missing costume piece "+key)
			return null
		mi.set_meta("pattern",key)
	mi.material_override=_gilt if rare else _cloth
	mi.show()
	return mi

func piece(slot:String,key:String,rare:=false)->MeshInstance3D:
	return _asset(slot,variant+"_"+key if key!="" else "",sk,true,rare)

func value(slot:String)->int:
	return int(_worn.get(slot,-1))

func rare(index:int)->bool:
	return (int(_worn.get("trim",0))&(1<<index))!=0

func refresh()->void:
	if not is_instance_valid(sk) or not is_instance_valid(_pack):return
	var id:=str(w._hero_wpn_key)+"|"+str(w._hero_sh_key)+"|"+str(_worn)
	if id==_key:return
	_key=id
	revision+=1
	bow=w._hero_wpn_key in ["bow","longbow"]
	cape_on=value("cloak")==6
	var scarf:=value("cloak")==41
	var coat:=value("body")
	var hard:=coat in [2,3,4,5,15] or coat>=20
	var collar:=piece("collar","collar" if cape_on else ("scarf" if scarf else ""),rare(4))
	_back=collar.mesh if is_instance_valid(collar) else null
	var sling:=piece("harness",("sling_hard" if hard else "sling") if bow else "")
	if is_instance_valid(sling):_back=sling.mesh
	var pack:=_asset("case","case" if bow else "",_pack,false)
	w._arrow_case=pack
	if pack and _back:
		var p:Array=_back.get_meta("quiver_origin")
		var angle:=float(_back.get_meta("quiver_angle"))
		var cant:=float(_back.get_meta("quiver_cant"))
		var axes:=Basis(Vector3.BACK,angle)*Basis(Vector3.RIGHT,cant)*Basis(Vector3.UP,PI)
		pack.transform=Transform3D(axes.scaled(Vector3.ONE*float(_back.get_meta("quiver_scale"))),Vector3(p[0],p[1],p[2]))
	# The arrow clip belongs to the quiver, which must exist before _grips.
	if fitted:_dress(coat_pattern(coat))
	show_equipment()

func show_equipment()->void:
	if not is_instance_valid(sk):return
	var front:bool=w.is_first_person()
	var carry:bool=not front and (not w.hero_has_torch or not is_instance_valid(w._hero_back_shield))
	if is_instance_valid(w._arrow_case):w._arrow_case.visible=carry
	if is_instance_valid(bow_mesh):bow_mesh.visible=bow and not w.hero_has_torch
	for name in ["collar","harness","face","hat","hair"]:
		var mi:=_pieces.get(name) as MeshInstance3D
		if is_instance_valid(mi):mi.visible=mi.mesh!=null and (carry if name=="harness" else not front)
	if is_instance_valid(w._mantle) and w._mantle.is_inside_tree():
		if cape_on and w._mantle.get_parent()!=_pack:
			w._mantle.reparent(_pack,false)
			w._mantle.transform=Transform3D.IDENTITY
		if not cape_on or front:w._mantle.hide()

func coat_pattern(body:int)->String:
	if variant=="drac":return "shift"
	match body:
		-1:return "shift"
		0:return "robe"
		1:return "leather"
		2:return "ring"
		3:return "scales"
		4:return "chain"
		5,15:return "plate"
		16,18,19:return "hide"
	return "wyrm"

func _dress(kind:String)->void:
	var coat:=piece("coat",kind,rare(0))
	piece("legs","boots" if value("feet")>=0 or value("barding")>=0 else "shoes",rare(3) or rare(5))
	var portrait:=piece("face","face")
	if portrait and variant in ["human","elf","dwarf"]:
		if not _portrait:
			_portrait=ShaderMaterial.new()
			_portrait.shader=preload("res://shaders/carved_face.gdshader")
			_portrait.set_shader_parameter("complexion",load(DIR+variant+"_complexion.res"))
			_portrait.set_shader_parameter("winter",variant=="elf")
			_portrait.set_shader_parameter("copper",variant=="dwarf")
		portrait.material_override=_portrait
	if variant in ["human","dwarf","elf"]:piece("hair","hair")
	piece("cuffs","gauntlets" if value("hands")>=0 else "cuffs",rare(2))
	if coat and coat.mesh:
		hand_scale=clampf(float(coat.mesh.get_meta("hand",.054))/.061,.714,1.34)
		_grips()

func wrist_contact(right:bool)->Vector3:
	var deep:=right and not bow and str(w._hero_wpn_key) not in ["","unarmed"]
	return Vector3(.103 if deep else .081,-.012,-.034 if deep else (-.026 if right else .026))

func _grips()->void:
	for right in [true,false]:
		var hand:Node3D=w._hero_rhand_mount if right else w._hero_lhand_mount
		if not is_instance_valid(hand):continue
		var idx:=sk.find_bone("RightHand" if right else "LeftHand")
		var ref:Transform3D=w._hero_root.global_transform.affine_inverse()*sk.global_transform*rest(idx)
		var sign_x:=1. if right else -1.
		var axis:=Basis(Vector3.RIGHT*sign_x,Vector3.BACK,Vector3.DOWN*sign_x)
		var dx:=wrist_contact(right)
		var basis0:=ref.basis.inverse()*axis.scaled(Vector3.ONE*hand_scale)
		hand.transform=Transform3D(basis0,basis0*(-dx))
		if right:grip_right=hand
		else:grip_left=hand
		var hand_name:="right_" if right else "left_"
		for type in ["hold","fist","nock","cast","rest","pinch"]:
			var item_name:String=hand_name+type+("_mail" if value("hands")>=0 else "")
			if not _palms.has(item_name):_palms[item_name]=load(DIR+item_name+".res")
	_finger_key=["",""]
	hands("fist" if bow or w._hero_wpn_key in ["","unarmed"] else "hold","hold" if w._hero_sh_key not in ["","none"] or bow or w.hero_has_torch else "fist")
	weapon_scale=clampf(hand_scale*1.041,.724,1.135)
	if w._hero_wpn_key in ["spiked","giant_club","heavy_flail","great_mace"]:weapon_scale*=.82
	if w._hero_wpn_key in ["qstaff","trident","barbed","glaive","greataxe","greatsword"]:weapon_scale*=1.061
	# Leave a small pommel behind a two-hand grip. A sword's second
	# hand must stay below the guard. A polearm needs a much wider guide.
	var heel:float={"axe":.071,"hand_axe":.071,"mace":.046,"flail":.046,"sword":.058,
		"falchion":.037,"club":.047,"dagger":.022,"jdagger":.022,"rapier":.029,"star":.04,
		"astaff":.283,"dstaff":.287,"spear":.31,"trident":.289,"barbed":.292,"warhammer":.04}.get(w._hero_wpn_key,.0)
	stave_offset=heel*float(w._hero_wpn_spec.get("scale",1.))
	span_hands=.0
	if w._hero_sh_key in ["none",""]:
		match str(w._hero_wpn_key):
			"greatsword":
				stave_offset=.165
				span_hands=.149
			"trident","barbed","spear":
				stave_offset=.279
				span_hands=.331
			"glaive","halberd","qstaff":
				stave_offset=.465 if w._hero_wpn_key=="qstaff" else .328
				span_hands=.369
			"greataxe","heavy_flail","spiked","maul","giant_club","great_mace":
				stave_offset=.109 if w._hero_wpn_key=="greataxe" else .039
				span_hands=.217
			"crossbow":span_hands=.245
	if is_instance_valid(w._hero_axe_node):
		w._hero_axe_node.position=Vector3.UP*stave_offset*weapon_scale/hand_scale
		w._hero_axe_node.scale=Vector3.ONE*weapon_scale/hand_scale
	w._cache_hero_axe_in_hand_xf()
	if is_instance_valid(w._hero_shield_node):
		var ss:float={"buckler":.758,"kite":.811,"tower":.931}.get(str(w._hero_sh_key),.8)
		var shield_basis:=Basis(Vector3.UP,-PI*.5).scaled(Vector3.ONE*ss)
		w._hero_shield_node.transform=Transform3D(shield_basis,shield_basis*Vector3(0.,.0,.117))
	if bow:
		if not bow_mat:bow_mat=_material()
		bow_scale=clampf(hand_scale,.694,1.066)*(1.16 if w._hero_wpn_key=="longbow" else .947)
		bow_mesh=_asset("bow","recurve",grip_left,false)
		bow_mesh.material_override=bow_mat
		bow_mesh.scale=Vector3.ONE*bow_scale/hand_scale
		shaft=_asset("shaft","arrow",bow_mesh,false)
		reserve=_asset("reserve","arrow",w._arrow_case,false)
		var ratio:float=bow_scale/float(_back.get_meta("quiver_scale"))
		var axis:=Vector3(-.067,-1.,.0).normalized()
		var ferrule:=Vector3(.146,.18,.009)
		var point:=ferrule-axis*(.122+.168*ratio)
		reserve.transform=Transform3D(Basis.looking_at(-axis,Vector3.BACK).scaled(Vector3.ONE*ratio),point)
		draw(.0,false)
	else:
		if is_instance_valid(bow_mesh):bow_mesh.hide()
		if is_instance_valid(shaft):shaft.hide()
	if is_instance_valid(w._hero_weapon_holder):
		w._hero_weapon_holder.visible=not bow
	if is_instance_valid(w._hero_torch_node):
		w._hero_torch_node.position=Vector3(0.,.034,.0)
	show_equipment()

func hands(right:String,left:String)->void:
	if not fitted:return
	if _finger_key[0]!=right:_hand(0,right,grip_right)
	if _finger_key[1]!=left:_hand(1,left,grip_left)

func _hand(index:int,kind:String,parent:Node3D)->void:
	if not is_instance_valid(parent):return
	var key:="right_" if index==0 else "left_"
	var id:=key+kind+("_mail" if value("hands")>=0 else "")
	var fingers:=_asset(key+"hand",id,parent,false,rare(2))
	if fingers and value("hands")<0:fingers.material_override=_glove
	_finger_key[index]=kind

func draw(strain:float,nocked:bool)->Vector3:
	var pt:=Vector3(.208+.406*strain,.092,-.004)
	if not bow or not is_instance_valid(bow_mesh):return pt
	bow_mat.set_shader_parameter("draw",strain)
	shaft.visible=nocked
	if nocked:
		var axis:=(Vector3(0.,.092,-.042)-pt).normalized()
		shaft.transform=Transform3D(Basis.looking_at(-axis,Vector3.UP),pt)
	return pt
