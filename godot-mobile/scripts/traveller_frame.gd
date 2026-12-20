extends SkeletonModifier3D

# Alter the length of individual segments in the live pose. The imported
# rest and animation resources can thus still be shared by NPCs. Godot resets
# skeleton modifiers at the end of each pass, so no correction accumulates.
var sk:Skeleton3D
var rest:Array[Transform3D]=[]
var joints:=PackedInt32Array()
var changes:=PackedVector3Array()
var rise:=.0
var adjust_eye:=.0

func install(world:Node3D,skin:Skin,shape:Mesh)->void:
	name="BodyProportions"
	sk=world._hero_skel
	var root_to_model:Transform3D=world._hero_root.global_transform.affine_inverse()*sk.global_transform
	var inv_basis:=root_to_model.basis.inverse()
	var offsets:Dictionary=shape.get_meta("offsets",{})
	for i in sk.get_bone_count():
		var key:=str(sk.get_bone_name(i))
		var data:Array=offsets.get(key,[.0,.0,.0])
		var target:=sk.get_bone_global_rest(i)
		var diff:=Vector3(data[0],data[1],data[2])
		target.origin+=inv_basis*diff
		rest.append(target)
		if key=="Head":
			rise=diff.y
			adjust_eye=rise+float(shape.get_meta("face_unit",.11))*.387
	for i in sk.get_bone_count():
		var parent:=sk.get_bone_parent(i)
		var corrected:=rest[parent].affine_inverse()*rest[i] if parent>=0 else rest[i]
		var delta:=corrected.origin-sk.get_bone_rest(i).origin
		if delta.length_squared()<.0000000001:continue
		joints.append(i)
		changes.append(delta)
	for i in skin.get_bind_count():
		var idx:=skin.get_bind_bone(i)
		if idx<0:idx=sk.find_bone(skin.get_bind_name(i))
		if idx>=0:skin.set_bind_pose(i,rest[idx].affine_inverse())
	sk.add_child(self)

func _process_modification_with_delta(_delta:float)->void:
	for i in joints.size():
		var bone:=joints[i]
		sk.set_bone_pose_position(bone,sk.get_bone_pose_position(bone)+changes[i])
