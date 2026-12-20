extends SkeletonModifier3D
class_name RightArmIKModifier

signal post_ik_tick(delta: float)

## 真实右臂两骨解析 IK + 脊柱拧腰/前倾 + 第一人称全角色通用持握稳姿修改器（Godot 4.7）
## 铁律：只通过 Skeleton3D.set_bone_pose_rotation() 修改关节局部旋转，
## 绝不修改骨骼 origin/scale，100% 保证蒙皮盔甲/手臂/铁手套绝不拉伸变形！

var ik_weight := 0.0
var target_world := Vector3.ZERO
var pole_world := Vector3.ZERO
var spine_twist_rad := 0.0
var spine_pitch_rad := 0.0
var hand_extra_euler := Vector3.ZERO
var hand_lock_to_rest := false
var shoulder_lift_rad := 0.0
var shoulder_fwd_rad := 0.0

## 第一人称稳姿防晃模式（全角色通用）：
## 1) 先把上臂/前臂局部旋转复位到该角色自身的 Idle 姿态，彻底消除 Run/Walk 动画自带前臂扭转；
## 2) 在 _apply_ik()（process_priority=500，晚于动画与相机更新）里直接从 target_root_node 换算目标，零帧滞后；
## 3) 将手掌全局朝向精准锁定到 target_root_node 空间下的 Idle 握持朝向，抵消躯干前倾/侧倾/甩臂！
var steady_hold_mode := false
var hand_extra_in_root := false
var use_root_space := false
var target_root_node: Node3D = null
var target_local_in_root := Vector3.ZERO
var pole_local_in_root := Vector3.ZERO

var _spine2_idx := -1
var _shoulder_idx := -1
var _arm_idx := -1
var _forearm_idx := -1
var _hand_idx := -1
var _len_a := 0.24
var _len_b := 0.20
var _ready_ok := false
var _bound_skel: Skeleton3D = null
var _last_applied_frame := -1

var _has_idle_ref := false
var _idle_arm_q := Quaternion.IDENTITY
var _idle_forearm_q := Quaternion.IDENTITY
var _idle_hand_q := Quaternion.IDENTITY
var _idle_shoulder_in_root := Vector3(-0.30, 1.05, -0.10)
var _idle_hand_pos_in_root := Vector3(-0.42, 0.64, -0.20)
var _idle_hand_rot_in_root := Quaternion.IDENTITY
var _idle_reach_in_root := 0.48
var _steady_hold_local := Vector3(-0.42, 0.70, -0.08)
var _steady_pole_local := Vector3(-0.90, 0.90, -0.45)


func _find_bone_any(skel: Skeleton3D, candidates: Array[String]) -> int:
	for nm in candidates:
		var idx := skel.find_bone(nm)
		if idx >= 0:
			return idx
	var cnt := skel.get_bone_count()
	for nm in candidates:
		var low := nm.to_lower()
		for i in range(cnt):
			var bn := skel.get_bone_name(i).to_lower()
			if bn == low or bn.ends_with(":" + low) or bn.ends_with("_" + low) or bn.ends_with("." + low):
				return i
	return -1


func bind_skeleton(skel: Skeleton3D) -> void:
	if skel == null:
		return
	_bound_skel = skel
	active = true
	influence = 1.0
	# 在默认 priority=0 的 AnimationPlayer 与相机更新完成后再叠加 IK，消除 1 帧滞后
	process_priority = 500
	set_process(true)
	_spine2_idx = _find_bone_any(skel, ["Spine2", "Spine1", "UpperChest", "Chest", "spine_03", "spine_02"])
	_shoulder_idx = _find_bone_any(skel, ["RightShoulder", "Shoulder.R", "shoulder_r", "clavicle_r", "RightClavicle"])
	_arm_idx = _find_bone_any(skel, ["RightArm", "RightUpperArm", "UpperArm.R", "upper_arm.R", "upperarm_r", "Arm.R"])
	_forearm_idx = _find_bone_any(skel, ["RightForeArm", "RightLowerArm", "LowerArm.R", "forearm.R", "ForeArm.R", "lowerarm_r"])
	_hand_idx = _find_bone_any(skel, ["RightHand", "Hand.R", "hand_r", "Wrist.R"])
	if _arm_idx >= 0 and _forearm_idx >= 0 and _hand_idx >= 0:
		var pa := skel.get_bone_global_rest(_arm_idx).origin
		var pb := skel.get_bone_global_rest(_forearm_idx).origin
		var pc := skel.get_bone_global_rest(_hand_idx).origin
		_len_a = maxf(0.08, pa.distance_to(pb))
		_len_b = maxf(0.08, pb.distance_to(pc))
		_ready_ok = true


func _get_rel_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	## 沿父链计算 node 相对 ancestor 的精确变换，不依赖 is_inside_tree()（兼容 _ready/_initialize 阶段）
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	if cur == ancestor:
		return xf
	if node.is_inside_tree() and ancestor.is_inside_tree():
		return ancestor.global_transform.affine_inverse() * node.global_transform
	return node.transform


func capture_idle_reference(root_node: Node3D) -> void:
	## 采样当前（应已 seek 到 Idle 0.0）骨骼作为该角色的自然持握基准，适配任意身高/体型/模型
	if not _ready_ok or _bound_skel == null or root_node == null:
		return
	_bound_skel.force_update_all_bone_transforms()
	_idle_arm_q = _bound_skel.get_bone_pose_rotation(_arm_idx).normalized()
	_idle_forearm_q = _bound_skel.get_bone_pose_rotation(_forearm_idx).normalized()
	_idle_hand_q = _bound_skel.get_bone_pose_rotation(_hand_idx).normalized()

	var sk_in_root := _get_rel_transform(_bound_skel, root_node)
	var arm_r_xf := sk_in_root * _bound_skel.get_bone_global_pose(_arm_idx)
	var fore_r_xf := sk_in_root * _bound_skel.get_bone_global_pose(_forearm_idx)
	var hand_r_xf := sk_in_root * _bound_skel.get_bone_global_pose(_hand_idx)

	var arm_r := arm_r_xf.origin
	var fore_r := fore_r_xf.origin
	var hand_r := hand_r_xf.origin
	_idle_shoulder_in_root = arm_r
	_idle_hand_pos_in_root = hand_r
	_idle_reach_in_root = maxf(0.20, arm_r.distance_to(fore_r) + fore_r.distance_to(hand_r))

	_idle_hand_rot_in_root = hand_r_xf.basis.orthonormalized().get_rotation_quaternion().normalized()

	# 按该角色自身肩位与臂展自动推算右腰外侧自然稳持点（在 Idle 与 Run 前倾之间均留足余量，绝不超伸也不穿腿）
	var r_sign := -1.0 if arm_r.x <= 0.0 else 1.0
	var reach := _idle_reach_in_root
	var sx := arm_r.x + r_sign * (0.28 * reach)
	if r_sign < 0.0:
		sx = minf(sx, hand_r.x - 0.01)
	else:
		sx = maxf(sx, hand_r.x + 0.01)
	var sy := arm_r.y - 0.74 * reach
	var sz := arm_r.z + 0.30 * reach
	_steady_hold_local = Vector3(sx, sy, sz)
	_steady_pole_local = Vector3(arm_r.x + r_sign * (1.25 * reach), arm_r.y - 0.30 * reach, arm_r.z - 0.65 * reach)
	_has_idle_ref = true


func get_steady_hold_local() -> Vector3:
	return _steady_hold_local


func get_steady_pole_local() -> Vector3:
	return _steady_pole_local


func has_idle_reference() -> bool:
	return _has_idle_ref


func get_hand_bone_index() -> int:
	return _hand_idx


func get_idle_shoulder_local() -> Vector3:
	return _idle_shoulder_in_root


func get_idle_reach() -> float:
	return _idle_reach_in_root


func _safe_quat_from_to(a: Vector3, b: Vector3) -> Quaternion:
	var an := a.normalized()
	var bn := b.normalized()
	var d := an.dot(bn)
	if d > 0.9999:
		return Quaternion.IDENTITY
	if d < -0.9999:
		var axis := an.cross(Vector3.UP)
		if axis.length_squared() < 0.001:
			axis = an.cross(Vector3.RIGHT)
		return Quaternion(axis.normalized(), PI)
	return Quaternion(an, bn)


func _set_bone_global_rot_delta(skel: Skeleton3D, idx: int, q_delta_skel: Quaternion, w: float) -> void:
	var gp := skel.get_bone_global_pose(idx)
	var cur_gq := gp.basis.orthonormalized().get_rotation_quaternion()
	var goal_gq := (q_delta_skel * cur_gq).normalized()
	var new_gq := cur_gq.slerp(goal_gq, w)
	var p_idx := skel.get_bone_parent(idx)
	var p_gq := Quaternion.IDENTITY
	if p_idx >= 0:
		p_gq = skel.get_bone_global_pose(p_idx).basis.orthonormalized().get_rotation_quaternion()
	var new_lq := (p_gq.inverse() * new_gq).normalized()
	skel.set_bone_pose_rotation(idx, new_lq)


func _process(delta: float) -> void:
	_apply_ik()
	post_ik_tick.emit(delta)


func _process_modification_with_delta(_delta: float) -> void:
	_apply_ik()


func _process_modification() -> void:
	_apply_ik()


func _apply_ik() -> void:
	if not _ready_ok or ik_weight <= 0.001:
		return
	var fr := Engine.get_process_frames()
	if fr == _last_applied_frame:
		return
	var skel := _bound_skel if is_instance_valid(_bound_skel) else get_skeleton()
	if skel == null or not skel.is_inside_tree():
		return
	_last_applied_frame = fr
	var w := clampf(ik_weight, 0.0, 1.0)

	# 1. Spine2 轻微拧腰与前倾（纯局部旋转）
	if _spine2_idx >= 0 and (absf(spine_twist_rad) > 0.001 or absf(spine_pitch_rad) > 0.001):
		var q_sp := Quaternion.from_euler(Vector3(spine_pitch_rad * w, spine_twist_rad * w, 0.0))
		_set_bone_global_rot_delta(skel, _spine2_idx, q_sp, 1.0)

	# 2. RightShoulder 轻微前探/耸肩（纯旋转，绝不拉伸！）
	if _shoulder_idx >= 0 and (absf(shoulder_lift_rad) > 0.001 or absf(shoulder_fwd_rad) > 0.001):
		var q_sh := Quaternion.from_euler(Vector3(0.0, shoulder_fwd_rad * w, shoulder_lift_rad * w))
		_set_bone_global_rot_delta(skel, _shoulder_idx, q_sh, 1.0)

	# 2.5 稳姿防晃模式下，先将上臂/前臂复位到 Idle 局部旋转，清除 Run/Walk 扭转（避免斧刃翻转与袖子拧麻花）
	if steady_hold_mode and _has_idle_ref:
		var cur_aq := skel.get_bone_pose_rotation(_arm_idx).normalized()
		var cur_fq := skel.get_bone_pose_rotation(_forearm_idx).normalized()
		skel.set_bone_pose_rotation(_arm_idx, cur_aq.slerp(_idle_arm_q, w).normalized())
		skel.set_bone_pose_rotation(_forearm_idx, cur_fq.slerp(_idle_forearm_q, w).normalized())

	# 3. 变换目标手掌与肘部极点到 Skeleton3D 本地空间（若启用 root 空间，则实时读取当帧最新根节点，零滞后！）
	var eff_target_w := target_world
	var eff_pole_w := pole_world
	var has_root := use_root_space and is_instance_valid(target_root_node) and target_root_node.is_inside_tree()
	if has_root:
		var rgt := target_root_node.global_transform
		eff_target_w = rgt * target_local_in_root
		eff_pole_w = rgt * pole_local_in_root

	var inv_sk := skel.global_transform.affine_inverse()
	var tgt := inv_sk * eff_target_w
	var pole := inv_sk * eff_pole_w

	var a_pos := skel.get_bone_global_pose(_arm_idx).origin
	var b_pos := skel.get_bone_global_pose(_forearm_idx).origin
	var c_pos := skel.get_bone_global_pose(_hand_idx).origin

	var cur_u := b_pos - a_pos
	var cur_l := c_pos - b_pos
	if cur_u.length_squared() < 0.00001 or cur_l.length_squared() < 0.00001:
		return

	var to_t := tgt - a_pos
	var d_raw := to_t.length()
	if d_raw < 0.001:
		return
	var min_d := absf(_len_a - _len_b) + 0.02
	var max_d := _len_a + _len_b - 0.008
	var d := clampf(d_raw, min_d, max_d)
	var dir_t := to_t / d_raw

	var cos_a := clampf((_len_a * _len_a + d * d - _len_b * _len_b) / (2.0 * _len_a * d), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a))

	var to_p := pole - a_pos
	var bend := to_p - dir_t * to_p.dot(dir_t)
	if bend.length_squared() < 0.0001:
		bend = Vector3(-1.0, -0.4, -0.2)
		bend = bend - dir_t * bend.dot(dir_t)
	bend = bend.normalized()

	var elbow_goal := a_pos + (dir_t * cos_a + bend * sin_a) * _len_a
	var hand_goal := a_pos + dir_t * d

	# 4. 依次只旋转上臂、前臂、手腕（每次修改后自动刷新子骨全局位置）
	var q_da := _safe_quat_from_to(cur_u, elbow_goal - a_pos)
	_set_bone_global_rot_delta(skel, _arm_idx, q_da, w)

	var new_b := skel.get_bone_global_pose(_forearm_idx).origin
	var new_c := skel.get_bone_global_pose(_hand_idx).origin
	var q_db := _safe_quat_from_to(new_c - new_b, hand_goal - new_b)
	_set_bone_global_rot_delta(skel, _forearm_idx, q_db, w)

	if steady_hold_mode and _has_idle_ref and has_root:
		# 直接将手掌全局朝向锁定在 target_root_node 水平坐标系下的 Idle 握持朝向，
		# 无论躯干如何前倾/侧倾/扭腰或前臂如何随步态微调，手中武器均纹丝不动（全角色通用！）
		var root_gq := target_root_node.global_transform.basis.orthonormalized().get_rotation_quaternion()
		var sk_gq := skel.global_transform.basis.orthonormalized().get_rotation_quaternion()
		var goal_gq_skel := (sk_gq.inverse() * root_gq * _idle_hand_rot_in_root).normalized()
		if hand_extra_euler.length_squared() > 0.0001:
			var q_he := Quaternion.from_euler(hand_extra_euler)
			if hand_extra_in_root:
				goal_gq_skel = (sk_gq.inverse() * root_gq * q_he * _idle_hand_rot_in_root).normalized()
			else:
				goal_gq_skel = (goal_gq_skel * q_he).normalized()
		var p_idx := skel.get_bone_parent(_hand_idx)
		var p_gq := Quaternion.IDENTITY
		if p_idx >= 0:
			p_gq = skel.get_bone_global_pose(p_idx).basis.orthonormalized().get_rotation_quaternion()
		var goal_lq := (p_gq.inverse() * goal_gq_skel).normalized()
		var cur_hq := skel.get_bone_pose_rotation(_hand_idx).normalized()
		skel.set_bone_pose_rotation(_hand_idx, cur_hq.slerp(goal_lq, w).normalized())
	elif hand_lock_to_rest:
		var cur_hq := skel.get_bone_pose_rotation(_hand_idx).normalized()
		var rest_hq := skel.get_bone_rest(_hand_idx).basis.orthonormalized().get_rotation_quaternion()
		skel.set_bone_pose_rotation(_hand_idx, cur_hq.slerp(rest_hq, w).normalized())
	elif hand_extra_euler.length_squared() > 0.0001:
		var q_he := Quaternion.from_euler(hand_extra_euler * w)
		_set_bone_global_rot_delta(skel, _hand_idx, q_he, 1.0)
	skel.force_update_all_bone_transforms()
