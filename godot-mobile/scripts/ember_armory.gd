extends RefCounted
## Model ids and socket-space trail coordinates only. Core reach, inventory,
## attack delay and line of fire are never inferred from rendered props.
const ROOT:="res://assets/ember/"

static func _spec(key:String,scale:float,inside:float,tip:float,width:float,extent:float,ranged:=false)->Dictionary:
	return {"key":key,"path":ROOT+key+".glb","scale":scale,"offset":Vector3.ZERO,"rot_deg":Vector3.ZERO,
		"b_in":Vector3(0,inside,0),"b_out":Vector3(-width,tip,0),
		"b_c":Vector3(-width*.86,inside*.36+tip*.64,0),"ranged":ranged,"staff":key in ["qstaff","wand","dstaff","astaff"],"reach":extent}

static func weapon(s:String)->Dictionary:
	if "demon trident" in s or "恶魔三叉戟" in s:return _spec("barbed",1.04,.75,1.19,.053,1.18)
	if "trident" in s or "trishula" in s or "三叉戟" in s or "三股戟" in s:return _spec("trident",1.,.74,1.15,.043,1.18)
	if "glaive" in s or "长柄刀" in s:return _spec("glaive",.91,.67,1.17,.109,1.18)
	if "spiked club" in s or "狼牙棒" in s:return _spec("spiked",1.36,.64,1.12,.16,1.14)
	if "giant club" in s or "巨人木棒" in s or "巨棒" in s:
		var giant:=_spec("club",1.39,.67,1.13,.132,1.14)
		giant.key="giant_club"
		return giant
	if "club" in s or "木棒" in s:return _spec("club",1.,.48,.81,.086,.95)
	if "flail" in s or "连枷" in s or "链枷" in s:
		if "dire flail" in s or "凶蛮" in s:
			var heavy:=_spec("flail",1.30,.585,.76,.39,1.05)
			heavy.key="heavy_flail"
			return heavy
		return _spec("flail",1.06,.48,.6,.322,.97)
	if "morningstar" in s or "eveningstar" in s or "星锤" in s:return _spec("star",1.04,.51,.92,.114,1.03)
	if "great mace" in s or "巨型钉头锤" in s:
		var heavy:=_spec("mace",1.31,.647,1.08,.13,1.12)
		heavy.key="great_mace"
		return heavy
	if "mace" in s or "钉头锤" in s:return _spec("mace",1.,.51,.84,.099,.99)
	if "whip" in s or "scourge" in s or "鞭" in s or "圣洁天谴" in s:return _spec("whip",1.03,.37,.80,.255,.94)
	if "short sword" in s or ("短剑" in s and not "迅捷" in s):return _spec("shortsword",1.,.192,.698,.034,.92)
	if "hand cannon" in s or "手炮" in s:return _spec("handcannon",1.17,.02,.56,.0,.8,true)
	if "sling" in s or "投石" in s:return _spec("sling",1.,.03,.63,.0,.8,true)
	if "shortbow" in s or "short bow" in s or "longbow" in s or "long bow" in s or "短弓" in s or "长弓" in s:
		var long_bow:="longbow" in s or "long bow" in s or "长弓" in s
		var bow:=_spec("bow",1.04 if long_bow else .895,-.25,.49,.0,.8,true)
		if long_bow:bow.key="longbow"
		bow.rot_deg=Vector3(0.,-3.,-59.)
		return bow
	return {}

static func missile(label:String)->String:
	var s:=label.to_lower()
	if "石" in s or "stone" in s or "rock" in s:return "stones"
	if "投网" in s or "net" in s:return "net"
	if "回旋镖" in s or "boomerang" in s:return "boomerang"
	if "标枪" in s or "javelin" in s:return "javelin"
	return "darts"

static func apparel(label:String)->String:
	var s:=label.to_lower()
	if "plate" in s or "板甲" in s:return "plate"
	if "长袍" in s or "robe" in s:return "robe"
	if "头盔" in s or "helmet" in s:return "helm"
	if "皮甲" in s or "leather" in s or "animal skin" in s:return "leather"
	if "cloak" in s or "斗篷" in s or "披风" in s or "披巾" in s or "围巾" in s or "scarf" in s:return "mantle"
	if "手套" in s or "gloves" in s:return "gloves"
	if "boots" in s or "靴" in s:return "boots"
	if "hat" in s or "帽" in s or s=="cap" or s.ends_with(" cap"):return "hat"
	if "法球" in s or "宝珠" in s or "orb" in s:return "focus"
	return "scale"

static func mostly_wood(key:String)->bool:
	return key in ["club","giant_club","spiked","bow","longbow","crossbow","whip","sling","qstaff","quiver"]

# Move the bounding box, never the hand-space origin. The same rule makes
# a long spear and a reversed grip dagger rest in their own cell on slopes.
static func _expand(node:Node,xf:Transform3D,parts:Array[AABB])->void:
	var local:=xf
	if node is Node3D:local=xf*node.transform
	if node is MeshInstance3D and node.mesh!=null:
		parts.append(local*node.get_aabb())
	for part in node.get_children():_expand(part,local,parts)

static var _boxes:Dictionary={}
static func lay_down(root:Node3D,model:String,yaw:float,factor:float)->void:
	if not _boxes.has(model):
		var parts:Array[AABB]=[]
		for part in root.get_children():_expand(part,Transform3D.IDENTITY,parts)
		if parts.is_empty():return
		_boxes[model]=parts
	# Rotate each mesh box first. Rotating their combined box otherwise adds
	# empty space around an off-centre chain or blade, shifting it on the tile.
	var boxes:Array[AABB]=_boxes[model]
	var rot:=Basis(Vector3.UP,deg_to_rad(yaw))*Basis(Vector3.RIGHT,PI*.5)
	var turn:=Transform3D(rot,Vector3.ZERO)
	var box:=turn*boxes[0]
	for i in range(1,boxes.size()):box=box.merge(turn*boxes[i])
	var dim:=box.size[box.size.max_axis_index()]
	var amount:=minf(factor,1.49/maxf(.001,dim))
	root.basis=rot.scaled(Vector3.ONE*amount)
	root.position=Vector3(0.,box.size.y*amount*.5+.025,0.)-box.get_center()*amount

static func finish(node:Node,metal:float,rough:float,shadow:bool=false)->void:
	if node is MeshInstance3D:
		var mi:=node as MeshInstance3D
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mesh:=mi.mesh
		if mesh:
			for i in mesh.get_surface_count():
				var prior:=mi.get_active_material(i)
				var mat:=(prior.duplicate() as StandardMaterial3D) if prior is StandardMaterial3D else StandardMaterial3D.new()
				if (mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_COLOR)!=0 and mat.albedo_texture==null:
					mat.vertex_color_use_as_albedo=true
					mat.vertex_color_is_srgb=false
				if metal>=0.:mat.metallic=metal
				if rough>=0.:mat.roughness=rough
				mat.emission_enabled=false
				mi.set_surface_override_material(i,mat)
	for ch in node.get_children():finish(ch,metal,rough,shadow)
