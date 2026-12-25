extends Node3D
class_name Dungeon3DWorld

## 《地牢爬行石汤》真 3D 动态随机地牢渲染器（Godot 4.7.2）
## 主地牢使用月光、火把、角色补光和随视角变化的剖面。其他分支沿用原场景照明。
## - 支持第三人称（斜俯/特写/高俯）与【第一人称真人眼高视角】（完整实墙 + 石窟穹顶 + 步态微震 + 手持盾斧）
## - 全部 35 项正版 CC0/CC-BY 实录拟音（左右脚独立石板步声、空间 3D 火把噼啪声、兵器斩击/金属格挡/怪鸣/开门/拾取）
## - 物理级战斗特效（3D 弯曲月牙刀光、重力弹地冷却金属火花、打击瞬间点光源闪光、星芒与重力血滴飞溅）

const GearInfo:=preload("res://scripts/ember_gear.gd")
const Regalia := preload("res://scripts/vault_regalia.gd")
const TILE := 1.80
const WALL_H_3P := 1.88
const WALL_H_TOP := 0.78
const WALL_H_FP := 2.38
const EYE_HEIGHT := 1.44
const MAX_TORCH_LIGHTS := 8
const MAX_SHADOW_TORCHES := 4
const HERO_RADIUS := 0.40
const MON_RADIUS := 0.42

const HERO_SCALE := 1.08
const HERO_WALK_NAT_SPD := 0.55
const HERO_RUN_NAT_SPD := 1.45
const HERO_MAX_SPEED := 3.55

signal world_tile_tapped(gx: int, gy: int)
signal hero_hurt(intensity: float)
signal target_changed(mid: int)
signal game_over_fx(info: Dictionary)

# 共享 PBR 材质
var _mat_floor_los: StandardMaterial3D
var _mat_floor_fog: StandardMaterial3D
var _mat_wall_los: StandardMaterial3D
var _mat_wall_fog: StandardMaterial3D
var _mat_wall_cap: StandardMaterial3D
var _mat_ceiling_los: StandardMaterial3D
var _mat_wall_metal: StandardMaterial3D
var _mat_wall_crystal: StandardMaterial3D
var _mat_wall_clear: StandardMaterial3D
var _mat_tree_pbr: StandardMaterial3D
var _mat_water_shader: ShaderMaterial
var _mat_water_shallow: ShaderMaterial
var _mat_lava_mat: ShaderMaterial
# 共享 5 套火把材质（整层几十支火把全部复用，避免每支新建 15 个材质触发驱动编译卡顿！）
var _mat_torch_core: StandardMaterial3D
var _mat_torch_body: StandardMaterial3D
var _mat_torch_ember: StandardMaterial3D
var _mat_torch_bracket: StandardMaterial3D
var _mat_torch_wood: StandardMaterial3D

# 9 种怪物常居与全分支生态材质池与 MultiMesh 合批（0:石砖 1:山洞 2:苔藓 3:兽人 4:古墓 5:宝库 6:冰窟 7:炼狱 8:佐特）
var _biome_floor_los: Array[StandardMaterial3D] = []
var _biome_floor_fog: Array[StandardMaterial3D] = []
var _biome_wall_los: Array[StandardMaterial3D] = []
var _biome_wall_fog: Array[StandardMaterial3D] = []
var _biome_ceil_los: Array[StandardMaterial3D] = []
var _mm_b_floor_los: Array[MultiMeshInstance3D] = []
var _mm_b_floor_fog: Array[MultiMeshInstance3D] = []
var _mm_b_wall_los: Array[MultiMeshInstance3D] = []
var _mm_b_wall_fog: Array[MultiMeshInstance3D] = []
var _mm_b_ceil: Array[MultiMeshInstance3D] = []
var _mm_deco_stalactite: MultiMeshInstance3D
var _mm_deco_rock: MultiMeshInstance3D
var _mm_deco_mushroom: MultiMeshInstance3D
var _mm_deco_timber: MultiMeshInstance3D
var _mm_deco_pillar: MultiMeshInstance3D
var _cell_biomes: Dictionary = {}
var _biome_seeded_mids: Dictionary = {}

# 批量渲染 MultiMesh
var _mm_floor_los: MultiMeshInstance3D
var _mm_floor_fog: MultiMeshInstance3D
var _mm_mortar: MultiMeshInstance3D
var _mm_puddle: MultiMeshInstance3D
var _mm_ceiling: MultiMeshInstance3D
var _mm_wall_body_los: MultiMeshInstance3D
var _mm_wall_body_fog: MultiMeshInstance3D
var _mm_wall_cap_all: MultiMeshInstance3D
var _mm_wall_cut_los: MultiMeshInstance3D
var _mm_wall_cut_cap: MultiMeshInstance3D
var _mm_wall_metal: MultiMeshInstance3D
var _mm_wall_crystal: MultiMeshInstance3D
var _mm_wall_clear: MultiMeshInstance3D
var _mm_water: MultiMeshInstance3D
var _mm_water_shallow: MultiMeshInstance3D
var _mm_lava: MultiMeshInstance3D
var _basin:=preload("res://scripts/ember_basin.gd").new()

# 场景容器
var _env_root: Node3D
var _props_root: Node3D
var _torches_root: Node3D
var _actors_root: Node3D
var _vfx_root: Node3D
var _cam_pivot: Node3D
var _cam: Camera3D

# 真实身体第一人称（摄像机直接装在主角 Head 骨骼眼眶位置，绝无空中漂浮假盾假斧！）
var _hero_head_idx := -1
var _hero_head_meshes: Array[MeshInstance3D] = []
var _hero_axe_node: Node3D = null
var _hero_chalk_node: Node3D = null
var _hero_shield_node: Node3D = null
var _hero_back_shield: Node3D = null
var _hero_torch_node: Node3D = null
var _hero_torch_flames: Array[Node3D] = []
var _hero_torch_tip: Node3D = null
var hero_has_torch := false
var hero_torch_lit := false
var _hero_arm_ik: RightArmIKModifier = null
const TravellerPose:=preload("res://scripts/traveller_pose.gd")
var _pose:TravellerPose
var _form:SkeletonModifier3D
var reduced_motion:=false:
	set(value):
		reduced_motion=value
		if _basin:_basin.motion(value)
var _fp_eye_y_smooth := 1.32
var _fp_eye_fwd_smooth := 0.14
var _hero_species_key := ""
var _hero_wpn_key := ""
var _hero_sh_key := ""
var _hero_spec: Dictionary = {}
var _hero_wpn_spec: Dictionary = {}
var _hero_rhand_mount: Node3D = null
var _hero_lhand_mount: Node3D = null
var _hero_back_shield_attach: BoneAttachment3D = null
var _hero_weapon_holder: Node3D = null
var _arrow_case:Node3D
var _wardrobe:=preload("res://scripts/traveller_wardrobe.gd").new()
var _hero_native_shield: Node3D = null
var _hero_walk_nat_spd := HERO_WALK_NAT_SPD
var _hero_run_nat_spd := HERO_RUN_NAT_SPD
var _hero_eye_fwd := 0.14
var _hero_eye_y_add := 0.14
# 空手开局的首份增量包可能不含武器/盾牌。未收到装备前保持空挂点。
var _last_wpn_args: Array = ["", "", -1, false]
var _last_sh_args: Array = ["", ""]

# 慢速有力三段式战斧劈砍 + 延迟命中同步 + 顿帧（Hitstop）+ 实时钢刃拖尾刀光
const HERO_ATK_HIT_P := 0.49
var _hero_atk_active := false
var _hero_atk_elapsed := 0.0
var _hero_atk_dur := 0.92
var _hero_atk_target_world := Vector3.ZERO
var _hero_atk_target_grid := Vector2i(-9999, -9999)
var _hero_atk_target_mid := 0
var _hero_atk_lunge_max := 0.24
var _hero_atk_side_world := Vector3.ZERO
var _hero_atk_is_crit := false
var _hero_atk_mode := "hit" # "hit" / "miss" / "block"
var _hero_atk_swing_sfx_done := false
var _hero_atk_impact_done := false
var _hero_atk_need_impact_now := false
var _hero_atk_impact_ev: Dictionary = {}
var _hero_atk_kill_ev: Dictionary = {}
var _hero_atk_block_ev: Dictionary = {}
var _hero_atk_miss_ev: Dictionary = {}
var _hero_atk_sweep := false
var _followup_impacts: Array[Dictionary] = []
var _swing_started := false
var _hero_mark_need_hit_now := false
var _hero_hitstop_t := 0.0
# 显式攻击意图锁（防止底层 map 先于 melee_hit/kill 到达时把怪物提前蒸发！）
var _pending_attack_grid := Vector2i(-9999, -9999)
var _pending_attack_mid := 0
var _pending_attack_t := -99.0
var _deferred_kills: Array[Dictionary] = []
var _pending_impacts: Array[Dictionary] = []
var _dying_monsters: Dictionary = {}
var _missing_monsters: Dictionary = {}
var _recently_departed: Dictionary = {}
var _killed_grids: Dictionary = {}
# 实时战斧钢刃采样拖尾（直接从 RightHand 骨骼矩阵与 loot_axe.glb 实测刃口坐标计算，零帧滞后、随顿帧冻结）
var _hero_rhand_idx := -1
var _hero_axe_in_hand_xf := Transform3D.IDENTITY
var _hero_axe_in_hand_ok := false
var _axe_trail_mi: MeshInstance3D = null
var _axe_trail_mesh: ImmediateMesh = null
var _axe_trail_mat: ShaderMaterial = null
var _axe_trail_pts: Array[Dictionary] = []
var _axe_trail_sample_now := false

# 死亡倒地与锁定状态（死亡后 0.00m 位移，平滑倒地）
var hero_dead := false
var _hero_death_t := 0.0
# 远程拉弓/施法动作状态（与近战劈砍彻底区分，不播放挥斧刀光）
var _hero_action_kind := "" # "", "ranged", "cast"
var _hero_action_elapsed := 0.0
var _hero_action_dur := 0.50
var _hero_action_use_ik := true
var _hero_cast_hint_world := Vector3.ZERO
var _hero_cast_hint_t := -99.0

# 锁定目标选择（支持点击 3D 怪物 / 血条名牌 / 切目标按钮）
var selected_monster_id := 0
var _target_ring: MeshInstance3D = null
var _world_env: Environment = null
var _mesh_top_ring: ArrayMesh = null
var _mat_top_ring_hostile: StandardMaterial3D = null
var _mat_top_ring_trivial: StandardMaterial3D = null
var _mat_top_ring_easy: StandardMaterial3D = null
var _mat_top_ring_tough: StandardMaterial3D = null
var _mat_top_ring_nasty: StandardMaterial3D = null
var _mat_top_ring_neutral: StandardMaterial3D = null
var _mat_top_ring_crown: StandardMaterial3D = null
var _mat_top_ring_sleep: StandardMaterial3D = null
var _mat_top_ring_friendly: StandardMaterial3D = null
var _hero_top_ring: MeshInstance3D = null
var _mesh_crown_gem: BoxMesh = null
var _mat_crown_gem: StandardMaterial3D = null
# 地面 3D 翻涌云雾（火/毒/酸/冰/瘴疫/雷暴/蒸汽/烟雾等）
var _cloud_nodes: Dictionary = {}
var _mat_cloud_cache: Dictionary = {}
var _mat_cloud_border_cache: Dictionary = {}
var _mesh_cloud_quad: QuadMesh = null
# 顶点色角色/怪物共享着色器（让微弱暖石壁底亮与状态光乘在本体顶点色上，避免 StandardMaterial3D 平加纯白自发光发灰）
var _char_vc_shader_opaque: Shader = null
var _char_vc_shader_alpha: Shader = null
# 按需战术单格微网线（0=自动：战斗/顶视显示；1=常开；2=关闭）
var tactical_grid_mode := 0
var _tactical_grid_mesh: ImmediateMesh = null
var _tactical_grid_mi: MeshInstance3D = null
var _tactical_grid_last_sig := ""

# The core owns persistence. Only a currently reported corpse can outlive
# its fall animation. A floor/name pair is not a unique game identifier.
var _corpses_root: Node3D = null
var _corpses: Array[Dictionary] = []

# 实物火把持久化与掉落/砍断实体 + 余烟粒子
const TORCH_STATES_SAVE_PATH := "user://torch_states.json"
var _torch_states_all_floors: Dictionary = {}
var _torch_states_loaded := false
var _dropped_torches: Array[Dictionary] = []
var _dropped_torch_seq := 1
var _active_smoke: Array[Dictionary] = []
var _mat_smoke_shared: StandardMaterial3D = null
var _hero_mark_is_torch_chop := false
var _hero_mark_torch_wk := Vector2i.ZERO
var _hero_mark_stroke1_hit := false
var _hero_mark_stroke2_hit := false

# 墙面白色粉笔标记（1:× 2:→ 3:← 4:○）+ 真实抬手画墙动作 + 永久持久化（user://wall_marks.json）
const WALL_MARKS_SAVE_PATH := "user://wall_marks.json"
var current_hero_name := "default"
var _marks_root: Node3D = null
var _marks_all_floors: Dictionary = {}
var _marks_nodes: Dictionary = {} # key "gx,gy,nx,ny" -> {node, mat, kind, grid, normal}
var _marks_loaded := false
var _marks_loaded_floor := ""
var _tex_chalk_marks: Array[ImageTexture] = []
var _shader_chalk_mark: Shader = null
var _active_chalk_dust: Array[Dictionary] = []
var _hero_mark_active := false
var _hero_mark_elapsed := 0.0
var _hero_mark_dur := 0.86
var _hero_mark_key := ""
var _hero_mark_kind := 0
var _hero_mark_center := Vector3.ZERO
var _hero_mark_right := Vector3.RIGHT
var _hero_mark_normal := Vector3.BACK
var _hero_mark_dust_acc := 0.0

# 网格缓存
var _mesh_floor_slab: Mesh
var _mesh_floor_mortar: Mesh
var _mesh_floor_puddle: Mesh
var _mesh_wall_box: BoxMesh
var _mesh_wall_cap: BoxMesh
var _mesh_wall_cut: BoxMesh
var _mesh_quad_tile: PlaneMesh
var _mesh_crescent_slash: ArrayMesh
var _mesh_blood_drop: SphereMesh
var _last_cut_grid := Vector2i(-999, -999)
var _last_cut_yaw := -999.0
var _last_was_fp := false
var _scene_cache: Dictionary = {}

# 地牢实时网格与实体
var cells: Dictionary = {}
var chart:=preload("res://scripts/survey_map.gd").new()
var _explored_cells: Dictionary = {} # 坐标只来自游戏核心已揭示的地形。
var _prop_nodes: Dictionary = {}
var _active_doors: Dictionary = {} # 仅含正在开关插值中的门，静止后零轮询
var _item_nodes: Dictionary = {}
var _wall_torches: Dictionary = {}
# Light sources, saved states and wall panels are per tile. Only the visible
# sconces need a scene instance. Returned fixtures have no active animation.
var _free_sconces: Array[Dictionary] = []
var _torch_buckets: Dictionary = {} # 3x3 格空间哈希，消除 O(W*T) 火把间距嵌套扫描
var _smoking_torches: Dictionary = {} # 仅含 smoke_t > 0 的墙面火把，平时零轮询
var _torch_pool: Array[Dictionary] = []
var _mesh_torch_stub: CylinderMesh = null
var _mat_torch_stub: StandardMaterial3D = null
var _geometry_dirty := false

var _mantle := preload("res://scripts/vault_mantle.gd").new()
var _vault: Node3D
var _walls_added := true
var _dirty_vis_keys: Dictionary = {} # 仅视野明暗 (hv>=2) 翻转的格，走路时 O(变化格) 增量交换！
var _mm_tracked: Dictionary = {} # mmi_instance_id -> {"mmi", "keys", "count", "cap"}
var _special_wall_slot: Dictionary = {} # fixed indices for metal, crystal and translucent stone
var _tile_vis_slot: Dictionary = {} # Vector2i -> {"kind":0/1, "bi":int, "los":bool, "idx":int, "xf":Transform3D}
var _active_shadow_torch_key := ""
var _torch_sort_cam_dist := -1.0

# 动作和环境分别调节，音量与优先级在同一个末端混音器处理。
var _soundscape:=preload("res://scripts/ember_audio.gd").new()
var _sfx_torch_3d: Array[AudioStreamPlayer3D] = []
var _soles:Dictionary={}
var _seal_note:AudioStream
var _last_chime:=-10.
var _stone_pair:=0
var boot_load:=.42
var _aud_door: Array[AudioStream] = []
var _aud_swing: Array[AudioStream] = []
var _aud_hit_sword: AudioStream
var _aud_hit_heavy: AudioStream
var _aud_hit_chop: AudioStream
var _aud_hit_beast: AudioStream
var _aud_block_metal: AudioStream
var _aud_block_chain: AudioStream
const VOLTAGE=preload("res://assets/ember/foley/current.wav")
const KINDLE=preload("res://assets/ember/foley/flare.wav")
var _aud_spell_cast: AudioStream
var _aud_spell_hit: AudioStream
var _aud_mon_ogre: AudioStream
var _aud_mon_slime: AudioStream
var _aud_mon_bite: AudioStream
var _aud_pickup_coin: AudioStream
var _aud_pickup_potion: AudioStream
var _aud_pickup_armor: AudioStream
var _aud_pickup_scroll: AudioStream
var _aud_ui_click: AudioStream

# 主角实体与步态落地系统
var _hero_root: Node3D
var _hero_model: Node3D
var _hero_skel: Skeleton3D
var _hero_lf_idx := -1
var _hero_rf_idx := -1
var _hero_anim: AnimationPlayer
var _hero_body_shadow: MeshInstance3D
var _hero_lf_shadow: MeshInstance3D
var _hero_rf_shadow: MeshInstance3D
# Visual interpolation never decides which tile actually belongs to the hero.
# A new cell from Crawl is exactly one half-cycle of the running rig.
var travel_active:=false
var _stride_from:=Vector3.ZERO
var _stride_time:=1.
var _stride_seconds:=.222
var _stride_left:=false
var _stride_commit:=false
var _stride_fresh:=false
var _stride_dir:=Vector2.ZERO
var _hero_step_cd := 0.0
var _hero_wet_boot_steps := 0
var _tex_contact_shadow: ImageTexture
var _tex_bootprint: ImageTexture
var _tex_blood_stain: ImageTexture
var _tex_vfx_streak: Texture2D
var _tex_vfx_star: Texture2D
var _tex_vfx_burst: Texture2D
var _tex_vfx_vortex: Texture2D
var _tex_vfx_orb: Texture2D
var _tex_spark_needle: ImageTexture
var _active_bootprints: Array[Dictionary] = []
var _active_blood_stains: Array[Dictionary] = []
var _hero_grid := Vector2i(0, 0)
var hero_can_swim := false
var hero_can_fly := false
var _dcss_grid := Vector2i(0, 0)
var _hero_world_pos := Vector3.ZERO
var _hero_target_pos := Vector3.ZERO
var _hero_vel := Vector3.ZERO
var _hero_knock_vel := Vector3.ZERO
var _hero_yaw := 0.0
var _hero_attack_t := 0.0
var _hero_initialized := false
# Commands originate only from player input. Physics interpolates core snapshots.
var preview_tile := Vector2i(-9999, -9999)
var _hero_recoil := Vector3.ZERO
var _stair_lock_pending := false
var _stair_arrival_face_pending := false

# 全骨骼真 3D 怪物实体
var _monsters: Dictionary = {}
var label_bounds:Dictionary={}

# 点击临时指示 & 高质感物理战斗 VFX（弯曲 3D 刀光 + 弹地火花 + 动态打击闪光 + 星芒 + 重力血滴 + 元素法球）
var _move_marker: MeshInstance3D
var _move_marker_t := 0.0
var _impact_flash_light: OmniLight3D
var _impact_flash_t := 0.0
var _impact_flash_max_e := 4.5
var _active_slashes: Array[Dictionary] = []
var _active_flares: Array[Dictionary] = []
const CAST_NET=preload("res://assets/ember/foley/net.wav")
var _fury:=preload("res://scripts/ember_fury.gd").new()
var _grasp:=preload("res://scripts/ember_grasp.gd").new()
var _clash:=preload("res://scripts/combat_lights.gd").new()
var _relic:=preload("res://scripts/ember_evocation.gd").new()
var _active_blood_drops: Array[Dictionary] = []
const Arc=preload("res://scripts/ember_discharge.gd")
var _electric_count:=0
var _active_bolts: Array[Dictionary] = []
var floating_popups: Array[Dictionary] = []

# 摄像机控制（0=斜俯, 1=第一人称真眼视角, 2=近景特写, 3=战术高俯）
var cam_preset := 0
var _cam_yaw := 33.7
var _cam_pitch := 47.5
var _cam_dist := 9.8
var _goal_yaw := 33.7
var _goal_pitch := 47.5
var _goal_dist := 9.8
var _cam_focus := Vector3.ZERO
var _encounter := preload("res://scripts/encounter_view.gd").new()
# 第一人称眼睛角度（弧度：严格遵循 Godot Camera3D 本地 -Z 朝向，与人眼 360° 环顾完全一致）
var _fp_yaw := PI
var _fp_pitch := -0.06
var _fp_goal_yaw := PI
var _fp_goal_pitch := -0.06
var _shake_t := 0.0
var _shake_mag := 0.0
var _time_s := 0.0

const RealmKit:=preload("res://scripts/dungeon_realms.gd")
var current_depth:=1
var current_branch := "D"
var current_place := "地牢 · 第1层"

# 移动端/桌面端自动画质分档（手机端默认清凉流畅档，更高清画质留给电脑端）
var _is_mobile_perf := false
var _max_torch_lights := MAX_TORCH_LIGHTS
var _max_shadow_torches := MAX_SHADOW_TORCHES
var _tex_filter_mode: BaseMaterial3D.TextureFilter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
var _torch_sort_cd := 0.0
var _torch_sort_pos := Vector3(1e9, 0.0, 1e9)
var _torch_cached_scored: Array[Array] = []


func is_first_person() -> bool:
	return cam_preset == 1


func is_top_down() -> bool:
	return cam_preset == 3


func _init_perf_profile() -> void:
	var force_mob := false
	for a in OS.get_cmdline_user_args():
		if a == "--force-mobile-perf":
			force_mob = true
			break
	_is_mobile_perf = force_mob or OS.has_feature("mobile") or (OS.get_name() in ["Android", "iOS"])
	# 手机端 6 盏火把灯 + 仅 1 盏阴影灯，兼顾 Adreno 750 流畅度与长走廊远景火光实时照亮！
	_max_torch_lights = 6 if _is_mobile_perf else MAX_TORCH_LIGHTS
	_max_shadow_torches = 1 if _is_mobile_perf else MAX_SHADOW_TORCHES
	_tex_filter_mode = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if _is_mobile_perf else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if _is_mobile_perf:
		# 手机采用独立 3D 分辨率上限，文字与图标始终用原生分辨率。
		Engine.max_fps = 60
		Engine.physics_ticks_per_second = 30
		var vp := get_viewport()
		if vp:
			vp.msaa_3d = Viewport.MSAA_DISABLED
			var target_sc := 1.0
			if OS.has_feature("mobile") or (OS.get_name() in ["Android", "iOS"]):
				var scr := DisplayServer.screen_get_size()
				var short_side := maxi(1, mini(scr.x, scr.y))
				target_sc = clampf(1060.0 / float(short_side), 0.70, 1.0)
			vp.scaling_3d_scale = target_sc
			print("PERF_3D_SCALE: %.3f" % target_sc)
	print("PERF_PROFILE: mobile=%s lights=%d shadow_lights=%d" % [str(_is_mobile_perf), _max_torch_lights, _max_shadow_torches])


var _strike_paint:=preload("res://scripts/strike_materials.gd").new()

func _ready() -> void:
	_init_perf_profile()
	_setup_materials()
	_setup_grounding_and_vfx_resources()
	_setup_chalk_mark_resources()
	_load_wall_marks_file()
	_load_torch_states_file()
	_setup_audio_system()
	_setup_environment()
	_setup_containers_and_multimeshes()
	_basin.install(self)
	_setup_torch_pool()
	_setup_hero()
	_setup_camera()
	_setup_move_marker()
	_prewarm_assets_and_shaders()
	_vault = preload("res://scripts/moonvault.gd").new()
	add_child(_vault)
	_vault.setup(self)
	_mantle.install(self)
	_clash.setup(self)
	_relic.setup(self)
	_fury.setup(self)
	_grasp.setup(self)
	_strike_paint.setup(self)


func _setup_materials() -> void:
	var fl_alb := load("res://assets/pbr_kit/textures/floor_pbr_albedo.png") as Texture2D
	var fl_nrm := load("res://assets/pbr_kit/textures/floor_pbr_normal.png") as Texture2D
	var fl_orm := load("res://assets/pbr_kit/textures/floor_pbr_orm.png") as Texture2D
	var wl_alb := load("res://assets/pbr_kit/textures/wall_pbr_albedo.png") as Texture2D
	var wl_nrm := load("res://assets/pbr_kit/textures/wall_pbr_normal.png") as Texture2D
	var wl_orm := load("res://assets/pbr_kit/textures/wall_pbr_orm.png") as Texture2D
	var tr_alb := load("res://assets/pbr_kit/textures/tree_gnarled_albedo.png") as Texture2D

	_mat_floor_los = StandardMaterial3D.new()
	_mat_floor_los.albedo_texture = fl_alb
	_mat_floor_los.albedo_color = Color(0.88, 0.84, 0.78)
	_mat_floor_los.normal_enabled = true
	_mat_floor_los.normal_texture = fl_nrm
	_mat_floor_los.normal_scale = 1.28
	_mat_floor_los.roughness_texture = fl_orm
	_mat_floor_los.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_mat_floor_los.roughness = 0.72
	_mat_floor_los.ao_enabled = not _is_mobile_perf
	if not _is_mobile_perf:
		_mat_floor_los.ao_texture = fl_orm
		_mat_floor_los.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		_mat_floor_los.ao_light_affect = 0.42
	_mat_floor_los.texture_filter = _tex_filter_mode

	# 战争迷雾暗格采用清晰冷蓝灰石调（与视野内暖金火把照明形成强烈冷暖对比，忠实还原原版视野边界！）并关闭法线/AO 省带宽
	_mat_floor_fog = _mat_floor_los.duplicate() as StandardMaterial3D
	_mat_floor_fog.albedo_color = Color(0.28, 0.33, 0.43)
	_mat_floor_fog.roughness = 0.94
	_mat_floor_fog.normal_enabled = false
	_mat_floor_fog.normal_texture = null
	_mat_floor_fog.roughness_texture = null
	_mat_floor_fog.ao_enabled = false

	_mat_wall_los = StandardMaterial3D.new()
	_mat_wall_los.albedo_texture = wl_alb
	_mat_wall_los.albedo_color = Color(0.86, 0.82, 0.76)
	_mat_wall_los.normal_enabled = true
	_mat_wall_los.normal_texture = wl_nrm
	_mat_wall_los.normal_scale = 1.35
	_mat_wall_los.roughness_texture = wl_orm
	_mat_wall_los.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_mat_wall_los.roughness = 0.78
	_mat_wall_los.ao_enabled = not _is_mobile_perf
	if not _is_mobile_perf:
		_mat_wall_los.ao_texture = wl_orm
		_mat_wall_los.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		_mat_wall_los.ao_light_affect = 0.48
	_mat_wall_los.uv1_scale = Vector3(1.0, 1.35, 1.0)
	_mat_wall_los.texture_filter = _tex_filter_mode

	_mat_wall_fog = _mat_wall_los.duplicate() as StandardMaterial3D
	_mat_wall_fog.albedo_color = Color(0.25, 0.30, 0.40)
	_mat_wall_fog.roughness = 0.95
	_mat_wall_fog.normal_enabled = false
	_mat_wall_fog.normal_texture = null
	_mat_wall_fog.roughness_texture = null
	_mat_wall_fog.ao_enabled = false

	# 第一人称专属地牢石窟天花板材质（深暗粗凿石顶，承接壁挂火把向上跳动的火光）
	_mat_ceiling_los = _mat_wall_los.duplicate() as StandardMaterial3D
	_mat_ceiling_los.albedo_color = Color(0.58, 0.54, 0.48)
	_mat_ceiling_los.roughness = 0.88
	_mat_ceiling_los.uv1_scale = Vector3(1.0, 1.0, 1.0)

	_mat_wall_cap = StandardMaterial3D.new()
	_mat_wall_cap.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_wall_cap.albedo_color = Color(0.24, 0.32, 0.39)
	_mat_wall_cap.albedo_texture = fl_alb
	_mat_wall_cap.uv1_scale = Vector3(.47,.47,.47)

	_mat_wall_metal = _mat_wall_los.duplicate() as StandardMaterial3D
	_mat_wall_metal.albedo_color = Color(0.50, 0.54, 0.60)
	_mat_wall_metal.metallic = 0.62
	_mat_wall_metal.roughness = 0.34

	_mat_wall_crystal = StandardMaterial3D.new()
	_mat_wall_crystal.albedo_color = Color(0.46, 0.78, 0.96, 0.58)
	_mat_wall_crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_wall_crystal.roughness = 0.10
	_mat_wall_crystal.metallic = 0.18

	_mat_wall_clear = StandardMaterial3D.new()
	_mat_wall_clear.albedo_color = Color(0.68, 0.82, 0.90, 0.28)
	_mat_wall_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_wall_clear.roughness = 0.08
	_mat_wall_clear.metallic = 0.05

	_mat_tree_pbr = StandardMaterial3D.new()
	_mat_tree_pbr.albedo_texture = tr_alb
	_mat_tree_pbr.albedo_color = Color(0.70, 1.00, 0.88)
	_mat_tree_pbr.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat_tree_pbr.alpha_scissor_threshold = 0.42
	_mat_tree_pbr.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_tree_pbr.roughness = 0.84
	_mat_tree_pbr.texture_filter = _tex_filter_mode

	_mat_water_shader = ShaderMaterial.new()
	_mat_water_shader.shader = load("res://shaders/sapphire_water.gdshader")
	_mat_water_shader.set_shader_parameter("deep_col", Color(0.015, 0.045, 0.115))
	_mat_water_shader.set_shader_parameter("bright_col", Color(0.048, 0.115, 0.225))

	# 浅水与深水明确分色：浅水偏明亮青蓝（可涉水通行），深水偏幽暗藏青（需游泳/飞行）
	_mat_water_shallow = ShaderMaterial.new()
	_mat_water_shallow.shader = load("res://shaders/sapphire_water.gdshader")
	_mat_water_shallow.set_shader_parameter("deep_col", Color(0.085, 0.235, 0.305))
	_mat_water_shallow.set_shader_parameter("bright_col", Color(0.205, 0.445, 0.535))
	_mat_water_shallow.set_shader_parameter("emission_boost", 0.14)

	_mat_lava_mat = ShaderMaterial.new()
	_mat_lava_mat.shader = load("res://shaders/lava_magma.gdshader")

	# 初始化 5 套共享火把材质
	_mat_torch_core = StandardMaterial3D.new()
	_mat_torch_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_torch_core.albedo_color = Color(2.4, 2.05, 1.20)
	_mat_torch_body = StandardMaterial3D.new()
	_mat_torch_body.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_torch_body.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_torch_body.albedo_color = Color(2.2, 0.90, 0.16, 0.92)
	_mat_torch_ember = StandardMaterial3D.new()
	_mat_torch_ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_torch_ember.albedo_color = Color(2.5, 1.15, 0.22)
	_mat_torch_bracket = StandardMaterial3D.new()
	_mat_torch_bracket.vertex_color_use_as_albedo = true
	_mat_torch_bracket.vertex_color_is_srgb = false
	_mat_torch_bracket.albedo_color = Color(0.75, 0.72, 0.70)
	_mat_torch_bracket.metallic = 0.72
	_mat_torch_bracket.roughness = 0.42
	_mat_torch_wood = StandardMaterial3D.new()
	_mat_torch_wood.vertex_color_use_as_albedo = true
	_mat_torch_wood.vertex_color_is_srgb = false
	_mat_torch_wood.albedo_color = Color(0.82, 0.72, 0.60)
	_mat_torch_wood.metallic = 0.08
	_mat_torch_wood.roughness = 0.78

	# 构建 9 套怪物常居与全分支生态 PBR 材质池（0 复用默认石砖，1..8 对应山洞/苔藓/兽人/古墓/宝库/冰窟/炼狱/佐特）
	_biome_floor_los = [_mat_floor_los]
	_biome_floor_fog = [_mat_floor_fog]
	_biome_wall_los = [_mat_wall_los]
	_biome_wall_fog = [_mat_wall_fog]
	_biome_ceil_los = [_mat_ceiling_los]
	var bspecs := [
		["cave", Color(0.76, 0.79, 0.84), Color(0.74, 0.77, 0.82), 0.80, 0.82, 1.45, 1.30],
		["moss", Color(0.78, 0.86, 0.76), Color(0.76, 0.84, 0.74), 0.80, 0.84, 1.40, 1.25],
		["orc", Color(0.84, 0.78, 0.72), Color(0.82, 0.76, 0.70), 0.78, 0.82, 1.38, 1.20],
		["crypt", Color(0.74, 0.80, 0.88), Color(0.74, 0.80, 0.88), 0.76, 0.80, 1.40, 1.20],
		["vault", Color(0.88, 0.84, 0.74), Color(0.86, 0.82, 0.72), 0.66, 0.72, 1.30, 1.18],
		["ice", Color(0.76, 0.90, 0.98), Color(0.74, 0.88, 0.96), 0.34, 0.38, 1.35, 1.15],
		["hell", Color(0.80, 0.70, 0.68), Color(0.82, 0.72, 0.68), 0.76, 0.80, 1.48, 1.32],
		["zot", Color(0.82, 0.76, 0.92), Color(0.80, 0.74, 0.90), 0.70, 0.76, 1.36, 1.22],
	]
	for bs in bspecs:
		var bk: String = bs[0]
		var wt: Color = bs[1]
		var ft: Color = bs[2]
		var wr: float = bs[3]
		var fr: float = bs[4]
		var wn: float = bs[5]
		var fn: float = bs[6]
		var base_p := "res://assets/pbr_kit/textures/biomes/%s" % bk
		var fl := BiomeKit.make_pbr_mat(base_p + "_floor_albedo.png", base_p + "_floor_normal.png", base_p + "_floor_orm.png", ft, fr, fn, Vector3(1.0, 1.0, 1.0), _is_mobile_perf, _tex_filter_mode, false)
		var ff := BiomeKit.make_pbr_mat(base_p + "_floor_albedo.png", "", "", ft, 0.96, 0.0, Vector3(1.0, 1.0, 1.0), _is_mobile_perf, _tex_filter_mode, true)
		var wl := BiomeKit.make_pbr_mat(base_p + "_wall_albedo.png", base_p + "_wall_normal.png", base_p + "_wall_orm.png", wt, wr, wn, Vector3(1.0, 1.25, 1.0), _is_mobile_perf, _tex_filter_mode, false)
		var wf := BiomeKit.make_pbr_mat(base_p + "_wall_albedo.png", "", "", wt, 0.96, 0.0, Vector3(1.0, 1.25, 1.0), _is_mobile_perf, _tex_filter_mode, true)
		var cl := wl.duplicate() as StandardMaterial3D
		cl.albedo_color = Color(wt.r * 0.62, wt.g * 0.62, wt.b * 0.65)
		cl.roughness = 0.90
		cl.uv1_scale = Vector3(1.0, 1.0, 1.0)
		_biome_floor_los.append(fl)
		_biome_floor_fog.append(ff)
		_biome_wall_los.append(wl)
		_biome_wall_fog.append(wf)
		_biome_ceil_los.append(cl)


func _setup_grounding_and_vfx_resources() -> void:
	# 1. 高斯柔和接触影贴图
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var dx := (float(x) + 0.5 - 32.0) / 32.0
			var dy := (float(y) + 0.5 - 32.0) / 32.0
			var r2 := dx * dx + dy * dy
			var a := clampf(exp(-r2 * 4.2) * (1.0 - smoothstep(0.65, 1.0, sqrt(r2))), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	_tex_contact_shadow = ImageTexture.create_from_image(img)

	# 2. 湿靴底水渍印贴图
	var bimg := Image.create(32, 48, false, Image.FORMAT_RGBA8)
	for y in range(48):
		for x in range(32):
			var nx := (float(x) + 0.5 - 16.0) / 11.0
			var ny_sole := (float(y) + 0.5 - 16.0) / 11.5
			var ny_heel := (float(y) + 0.5 - 36.0) / 7.0
			var d_sole := sqrt(nx * nx + ny_sole * ny_sole)
			var d_heel := sqrt((nx * 1.15) * (nx * 1.15) + ny_heel * ny_heel)
			var a := maxf(1.0 - smoothstep(0.62, 1.0, d_sole), 1.0 - smoothstep(0.60, 1.0, d_heel))
			bimg.set_pixel(x, y, Color(0.02, 0.02, 0.025, clampf(a * 0.72, 0.0, 0.72)))
	_tex_bootprint = ImageTexture.create_from_image(bimg)

	# 3. 真实不规则血迹/酸液斑贴图（用于尸体下方与重击落地血滴）
	var simg := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var dx := (float(x) + 0.5 - 32.0) / 30.0
			var dy := (float(y) + 0.5 - 32.0) / 30.0
			var ang := atan2(dy, dx)
			var rad := sqrt(dx * dx + dy * dy)
			var edge := 0.62 + 0.16 * sin(ang * 3.0 + 0.7) + 0.11 * cos(ang * 5.0 - 1.2) + 0.07 * sin(ang * 8.0)
			var a := (1.0 - smoothstep(edge - 0.16, edge + 0.05, rad)) * 0.85
			simg.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 0.85)))
	_tex_blood_stain = ImageTexture.create_from_image(simg)

	# 4. 正版 CC0 电影粒子贴图（RPicster alpha 纹理）
	_tex_vfx_streak = load("res://assets/vfx/rpicster/effect_2.png") as Texture2D
	_tex_vfx_star = load("res://assets/vfx/rpicster/spotlight_5.png") as Texture2D
	_tex_vfx_burst = load("res://assets/vfx/rpicster/effect_4.png") as Texture2D
	_tex_vfx_vortex = load("res://assets/vfx/rpicster/effect_3.png") as Texture2D
	_tex_vfx_orb = load("res://assets/vfx/rpicster/spotlight_7.png") as Texture2D

	# 5. 构建真 3D 弯曲月牙挥砍丝带网格（28 段立体弧形刃迹，彻底告别简陋平面方块）
	_mesh_crescent_slash = _build_crescent_slash_mesh(0.46, 1.32, 28, deg_to_rad(148.0))


	# 细针状熔铁火花软边缘贴图（两端尖细收束、中央白炽核，第一人称贴脸看也绝不变成白纸条！）
	var sp_img := Image.create(16, 48, false, Image.FORMAT_RGBA8)
	for y in range(48):
		var ny := (float(y) + 0.5 - 24.0) / 24.0
		var len_env := clampf(1.0 - absf(ny), 0.0, 1.0)
		var width_taper := pow(len_env, 0.65)
		for x in range(16):
			var nx := (float(x) + 0.5 - 8.0) / 8.0
			var rad := absf(nx) / maxf(0.08, width_taper)
			var core := exp(-rad * rad * 3.8) * pow(len_env, 0.85)
			sp_img.set_pixel(x, y, Color(1.0, 0.96, 0.85, clampf(core, 0.0, 1.0)))
	_tex_spark_needle = ImageTexture.create_from_image(sp_img)

	_mesh_blood_drop = SphereMesh.new()
	_mesh_blood_drop.radius = 0.017
	_mesh_blood_drop.height = 0.038
	_mesh_blood_drop.radial_segments = 6
	_mesh_blood_drop.rings = 4


func _build_crescent_slash_mesh(r_in: float, r_out: float, segs: int, arc_rad: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_arc := arc_rad * 0.5
	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := lerpf(-half_arc, half_arc, u0)
		var a1 := lerpf(-half_arc, half_arc, u1)
		# 两端自然收窄成锋利月牙刃尖，中段最宽且略带弧形立面仰角
		var w0 := sin(u0 * PI)
		var w1 := sin(u1 * PI)
		var ro0 := lerpf(r_in + 0.08, r_out, pow(w0, 0.55))
		var ro1 := lerpf(r_in + 0.08, r_out, pow(w1, 0.55))
		var y0 := sin(a0 * 1.1) * 0.14
		var y1 := sin(a1 * 1.1) * 0.14

		var p_in0 := Vector3(sin(a0) * r_in, y0 * 0.5, cos(a0) * r_in)
		var p_out0 := Vector3(sin(a0) * ro0, y0, cos(a0) * ro0)
		var p_in1 := Vector3(sin(a1) * r_in, y1 * 0.5, cos(a1) * r_in)
		var p_out1 := Vector3(sin(a1) * ro1, y1, cos(a1) * ro1)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_in0)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p_out0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_out1)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p_in0)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p_out1)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p_in1)
	st.generate_normals()
	return st.commit()


func _setup_audio_system() -> void:
	_soundscape.setup(self)
	var fire_stream:=_soundscape.loop("flame_loop")
	for i in 2:
		var p3:=AudioStreamPlayer3D.new()
		p3.name="TorchFire3D_%d"%i
		p3.stream=fire_stream
		p3.bus=_soundscape.AMBIENT
		p3.volume_db=-17.8
		p3.unit_size=2.35
		p3.max_distance=12.
		p3.attenuation_model=AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.attenuation_filter_cutoff_hz=9220.
		p3.max_db=-10.
		add_child(p3)
		_sfx_torch_3d.append(p3)
	for key:String in _soundscape.SOLES:
		var bank:Array[AudioStream]=[]
		for i in _soundscape.SOLES[key]:bank.append(_soundscape.clip(key+str(i)))
		_soles[key]=bank
	_seal_note=_soundscape.clip("seal")
	for i in 2:_aud_door.append(_soundscape.clip("door"+str(i)))
	for i in 3:_aud_swing.append(_soundscape.clip("swing"+str(i)))
	_aud_hit_sword=_soundscape.clip("blade")
	_aud_hit_heavy=_soundscape.clip("heavy")
	_aud_hit_chop=_soundscape.clip("axe")
	_aud_hit_beast=_soundscape.clip("beast")
	_aud_block_metal=_soundscape.clip("block")
	_aud_block_chain=_soundscape.clip("guard")
	_aud_spell_cast=_soundscape.clip("surge")
	_aud_spell_hit=_soundscape.clip("spark")
	_aud_mon_ogre=_soundscape.clip("brute")
	_aud_mon_slime=_soundscape.clip("ooze")
	_aud_mon_bite=_soundscape.clip("bite")
	_aud_pickup_coin=_soundscape.clip("coins")
	_aud_pickup_potion=_soundscape.clip("drink")
	_aud_pickup_armor=_soundscape.clip("gear")
	_aud_pickup_scroll=_soundscape.clip("paper")
	_aud_ui_click=_soundscape.clip("tap")


func _play_sfx(stream:AudioStream,vol_db:float=-4.,pitch:float=1.)->void:
	_soundscape.voice(stream,vol_db,pitch)


func play_pickup_sfx(item_cls: int) -> void:
	match item_cls:
		13: _play_sfx(_aud_pickup_coin, -6.5, randf_range(0.95, 1.06))
		7: _play_sfx(_aud_pickup_potion, -6.9, randf_range(0.94, 1.06))
		5, 8: _play_sfx(_aud_pickup_scroll, -6.1, randf_range(0.95, 1.05))
		0, 2, 6: _play_sfx(_aud_pickup_armor, -6.3, randf_range(0.94, 1.05))
		_: _play_sfx(_aud_pickup_coin, -6.0, randf_range(0.92, 1.05))


func play_ui_click() -> void:
	_play_sfx(_aud_ui_click, -13.3, randf_range(0.96, 1.04))


func _make_contact_shadow_quad(w: float, l: float, alpha: float, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w, l)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _tex_contact_shadow
	mat.albedo_color = Color(0.0, 0.0, 0.0, alpha)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_blood_stain_quad(sz: float, col: Color, parent: Node3D, pos: Vector3) -> Dictionary:
	# Persistent pools are owned by their corpse. Only loose spatters recycle.
	var mi:=_strike_paint.take("stain",null if parent==_vfx_root else parent)
	var pm:=mi.mesh as PlaneMesh
	pm.size=Vector2(sz,sz)
	var mat:=mi.material_override as StandardMaterial3D
	mat.albedo_color=col
	mi.position = pos
	mi.rotation.y = randf() * TAU
	return {"node": mi, "mat": mat, "t": 0.0, "max_a": col.a}


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for ch in node.get_children():
		var sk := _find_skeleton(ch)
		if sk != null:
			return sk
	return null


func _setup_environment() -> void:
	# 冷色拱顶漫反射配合移动端有限半径火把和实时阴影。
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("101d2e")

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a3bbda")
	env.ambient_light_energy = .38 if _is_mobile_perf else .32

	if _is_mobile_perf:
		# 手机端关闭天空反射探针与全屏 RGBA16F HDR Bloom，显存带宽直降大半且更契合纯火把地牢暗黑感
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
		env.tonemap_exposure = .99
		env.adjustment_enabled = false
		env.glow_enabled = false
	else:
		var sky := Sky.new()
		var psky := ProceduralSkyMaterial.new()
		psky.sky_top_color = Color(0.14, 0.095, 0.06)
		psky.sky_horizon_color = Color(0.32, 0.21, 0.12)
		psky.ground_bottom_color = Color(0.06, 0.045, 0.03)
		psky.ground_horizon_color = Color(0.18, 0.12, 0.07)
		psky.sky_energy_multiplier = 0.34
		sky.sky_material = psky
		env.sky = sky
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.tonemap_exposure = 1.04
		env.tonemap_white = 3.0
		env.adjustment_enabled = true
		env.adjustment_saturation = 0.86
		env.adjustment_contrast = 1.04
		env.glow_enabled = true
		env.glow_intensity = 0.34
		env.glow_bloom = 0.09
		env.glow_hdr_threshold = 1.22

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color("223955")
	env.fog_light_energy = .62
	env.fog_density = 0.012
	we.environment = env
	_world_env = env
	add_child(we)


func _extract_named_mesh(glb_path: String, want_name: String) -> Mesh:
	var ps := load(glb_path) as PackedScene
	if ps == null:
		return null
	var inst := ps.instantiate()
	var found := _find_mesh_recursive(inst, want_name)
	inst.free()
	return found


func _find_mesh_recursive(node: Node, want_name: String = "") -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		if want_name == "" or node.name == want_name:
			return (node as MeshInstance3D).mesh
	for ch in node.get_children():
		var m := _find_mesh_recursive(ch, want_name)
		if m != null:
			return m
	return null


func _setup_containers_and_multimeshes() -> void:
	_env_root = Node3D.new()
	_env_root.name = "DungeonEnv"
	add_child(_env_root)

	_props_root = Node3D.new()
	_props_root.name = "DungeonProps"
	add_child(_props_root)

	_torches_root = Node3D.new()
	_torches_root.name = "DungeonWallTorches"
	add_child(_torches_root)

	_actors_root = Node3D.new()
	_actors_root.name = "DungeonActors"
	add_child(_actors_root)

	_vfx_root = Node3D.new()
	_vfx_root.name = "DungeonVfx"
	add_child(_vfx_root)

	if _is_mobile_perf:
		# 手机端改用 2 三角形平面 + 法线/粗糙度贴图替代 2,992 面高模雕刻石板（顶点开销暴降 1,496 倍！）
		var mob_fl := PlaneMesh.new()
		mob_fl.size = Vector2(TILE * 2.0 + 0.01, TILE * 2.0 + 0.01)
		_mesh_floor_slab = mob_fl
		_mesh_floor_mortar = null
		_mesh_floor_puddle = null
	else:
		_mesh_floor_slab = _extract_named_mesh("res://assets/pbr_kit/env/floor_3d_slab_2x2.glb", "Sculpted3DSlabs")
		_mesh_floor_mortar = _extract_named_mesh("res://assets/pbr_kit/env/floor_3d_slab_2x2.glb", "RecessedMortarBed")
		_mesh_floor_puddle = _extract_named_mesh("res://assets/pbr_kit/env/floor_3d_slab_2x2.glb", "WetPuddle_0")
		if _mesh_floor_slab == null:
			var fallback := BoxMesh.new()
			fallback.size = Vector3(3.6, 0.14, 3.6)
			_mesh_floor_slab = fallback

	var mat_mortar := StandardMaterial3D.new()
	mat_mortar.albedo_color = Color(0.08, 0.075, 0.07)
	mat_mortar.roughness = 0.96

	var mat_puddle := StandardMaterial3D.new()
	mat_puddle.albedo_color = Color(0.09, 0.10, 0.12, 0.52)
	mat_puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_puddle.roughness = 0.10
	mat_puddle.metallic = 0.22

	_mesh_wall_box = BoxMesh.new()
	_mesh_wall_box.size = Vector3(TILE + 0.016, WALL_H_3P, TILE + 0.016)

	_mesh_wall_cap = BoxMesh.new()
	_mesh_wall_cap.size = Vector3(TILE + 0.035, 0.10, TILE + 0.035)

	_mesh_wall_cut = BoxMesh.new()
	_mesh_wall_cut.size = Vector3(TILE + 0.016, 0.36, TILE + 0.016)

	_mesh_quad_tile = PlaneMesh.new()
	_mesh_quad_tile.size = Vector2(TILE, TILE)

	_mm_floor_los = _make_mm("FloorLOS", _mesh_floor_slab, _mat_floor_los, false)
	_mm_floor_fog = _make_mm("FloorFOG", _mesh_floor_slab, _mat_floor_fog, false)
	_mm_mortar = _make_mm("FloorMortar", _mesh_floor_mortar if _mesh_floor_mortar else _mesh_quad_tile, mat_mortar, false)
	_mm_mortar.visible = not _is_mobile_perf
	_mm_puddle = _make_mm("FloorPuddle", _mesh_floor_puddle if _mesh_floor_puddle else _mesh_quad_tile, mat_puddle, false)
	_mm_puddle.visible = not _is_mobile_perf
	_mm_ceiling = _make_mm("DungeonCeilingFP", _mesh_quad_tile, _mat_ceiling_los, false)
	_mm_ceiling.visible = false
	_mm_wall_body_los = _make_mm("WallLOS", _mesh_wall_box, _mat_wall_los, true)
	_mm_wall_body_fog = _make_mm("WallFOG", _mesh_wall_box, _mat_wall_fog, false)
	_mm_wall_cap_all = _make_mm("WallCaps", _mesh_wall_cap, _mat_wall_cap, false)
	_mm_wall_cut_los = _make_mm("WallCutLOS", _mesh_wall_cut, _mat_wall_los, not _is_mobile_perf)
	_mm_wall_cut_cap = _make_mm("WallCutCaps", _mesh_wall_cap, _mat_wall_cap, false)
	_mm_wall_metal = _make_mm("WallMetal", _mesh_wall_box, _mat_wall_metal, true)
	_mm_wall_crystal = _make_mm("WallCrystal", _mesh_wall_box, _mat_wall_crystal, false)
	_mm_wall_clear = _make_mm("WallClear", _mesh_wall_box, _mat_wall_clear, false)
	_mm_water = _make_mm("WaterTiles", _mesh_quad_tile, _mat_water_shader, false)
	_mm_water_shallow = _make_mm("WaterShallowTiles", _mesh_quad_tile, _mat_water_shallow, false)
	_mm_lava = _make_mm("LavaTiles", _mesh_quad_tile, _mat_lava_mat, false)

	# 生态 0..8 合批 MultiMesh（0 复用原节点）
	_mm_b_floor_los = [_mm_floor_los]
	_mm_b_floor_fog = [_mm_floor_fog]
	_mm_b_wall_los = [_mm_wall_body_los]
	_mm_b_wall_fog = [_mm_wall_body_fog]
	_mm_b_ceil = [_mm_ceiling]
	var flat_fl := PlaneMesh.new()
	flat_fl.size = Vector2(TILE + 0.01, TILE + 0.01)
	for bi in range(1, BiomeKit.BIOME_COUNT):
		var bk := BiomeKit.BIOME_KEYS[bi]
		_mm_b_floor_los.append(_make_mm("FloorLOS_" + bk, flat_fl, _biome_floor_los[bi], false))
		_mm_b_floor_fog.append(_make_mm("FloorFOG_" + bk, flat_fl, _biome_floor_fog[bi], false))
		_mm_b_wall_los.append(_make_mm("WallLOS_" + bk, _mesh_wall_box, _biome_wall_los[bi], true))
		_mm_b_wall_fog.append(_make_mm("WallFOG_" + bk, _mesh_wall_box, _biome_wall_fog[bi], false))
		var cm := _make_mm("Ceil_" + bk, _mesh_quad_tile, _biome_ceil_los[bi], false)
		cm.visible = false
		_mm_b_ceil.append(cm)

	# 生态专属低面数 3D 特征装饰（启用三平面 PBR 贴图，与墙面写实质感完全融合！）
	var mat_rock := _biome_wall_los[BiomeKit.BIOME_CAVE].duplicate() as StandardMaterial3D
	mat_rock.uv1_triplanar = true
	mat_rock.uv1_scale = Vector3(0.65, 0.65, 0.65)
	mat_rock.albedo_color = Color(0.70, 0.73, 0.78)
	var mat_timber := _biome_wall_los[BiomeKit.BIOME_ORC].duplicate() as StandardMaterial3D
	mat_timber.uv1_triplanar = true
	mat_timber.uv1_scale = Vector3(0.8, 0.8, 0.8)
	mat_timber.albedo_color = Color(0.78, 0.70, 0.62)
	var mat_pillar := _biome_wall_los[BiomeKit.BIOME_CRYPT].duplicate() as StandardMaterial3D
	mat_pillar.uv1_triplanar = true
	mat_pillar.uv1_scale = Vector3(0.7, 0.7, 0.7)
	mat_pillar.albedo_color = Color(0.74, 0.80, 0.88)
	if _is_mobile_perf:
		# 手机端墙角小装饰保留三平面写实反照率贴图，关闭法线/粗糙度可把三平面纹理采样从 9 次降到 3 次！
		for dm_mat in [mat_rock, mat_timber, mat_pillar]:
			dm_mat.normal_enabled = false
			dm_mat.normal_texture = null
			dm_mat.roughness_texture = null
	var mat_mush := StandardMaterial3D.new()
	mat_mush.vertex_color_use_as_albedo = true
	mat_mush.roughness = 0.84
	_mm_deco_stalactite = _make_mm("DecoStalactite", BiomeKit.build_stalactite_mesh(), mat_rock, false)
	_mm_deco_stalactite.visible = false
	_mm_deco_rock = _make_mm("DecoRockOutcrop", BiomeKit.build_rock_outcrop_mesh(), mat_rock, false)
	_mm_deco_mushroom = _make_mm("DecoMushrooms", BiomeKit.build_mushroom_cluster_mesh(), mat_mush, false)
	_mm_deco_timber = _make_mm("DecoTimberPost", BiomeKit.build_timber_post_mesh(WALL_H_3P), mat_timber, false)
	_mm_deco_pillar = _make_mm("DecoCryptPillar", BiomeKit.build_crypt_pillar_mesh(WALL_H_3P), mat_pillar, false)

	_corpses_root = Node3D.new()
	_corpses_root.name = "DungeonCorpses"
	add_child(_corpses_root)

	# 选中怪物脚下锁敌光环（金色微亮细环，清晰指示当前攻击目标）
	_target_ring = MeshInstance3D.new()
	_target_ring.name = "SelectedTargetRing"
	var trm := Regalia.marker(true)
	_target_ring.mesh = trm
	_target_ring.scale = Vector3(1.0, 0.08, 1.0)
	var trmat := StandardMaterial3D.new()
	trmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	trmat.albedo_color = Color(1.0, 0.38, 0.13, 0.93)
	trmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_target_ring.material_override = trmat
	_target_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_ring.extra_cull_margin = 2.0
	_target_ring.visible = false
	# 墙后透视细环：第三人称斜俯/特写时即便目标暂时被 1.88m 墙体遮挡，也能一眼看清脚下锁敌位置（绝不让墙消失）
	var tr_xray := MeshInstance3D.new()
	tr_xray.name = "SelectedTargetRingXRay"
	tr_xray.mesh = trm
	var xmat := StandardMaterial3D.new()
	xmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	xmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	xmat.albedo_color = Color(1.0, 0.87, 0.36, 0.58)
	xmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	xmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	xmat.no_depth_test = true
	xmat.render_priority = 3
	tr_xray.material_override = xmat
	tr_xray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tr_xray.extra_cull_margin = 2.0
	_target_ring.add_child(tr_xray)
	_vfx_root.add_child(_target_ring)

	# 共用刻度环，保留原来的威胁颜色、可见性和定位规则。
	_mesh_top_ring = Regalia.marker(false)
	_mat_top_ring_hostile = StandardMaterial3D.new()
	_mat_top_ring_hostile.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_top_ring_hostile.albedo_color = Color(1.0, 0.28, 0.20, 0.88)
	_mat_top_ring_hostile.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_top_ring_hostile.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_top_ring_sleep = StandardMaterial3D.new()
	_mat_top_ring_sleep.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_top_ring_sleep.albedo_color = Color(1.0, 0.72, 0.24, 0.78)
	_mat_top_ring_sleep.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_top_ring_sleep.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_top_ring_friendly = StandardMaterial3D.new()
	_mat_top_ring_friendly.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_top_ring_friendly.albedo_color = Color(0.32, 0.92, 0.54, 0.84)
	_mat_top_ring_friendly.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_top_ring_friendly.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_top_ring_neutral = _make_unshaded_ring_mat(Color(0.46, 0.78, 1.0, 0.74))
	_mat_top_ring_trivial = _make_unshaded_ring_mat(Color(.962,.667,.421,.817))
	_mat_top_ring_easy = _make_unshaded_ring_mat(Color(1.0, 0.86, 0.70, 0.76))
	_mat_top_ring_tough = _make_unshaded_ring_mat(Color(1.0, 0.64, 0.14, 0.90))
	_mat_top_ring_nasty = _make_unshaded_ring_mat(Color(1.0, 0.14, 0.12, 0.98))
	_mat_top_ring_crown = _make_unshaded_ring_mat(Color(1.0, 0.84, 0.24, 0.96))
	_mesh_crown_gem = BoxMesh.new()
	_mesh_crown_gem.size = Vector3(0.11, 0.14, 0.11)
	_mat_crown_gem = StandardMaterial3D.new()
	_mat_crown_gem.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_crown_gem.albedo_color = Color(1.0, 0.84, 0.24, 0.96)
	_mesh_cloud_quad = QuadMesh.new()
	_mesh_cloud_quad.size = Vector2(1.52, 1.52)

	# 按需战术单格微网线（使用单个 ImmediateMesh，仅在战斗/顶视/常开时绘制主角周边 5 格极淡网格与当前逻辑格框）
	_tactical_grid_mesh = ImmediateMesh.new()
	_tactical_grid_mi = MeshInstance3D.new()
	_tactical_grid_mi.name = "TacticalMicroGrid"
	_tactical_grid_mi.mesh = _tactical_grid_mesh
	var tgmat := StandardMaterial3D.new()
	tgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tgmat.vertex_color_use_as_albedo = true
	tgmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tgmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	tgmat.render_priority = 1
	_tactical_grid_mi.material_override = tgmat
	_tactical_grid_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tactical_grid_mi.extra_cull_margin = 16.0
	_tactical_grid_mi.visible = false
	_vfx_root.add_child(_tactical_grid_mi)
	var hrmat := StandardMaterial3D.new()
	hrmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hrmat.albedo_color = Color(1.0, 0.88, 0.40, 0.92)
	hrmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hrmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_hero_top_ring = MeshInstance3D.new()
	_hero_top_ring.name = "HeroTopDownRing"
	for marker in [_mat_top_ring_trivial, _mat_top_ring_easy, _mat_top_ring_tough, _mat_top_ring_nasty, _mat_top_ring_neutral, _mat_top_ring_friendly, _mat_top_ring_sleep, _mat_top_ring_crown, _mat_top_ring_hostile, hrmat]:
		marker.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hero_top_ring.mesh = _mesh_top_ring
	_hero_top_ring.material_override = hrmat
	_hero_top_ring.scale = Vector3(1.12, 0.08, 1.12)
	_hero_top_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hero_top_ring.visible = false
	_vfx_root.add_child(_hero_top_ring)


func _make_mm(nm: String, mesh: Mesh, mat: Material, cast_shadow: bool) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 0
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.custom_aabb = AABB(Vector3(-260.0, -20.0, -260.0), Vector3(520.0, 60.0, 520.0))
	mmi.extra_cull_margin = 4.0
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_env_root.add_child(mmi)
	return mmi


func _setup_torch_pool() -> void:
	for i in range(_max_torch_lights):
		var omni := OmniLight3D.new()
		omni.light_color = Color("ff9950")
		var is_sh := (i < _max_shadow_torches)
		if _is_mobile_perf:
			omni.light_energy = 5.4 if is_sh else 3.9
			omni.omni_range = 6.45 if is_sh else 5.8
			omni.omni_shadow_mode = OmniLight3D.SHADOW_CUBE # GLES3 仅支持 CubeMap；仅保留 1 盏（24 面→6 面）+ 1024 图集 + 固定坐标不抖动
			omni.shadow_blur = 1.0
		else:
			omni.light_energy = 4.6 if is_sh else 3.5
			omni.omni_range = 6.75 if is_sh else 6.0
			omni.shadow_blur = 2.6
		omni.omni_attenuation = 1.32
		omni.shadow_enabled = is_sh
		omni.shadow_opacity = 0.72
		omni.shadow_bias = 0.045 if _is_mobile_perf else 0.035
		omni.shadow_normal_bias = 0.50 if _is_mobile_perf else 0.45
		omni.visible = false
		add_child(omni)

		var cp := CPUParticles3D.new()
		cp.amount = 4 if _is_mobile_perf else 10
		cp.lifetime = 1.05
		cp.randomness = 0.50
		cp.emitting = false
		cp.direction = Vector3(0.0, 1.0, 0.0)
		cp.spread = 22.0
		cp.initial_velocity_min = 0.32
		cp.initial_velocity_max = 0.68
		cp.gravity = Vector3(0.0, 0.16, 0.0)
		cp.scale_amount_min = 0.65
		cp.scale_amount_max = 1.15
		var qm := QuadMesh.new()
		qm.size = Vector2(0.032, 0.032)
		var emat := ShaderMaterial.new()
		emat.shader = preload("res://shaders/vault_ember.gdshader")
		emat.set_shader_parameter("shade", Color(1.0, 0.70, 0.24, 0.92))
		qm.material = emat
		cp.mesh = qm
		add_child(cp)

		_torch_pool.append({"light": omni, "sparks": cp, "phase": i * 1.9 + 0.4, "original_range": omni.omni_range})

	# 兵器碰撞火花瞬态点光源（打击瞬间 130ms 照亮周遭石墙与盔甲）
	_impact_flash_light = OmniLight3D.new()
	_impact_flash_light.light_color = Color(1.0, 0.82, 0.45)
	_impact_flash_light.light_energy = 0.0
	_impact_flash_light.omni_range = 6.5
	_impact_flash_light.omni_attenuation = 1.4
	_impact_flash_light.shadow_enabled = false
	_impact_flash_light.visible = false
	add_child(_impact_flash_light)


func _setup_hero() -> void:
	_hero_root = Node3D.new()
	_hero_root.name = "HeroUnit"
	_actors_root.add_child(_hero_root)

	set_hero_species("Mountain Dwarf", "山地矮人")
	_setup_axe_blade_trail()

	_hero_body_shadow = _make_contact_shadow_quad(1.33, 1.13, 0.65, _hero_root)
	_hero_body_shadow.position = Vector3(0.0, 0.014, 0.0)
	_hero_lf_shadow = _make_contact_shadow_quad(0.34, 0.46, 0.78, _vfx_root)
	_hero_rf_shadow = _make_contact_shadow_quad(0.34, 0.46, 0.78, _vfx_root)


func _hide_baked_hero_gear(node: Node, skip_names: Array[String]) -> void:
	if node == null:
		return
	var nm := str(node.name)
	var low := nm.to_lower()
	if skip_names.has(nm):
		# 保留挂点容器本身，仅隐藏其自带原始子武器/盾牌网格
		for ch in node.get_children():
			if ch is Node3D:
				(ch as Node3D).visible = false
		return
	if node is Node3D and (low.begins_with("attach-held-") or low == "attach-righthand-mesh" or low in ["stone-headed-maul", "maul", "tower-shield", "tower-shield-body", "arming-sword-body", "shield", "wand-body", "crystal", "bow-body", "cleaver-body"]):
		(node as Node3D).visible = false
		return
	for ch in node.get_children():
		_hide_baked_hero_gear(ch, skip_names)


func _collect_fp_head_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node == null:
		return
	if _human_archer and node.name in [&"garment-helmet",&"garment-cape"] and node is MeshInstance3D:
		node.hide()
		return
	if node is MeshInstance3D and HeroWeaponCatalog.is_fp_head_mesh(str(node.name)):
		out.append(node as MeshInstance3D)
	for ch in node.get_children():
		_collect_fp_head_meshes(ch, out)


var _human_archer:=false

func set_hero_species(species_en: String, species_zh: String = "", archer:=false) -> void:
	if _hero_root == null or not is_instance_valid(_hero_root):
		return
	var spec := HeroWeaponCatalog.pick_hero_spec(species_en, species_zh)
	var key := str(spec.get("key", "dwarf"))
	var new_archer:=key=="human" and archer
	var changed:=new_archer!=_human_archer
	_human_archer=new_archer
	if not changed and key == _hero_species_key and _hero_model != null and is_instance_valid(_hero_model):
		return
	if not ResourceLoader.exists(str(spec.get("path", ""))):
		spec = HeroWeaponCatalog.pick_hero_spec("Mountain Dwarf", "山地矮人")
		key = "dwarf"
		if key == _hero_species_key and _hero_model != null and is_instance_valid(_hero_model):
			return
	_hero_species_key = key
	_hero_spec = spec
	_rebuild_hero_rig(spec)


func _rebuild_hero_rig(spec: Dictionary) -> void:
	_wardrobe.detach()
	_form=null
	_pose=null
	if _hero_arm_ik != null and is_instance_valid(_hero_arm_ik):
		if _hero_arm_ik.post_ik_tick.is_connected(_on_post_ik_tick):
			_hero_arm_ik.post_ik_tick.disconnect(_on_post_ik_tick)
	_hero_arm_ik = null
	_hero_axe_node = null
	_hero_weapon_holder = null
	_hero_chalk_node = null
	_hero_shield_node = null
	_hero_native_shield = null
	_hero_back_shield = null
	_hero_back_shield_attach = null
	_arrow_case=null
	_hero_rhand_mount = null
	_hero_lhand_mount = null
	_hero_torch_node = null
	_hero_torch_flames.clear()
	_hero_torch_tip = null
	_hero_rhand_idx = -1
	_hero_axe_in_hand_ok = false
	if _hero_model != null and is_instance_valid(_hero_model):
		var old_m := _hero_model
		_hero_model = null
		if old_m.get_parent() == _hero_root:
			_hero_root.remove_child(old_m)
		old_m.queue_free()

	var is_dwarf := (_hero_species_key == "dwarf")
	var scl := float(spec.get("scale", HERO_SCALE))
	var y_off := float(spec.get("y_off", -0.012))
	var tint: Color = spec.get("tint", Color.WHITE)
	var hand_scl := float(spec.get("hand_scale", 1.0))

	_hero_model = _spawn_glb(str(spec["path"]), Vector3(0.0, y_off, 0.0), 0.0, Vector3(scl, scl, scl), _hero_root)
	if not _wardrobe.ready_for(_hero_species_key):_apply_char_materials(_hero_model, tint)
	_hero_anim = _find_anim_player(_hero_model)
	_configure_char_anims(_hero_anim)
	_play_anim(_hero_anim, ["Idle", "idle"], 1.0, 0.0)

	# 隐藏所有自带占位武器/盾牌网格（矮人保留原生挂点容器以维持 v1-v12 零误差握持基准）
	var keep_nodes: Array[String] = []
	if is_dwarf:
		keep_nodes.append("attach-held-stone-headed-maul")
		keep_nodes.append("attach-held-tower-shield")
	_hide_baked_hero_gear(_hero_model, keep_nodes)

	_hero_head_meshes.clear()
	_collect_fp_head_meshes(_hero_model, _hero_head_meshes)
	var now_fp := is_first_person()
	for hm_mesh in _hero_head_meshes:
		hm_mesh.visible = not now_fp

	_hero_skel = _find_skeleton(_hero_model)
	if is_dwarf and not _wardrobe.ready_for(_hero_species_key):
		var maul_att := _find_node_by_name(_hero_model, "attach-held-stone-headed-maul")
		if maul_att is Node3D:
			_hero_rhand_mount = maul_att as Node3D
		var sh_att := _find_node_by_name(_hero_model, "attach-held-tower-shield")
		if sh_att is Node3D:
			_hero_lhand_mount = sh_att as Node3D
		var old_sh := _find_node_by_name(_hero_model, "tower-shield")
		if old_sh is Node3D:
			_hero_native_shield = old_sh as Node3D
			_hero_native_shield.visible = false

	if _hero_skel != null:
		if _hero_rhand_mount == null:
			var ri := _hero_skel.find_bone("RightHand")
			if ri >= 0:
				var rba := BoneAttachment3D.new()
				rba.name = "HaokeRightHandAttach"
				rba.bone_idx = ri
				_hero_skel.add_child(rba)
				var rg := Node3D.new()
				rg.name = "HaokeRightHandGrip"
				rg.position = HeroWeaponCatalog.DEFAULT_RHAND_POS
				rg.quaternion = HeroWeaponCatalog.DEFAULT_RHAND_ROT
				rba.add_child(rg)
				_hero_rhand_mount = rg
		if _hero_lhand_mount == null:
			var li := _hero_skel.find_bone("LeftHand")
			if li >= 0:
				var lba := BoneAttachment3D.new()
				lba.name = "HaokeLeftHandAttach"
				lba.bone_idx = li
				_hero_skel.add_child(lba)
				var lg := Node3D.new()
				lg.name = "HaokeLeftHandGrip"
				lg.position = HeroWeaponCatalog.DEFAULT_LHAND_POS
				lg.quaternion = HeroWeaponCatalog.DEFAULT_LHAND_ROT
				lba.add_child(lg)
				_hero_lhand_mount = lg
		var sp_idx := _hero_skel.find_bone("Spine2")
		if sp_idx < 0:
			sp_idx = _hero_skel.find_bone("Spine1")
		if sp_idx >= 0:
			var ba := BoneAttachment3D.new()
			ba.bone_idx = sp_idx
			ba.name = "BackShieldAttach"
			_hero_skel.add_child(ba)
			_hero_back_shield_attach = ba
		if _human_archer and not _wardrobe.ready_for(_hero_species_key):
			var hi:=_hero_skel.find_bone("Head")
			if hi>=0:
				var mount:=BoneAttachment3D.new()
				mount.bone_idx=hi
				mount.name="ForesterHood"
				_hero_skel.add_child(mount)
				var hood:=_spawn_glb(HeroWeaponCatalog.Armory.ROOT+"hood.glb",Vector3(0.,.01,.012),0.,Vector3.ONE,mount)
				_apply_char_materials(hood,Color.WHITE,"wood")
				for detail in hood.find_children("*","MeshInstance3D",true,false):
					detail.visible=not now_fp
					_hero_head_meshes.append(detail)

	if _hero_rhand_mount != null:
		var axe_piv := Node3D.new()
		axe_piv.name = "HeroAxeGripPivot"
		axe_piv.scale = Vector3(hand_scl, hand_scl, hand_scl)
		_hero_rhand_mount.add_child(axe_piv)
		_hero_axe_node = axe_piv

		var ck := MeshInstance3D.new()
		ck.name = "HeroWhiteChalk"
		var cm := CylinderMesh.new()
		cm.top_radius = 0.009
		cm.bottom_radius = 0.012
		cm.height = 0.14
		cm.radial_segments = 8
		ck.mesh = cm
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(1.0, 1.0, 1.0)
		cmat.roughness = 0.95
		cmat.emission_enabled = true
		cmat.emission = Color(0.55, 0.58, 0.64)
		ck.material_override = cmat
		ck.position = Vector3(0.0, 0.18, 0.0)
		ck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ck.visible = false
		_hero_rhand_mount.add_child(ck)
		_hero_chalk_node = ck

	if _hero_lhand_mount != null:
		var tpiv := Node3D.new()
		tpiv.name = "HeroHeldTorchPivot"
		tpiv.position = Vector3(0.0, 0.06, 0.0)
		_hero_lhand_mount.add_child(tpiv)
		var built := _create_detached_torch_visual(1.55 * hand_scl, tpiv)
		_hero_torch_node = tpiv
		_hero_torch_flames = built["flames"]
		_hero_torch_tip = built["tip"]
		_hero_torch_node.visible = false

	_hero_walk_nat_spd = float(spec.get("walk_spd", HERO_WALK_NAT_SPD))
	_hero_run_nat_spd = float(spec.get("run_spd", HERO_RUN_NAT_SPD))
	_hero_eye_fwd = float(spec.get("eye_fwd", 0.14))
	_hero_eye_y_add = float(spec.get("eye_y_add", 0.14))

	if _hero_skel:
		_hero_lf_idx = _hero_skel.find_bone("LeftFoot")
		_hero_rf_idx = _hero_skel.find_bone("RightFoot")
		_hero_head_idx = _hero_skel.find_bone("Head")
		_wardrobe.measure(self)
		_pose=TravellerPose.new()
		_pose.fit(self,_hero_skel)
		_hero_arm_ik = RightArmIKModifier.new()
		_hero_arm_ik.name = "RightArmIK"
		_hero_skel.add_child(_hero_arm_ik)
		_hero_arm_ik.bind_skeleton(_hero_skel)
		if _hero_anim and _hero_anim.current_animation != "":
			_hero_anim.seek(0.0, true)
		_hero_arm_ik.capture_idle_reference(_hero_root)
		_hero_arm_ik.post_ik_tick.connect(_on_post_ik_tick)
		_hero_rhand_idx = _hero_arm_ik.get_hand_bone_index()
		_cache_hero_axe_in_hand_xf()

	# 换种族后自动重新挂回当前已装备的武器与盾牌
	_hero_wpn_key = ""
	_hero_sh_key = ""
	_wardrobe.fit(self)
	if _wardrobe.fitted:
		_hero_arm_ik.post_ik_tick.disconnect(_on_post_ik_tick)
		_hero_arm_ik.set_process(false)
		_form=preload("res://scripts/traveller_fencing.gd").new()
		_form.install(self)
	if _last_wpn_args.size() >= 4 and _last_sh_args.size() >= 2:
		set_hero_equipment(str(_last_wpn_args[0]), str(_last_wpn_args[1]), int(_last_wpn_args[2]), bool(_last_wpn_args[3]), str(_last_sh_args[0]), str(_last_sh_args[1]))


func set_hero_equipment(wpn_en: String, wpn_zh: String, wpn_cls: int, is_ranged: bool, sh_en: String, sh_zh: String) -> void:
	_last_wpn_args = [wpn_en, wpn_zh, wpn_cls, is_ranged]
	_last_sh_args = [sh_en, sh_zh]
	var wspec := HeroWeaponCatalog.pick_weapon_spec(wpn_en, wpn_zh, wpn_cls, is_ranged)
	var sspec := HeroWeaponCatalog.pick_shield_spec(sh_en, sh_zh)
	var wkey := str(wspec.get("key", "unarmed"))
	var skey := str(sspec.get("key", "none"))
	var hand_scl := float(_hero_spec.get("hand_scale", 1.0))

	if wkey != _hero_wpn_key and _hero_axe_node != null and is_instance_valid(_hero_axe_node):
		if _hero_weapon_holder != null and is_instance_valid(_hero_weapon_holder):
			var ow := _hero_weapon_holder
			_hero_weapon_holder = null
			if ow.get_parent() == _hero_axe_node:
				_hero_axe_node.remove_child(ow)
			ow.queue_free()
		var wpath := str(wspec.get("path", ""))
		if wpath != "" and ResourceLoader.exists(wpath):
			var wscl := float(wspec.get("scale", 1.0))
			var woff: Vector3 = wspec.get("offset", Vector3.ZERO)
			var wrot: Vector3 = wspec.get("rot_deg", Vector3.ZERO)
			var wn := _spawn_glb(wpath, woff, 0.0, Vector3(wscl, wscl, wscl), _hero_axe_node)
			wn.rotation_degrees = wrot
			var is_wood := bool(wspec.get("staff", false)) or HeroWeaponCatalog.Armory.mostly_wood(wkey)
			_apply_char_materials(wn, Color.WHITE, "wood" if is_wood else "iron")
			_hero_weapon_holder = wn
		_hero_wpn_spec = wspec
		_hero_wpn_key = wkey
		_cache_hero_axe_in_hand_xf()

	if skey != _hero_sh_key and _hero_lhand_mount != null and is_instance_valid(_hero_lhand_mount):
		if _hero_shield_node != null and is_instance_valid(_hero_shield_node) and _hero_shield_node != _hero_native_shield:
			var os := _hero_shield_node
			if os.get_parent():
				os.get_parent().remove_child(os)
			os.queue_free()
		_hero_shield_node = null
		if _hero_native_shield != null and is_instance_valid(_hero_native_shield):
			_hero_native_shield.visible = false
		if _hero_back_shield != null and is_instance_valid(_hero_back_shield):
			var ob := _hero_back_shield
			if ob.get_parent():
				ob.get_parent().remove_child(ob)
			ob.queue_free()
		_hero_back_shield = null

		if sspec.get("path","")=="" and _hero_species_key == "dwarf" and skey == "tower" and _hero_native_shield != null and is_instance_valid(_hero_native_shield):
			_hero_shield_node = _hero_native_shield
			if _hero_back_shield_attach != null and is_instance_valid(_hero_back_shield_attach):
				var bsh := _hero_native_shield.duplicate() as Node3D
				bsh.position = Vector3(0.0, -0.44, -0.26)
				bsh.rotation_degrees = Vector3(6.0, 180.0, -14.0)
				bsh.scale = Vector3(0.72, 0.72, 0.72)
				bsh.visible = false
				_hero_back_shield_attach.add_child(bsh)
				_hero_back_shield = bsh
		else:
			var spath := str(sspec.get("path", ""))
			if spath != "" and ResourceLoader.exists(spath):
				var sry := float(sspec.get("rot_y", 0.0))
				var sn := _spawn_glb(spath, Vector3.ZERO, sry, Vector3.ONE, _hero_lhand_mount)
				_apply_char_materials(sn, Color.WHITE, "shield")
				# 按真实 LeftHand 腕骨在挂载节点局部空间的逆变换定位盾心，并按全局缩放统一盾牌现实高度，彻底消除全种族漂浮/坠脚
				var s_box := AABB()
				var s_has := false
				var s_stack: Array[Node] = [sn]
				while not s_stack.is_empty():
					var cur_n: Node = s_stack.pop_back()
					if cur_n is MeshInstance3D:
						var smi := cur_n as MeshInstance3D
						var lb := smi.get_aabb()
						for ci in range(8):
							var pt := lb.get_endpoint(ci)
							if not s_has:
								s_box = AABB(pt, Vector3.ZERO)
								s_has = true
							else:
								s_box = s_box.expand(pt)
					for ch_n in cur_n.get_children():
						s_stack.append(ch_n)
				var mesh_h := maxf(0.25, s_box.size.y if s_has else 0.80)
				var mesh_cy := s_box.get_center().y if s_has else (mesh_h * 0.5)
				var hero_scl := float(_hero_spec.get("scale", 1.0))
				var lm_ls := (_hero_lhand_mount.scale.x + _hero_lhand_mount.scale.y + _hero_lhand_mount.scale.z) / 3.0
				var lm_gs := maxf(0.25, hero_scl * lm_ls)
				var want_wh := float(sspec.get("world_h", 0.62))
				var sscl := want_wh / (mesh_h * lm_gs)
				sn.scale = Vector3(sscl, sscl, sscl)
				var grip_local: Vector3 = _hero_lhand_mount.transform.affine_inverse() * Vector3.ZERO
				var out_z_w := float(sspec.get("out_z", 0.095))
				sn.position = grip_local + Vector3(0.0, -mesh_cy * sscl, out_z_w / lm_gs)
				_hero_shield_node = sn
				if _hero_back_shield_attach != null and is_instance_valid(_hero_back_shield_attach):
					var back_scl := (want_wh * 0.78) / (mesh_h * maxf(0.35, hero_scl))
					var bs := _spawn_glb(spath, Vector3(0.0, -mesh_cy * back_scl, -0.22 / maxf(0.45, hero_scl)), 180.0, Vector3.ONE * back_scl, _hero_back_shield_attach)
					bs.rotation_degrees = Vector3(6.0, 180.0, -14.0)
					_apply_loot_materials(bs, 0.42, 0.38, false)
					bs.visible = false
					_hero_back_shield = bs
		_hero_sh_key = skey
		_sync_hero_torch_visual()
	_wardrobe.refresh()

func set_hero_outfit(reading:Dictionary)->void:
	_wardrobe.wear(reading)


func set_held_sheen(held:Dictionary) -> void:
	if not is_instance_valid(_hero_weapon_holder):return
	var value:=GearInfo.sheen(int(held.get("base_type",-1)),str(held.get("name","")))
	if is_equal_approx(float(_hero_weapon_holder.get_meta("sheen",0.)),value):return
	_hero_weapon_holder.set_meta("sheen",value)
	_glaze(_hero_weapon_holder,value)

# Only instance overrides are touched. Identical base models can be swapped
# without leaving an enchantment on the other weapon, pack preview or ground.
func _glaze(node:Node,value:float) -> void:
	if node is MeshInstance3D and node.mesh!=null:
		for i in node.mesh.get_surface_count():
			var mat:Material=node.get_surface_override_material(i)
			if mat is ShaderMaterial and mat.shader==_char_vc_shader_opaque:
				mat.set_shader_parameter("item_sheen",value)
			elif mat is StandardMaterial3D:
				var tag:="before_glaze_"+str(i)
				if not node.has_meta(tag):node.set_meta(tag,mat)
				var raw:StandardMaterial3D=node.get_meta(tag)
				if value<=0.:
					node.set_surface_override_material(i,raw)
					node.remove_meta(tag)
				else:
					var gloss:=raw.duplicate() as StandardMaterial3D
					gloss.emission_enabled=true
					gloss.emission_operator=BaseMaterial3D.EMISSION_OP_ADD
					gloss.emission_texture=null
					gloss.emission=Color(.035,.32,.32)*value
					gloss.emission_energy_multiplier=1.
					node.set_surface_override_material(i,gloss)
	for ch in node.get_children():_glaze(ch,value)


func _setup_camera() -> void:
	_cam_pivot = Node3D.new()
	_cam_pivot.name = "CamPivot"
	add_child(_cam_pivot)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.near = 0.06
	_cam.far = 140.0
	_cam_pivot.add_child(_cam)
	_cam.current = true
	set_cam_preset(0, true)


func _setup_move_marker() -> void:
	_move_marker = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.36
	tm.outer_radius = 0.42
	tm.rings = 24
	tm.ring_segments = 6
	_move_marker.mesh = tm
	_move_marker.scale = Vector3(1.0, 0.06, 1.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.98, 0.78, 0.36, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_move_marker.material_override = mat
	_move_marker.visible = false
	_vfx_root.add_child(_move_marker)


func grid_to_world(gx: int, gy: int) -> Vector3:
	return Vector3(float(gx) * TILE, 0.0, float(gy) * TILE)


func world_to_grid(wp: Vector3) -> Vector2i:
	return Vector2i(int(round(wp.x / TILE)), int(round(wp.z / TILE)))


func _is_puddle_tile(g: Vector2i) -> bool:
	var c: Dictionary = cells.get(g, {})
	var hf := str(c.get("hf", ""))
	if hf == "water_shallow":
		return true
	if _vault and _vault._active and _vault.tread_surface(g)!="":return false
	if hf != "unseen" and not hf.begins_with("wall_") and hf != "water_deep" and hf != "sea_edge" and hf != "lava" and hf != "lava_edge" and hf != "stairs_down" and hf != "branch_down" and hf != "stairs_up" and hf != "branch_up":
		return ((g.x * 19 + g.y * 43) & 3) == 0
	return false


func screen_to_grid(screen_pos: Vector2) -> Vector2i:
	if _cam == null:
		return Vector2i(-999, -999)
	var orig := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return Vector2i(-999, -999)
	var t := -orig.y / dir.y
	if t <= 0.0 or t > 100.0:
		return Vector2i(-999, -999)
	var hit := orig + dir * t
	return world_to_grid(hit)


func show_tap_marker(gx: int, gy: int) -> void:
	if hero_dead:
		return
	_move_marker.position = grid_to_world(gx, gy) + Vector3(0.0, 0.02, 0.0)
	_move_marker.visible = true
	_move_marker_t = 0.45


func set_cam_preset(idx: int, instant: bool = false) -> void:
	label_bounds.clear()
	var was_fp := is_first_person()
	var was_top := is_top_down()
	cam_preset = idx % 4
	_encounter.reset()
	var now_fp := is_first_person()
	var now_top := is_top_down()

	if now_fp:
		if not was_fp:
			# 切入第一人称时严格对齐主角当前面朝方向（Hero +Z 对应 Camera -Z + PI）
			_fp_goal_yaw = wrapf(_hero_yaw + PI, -PI, PI)
			_fp_goal_pitch = -0.05
			_fp_yaw = _fp_goal_yaw
			_fp_pitch = _fp_goal_pitch
		_cam.fov = 72.0
		_cam.near = 0.05
		if _hero_arm_ik and not _hero_atk_active and not _hero_mark_active:
			_hero_arm_ik.steady_hold_mode = true
			_hero_arm_ik.use_root_space = true
			_hero_arm_ik.target_root_node = _hero_root
			_hero_arm_ik.target_local_in_root = _hero_arm_ik.get_steady_hold_local()
			_hero_arm_ik.pole_local_in_root = _hero_arm_ik.get_steady_pole_local()
			_hero_arm_ik.ik_weight = 1.0
	else:
		_cam.fov = 40.0
		_cam.near = 0.20
		match cam_preset:
			0: # 暗黑斜俯
				_goal_yaw = 33.7
				_goal_pitch = 43.5
				_goal_dist = 8.45
			2: # 3D 近景特写
				_goal_yaw = 38.0
				_goal_pitch = 37.0
				_goal_dist = 6.4
			3: # 战术顶视（近垂直俯瞰 + 宽视距 + 0.78m 矮墙，避免墙体遮挡或上下边缘裁掉视野内怪物）
				_goal_yaw = 0.0
				_goal_pitch = 86.0
				_goal_dist = 23.5

	# 真实身体第一人称：绝不隐藏躯干、双臂、双手、盾牌、战斧与双脚！仅隐藏头盔/面部/胡子防止挡镜头内部
	if _hero_model:
		_hero_model.visible = true
	if _hero_body_shadow:
		_hero_body_shadow.visible = true
	for hm_mesh in _hero_head_meshes:
		if is_instance_valid(hm_mesh):
			hm_mesh.visible = not now_fp
	_wardrobe.show_equipment()
	for cm in _mm_b_ceil:
		if is_instance_valid(cm):
			cm.visible = now_fp
	if _mm_deco_stalactite and is_instance_valid(_mm_deco_stalactite):
		_mm_deco_stalactite.visible = now_fp

	if was_fp != now_fp or was_top != now_top:
		_geometry_dirty = true
	if _torches_root and is_instance_valid(_torches_root):
		_torches_root.position.y = -0.56 if now_top else 0.0
	if _world_env:
		if now_top:
			_world_env.ambient_light_energy = 0.54 if _is_mobile_perf else 0.48
			_world_env.fog_density = 0.0018
		else:
			_world_env.ambient_light_energy = 0.35 if _is_mobile_perf else 0.28
			_world_env.fog_density = 0.006
	if _hero_top_ring and is_instance_valid(_hero_top_ring):
		_hero_top_ring.visible = now_top and _hero_initialized and not hero_dead
	for mid in _monsters.keys():
		var m_rec: Dictionary = _monsters[mid]
		var tr = m_rec.get("top_ring", null)
		if tr and is_instance_valid(tr):
			(tr as Node3D).visible = (not now_fp) and (now_top or int(mid) != selected_monster_id)
		var cr = m_rec.get("crown_ring", null)
		if cr and is_instance_valid(cr):
			(cr as Node3D).visible = not now_fp

	if instant:
		if not now_fp:
			_cam_yaw = _goal_yaw
			_cam_pitch = _goal_pitch
			_cam_dist = _goal_dist
			_cam_focus = _hero_world_pos + Vector3(0.0, 0.55, 0.0)
		_update_camera(1.0)


var camera_locked := false


func set_camera_locked(locked: bool) -> void:
	camera_locked = locked
	if locked:
		_fp_goal_yaw = _fp_yaw
		_fp_goal_pitch = _fp_pitch
		_goal_yaw = _cam_yaw
		_goal_pitch = _cam_pitch
		_goal_dist = _cam_dist


func orbit_camera(dx: float, dy: float) -> void:
	if camera_locked:
		return
	if is_first_person():
		# 真人眼睛 360° 环顾：支持大幅低头（-76°）亲眼看自己的铠甲、双手持斧持盾与双脚踩地，抬头看火把与石顶！
		_fp_goal_yaw = wrapf(_fp_goal_yaw - dx * 0.0042, -PI, PI)
		_fp_goal_pitch = clampf(_fp_goal_pitch - dy * 0.0036, deg_to_rad(-76.0), deg_to_rad(68.0))
	else:
		_encounter.take_over(self)
		_goal_yaw -= dx * 0.30
		_goal_pitch = clampf(_goal_pitch + dy * 0.24, 24.0, 86.0)


func zoom_camera(delta_dist: float) -> void:
	if camera_locked:
		return
	if is_first_person():
		_cam.fov = clampf(_cam.fov + delta_dist * 2.5, 56.0, 82.0)
	else:
		_encounter.take_over(self)
		_goal_dist = clampf(_goal_dist + delta_dist, 5.0, 28.0)


func clear_level() -> void:
	_basin.reset()
	if is_instance_valid(_pose):_pose.reset()
	_encounter.reset()
	if _vault: _vault.reset()
	cells.clear()
	_explored_cells.clear()
	chart.reset()
	_dirty_vis_keys.clear()
	_tile_vis_slot.clear()
	_special_wall_slot.clear()
	_active_doors.clear()
	_torch_buckets.clear()
	_smoking_torches.clear()
	_active_shadow_torch_key = ""
	_torch_sort_cam_dist = -1.0
	_walls_added = true
	_stair_lock_pending = true
	_stair_arrival_face_pending = true
	for k in _prop_nodes.keys():
		var nd: Node3D = _prop_nodes[k]["node"]
		if is_instance_valid(nd):
			nd.queue_free()
	_prop_nodes.clear()
	for k in _item_nodes.keys():
		var nd: Node3D = _item_nodes[k]["node"]
		if is_instance_valid(nd):
			nd.queue_free()
	_item_nodes.clear()
	for k in _cloud_nodes.keys():
		var cnd: Node3D = _cloud_nodes[k]["node"]
		if is_instance_valid(cnd):
			cnd.queue_free()
	_cloud_nodes.clear()
	_tactical_grid_last_sig = ""
	if _tactical_grid_mi and is_instance_valid(_tactical_grid_mi):
		_tactical_grid_mi.visible = false
	for k in _wall_torches.keys():
		var nd: Node3D = _wall_torches[k]["node"]
		if is_instance_valid(nd):
			nd.queue_free()
	_wall_torches.clear()
	for fixture in _free_sconces:
		fixture.node.queue_free()
	_free_sconces.clear()
	_torch_cached_scored.clear()
	_torch_sort_cd = 0.0
	for dt in _dropped_torches:
		if is_instance_valid(dt.get("node", null)):
			(dt["node"] as Node3D).queue_free()
	_dropped_torches.clear()
	for sm in _active_smoke:
		if is_instance_valid(sm.get("node", null)):
			(sm["node"] as Node3D).queue_free()
	_active_smoke.clear()
	_cell_biomes.clear()
	_biome_seeded_mids.clear()
	_clear_corpse_nodes()
	_killed_grids.clear()
	selected_monster_id = 0
	if _target_ring and is_instance_valid(_target_ring):
		_target_ring.visible = false
	for id in _monsters.keys():
		_free_monster_nodes(_monsters[id])
	_monsters.clear()
	label_bounds.clear()
	_dying_monsters.clear()
	_missing_monsters.clear()
	_recently_departed.clear()
	_pending_impacts.clear()
	_deferred_kills.clear()
	_pending_attack_grid = Vector2i(-9999, -9999)
	_pending_attack_mid = 0
	_pending_attack_t = -99.0
	_hero_atk_active = false
	_hero_atk_impact_done = false
	_hero_atk_need_impact_now = false
	_hero_atk_impact_ev.clear()
	_hero_atk_kill_ev.clear()
	_hero_atk_block_ev.clear()
	_hero_atk_miss_ev.clear()
	_followup_impacts.clear()
	_swing_started = false
	preview_tile = Vector2i(-9999, -9999)
	_hero_recoil = Vector3.ZERO
	_hero_mark_need_hit_now = false
	_hero_action_kind = ""
	_hero_action_elapsed = 0.0
	_hero_attack_t = 0.0
	for bt in _active_bolts:
		if is_instance_valid(bt.get("node", null)):
			(bt["node"] as Node3D).queue_free()
	_active_bolts.clear()
	_clash.reset()
	_relic.reset()
	_soundscape.clear()
	for source:AudioStreamPlayer3D in _sfx_torch_3d:source.stop()
	floating_popups.clear()
	for pair in [["arc",_active_slashes],["burst",_active_flares],["drop",_active_blood_drops],["stain",_active_blood_stains]]:
		for e in pair[1]:_strike_paint.release(pair[0],e.node)
		pair[1].clear()
	_hero_hitstop_t=0.
	_shake_t=0.
	_impact_flash_t=0.
	if is_instance_valid(_impact_flash_light):_impact_flash_light.hide()
	_clear_axe_blade_trail()
	_clear_wall_mark_nodes()
	_marks_loaded_floor = ""
	for bp in _active_bootprints:
		if is_instance_valid(bp["node"]):
			(bp["node"] as Node3D).queue_free()
	_active_bootprints.clear()
	_hero_wet_boot_steps = 0
	_last_chime=-10.
	_stone_pair=0
	_stride_time=1.
	_stride_fresh=false
	_stride_commit=false
	_hero_step_cd=0.
	_hero_initialized = false
	_hero_vel = Vector3.ZERO
	_hero_knock_vel = Vector3.ZERO
	_geometry_dirty = true


func set_hero_dead(dead: bool) -> void:
	if dead!=hero_dead and is_instance_valid(_pose):_pose.reset()
	if dead:
		if not hero_dead:
			_hero_death_t = 0.0
		hero_dead = true
		_hero_vel = Vector3.ZERO
		_hero_knock_vel = Vector3.ZERO
		_hero_atk_active = false
		_hero_mark_active = false
		_hero_action_kind = ""
		_hero_attack_t = 0.0
		_pending_attack_grid = Vector2i(-9999, -9999)
		_pending_attack_mid = 0
		_axe_trail_sample_now = false
		_clear_axe_blade_trail()
		if _target_ring and is_instance_valid(_target_ring):
			_target_ring.visible = false
		if _hero_top_ring and is_instance_valid(_hero_top_ring):
			_hero_top_ring.visible = false
		if _move_marker and is_instance_valid(_move_marker):
			_move_marker.visible = false
		if _hero_arm_ik:
			_hero_arm_ik.ik_weight = 0.0
			_hero_arm_ik.spine_twist_rad = 0.0
			_hero_arm_ik.spine_pitch_rad = 0.0
	else:
		hero_dead = false
		_hero_death_t = 0.0
		_hero_action_kind = ""
		if _hero_model and is_instance_valid(_hero_model):
			_hero_model.rotation = Vector3.ZERO
			_hero_model.position.y = float(_hero_spec.get("y_off", -0.012))
			_hero_model.position.z = 0.0
		if _hero_anim and is_instance_valid(_hero_anim):
			_play_anim(_hero_anim, ["Idle", "idle"], 1.0, 0.0)


func set_hero_cast_hint(wp: Vector3) -> void:
	_hero_cast_hint_world = wp
	_hero_cast_hint_t = _time_s


func play_hero_ranged_anim(target_world: Vector3,projectile:String="arrow") -> void:
	if hero_dead or not _hero_initialized:
		return
	var dx := target_world.x - _hero_world_pos.x
	var dz := target_world.z - _hero_world_pos.z
	if dx * dx + dz * dz > 0.01:
		var yaw := atan2(dx, dz)
		_hero_yaw = yaw
		if is_first_person() and not camera_locked:
			_fp_goal_yaw = wrapf(yaw + PI, -PI, PI)
	if _hero_mark_active:
		_finish_wall_mark_action(true)
	if _hero_atk_active:
		_finalize_unfinished_hero_attack()
		_hero_atk_active = false
	_clear_axe_blade_trail()
	if is_instance_valid(_form):_form.on_ranged(target_world,projectile)
	_hero_action_kind = "ranged"
	_hero_action_elapsed = 0.0
	_hero_action_dur = 0.48
	_hero_action_use_ik = true
	_hero_attack_t = _hero_action_dur
	if _hero_anim:
		_play_anim(_hero_anim, ["Idle", "idle"], 1.0, 0.06, false)


func play_hero_cast_anim(target_world: Vector3, elem: int,signature:String="") -> void:
	if hero_dead or not _hero_initialized:
		return
	if target_world != Vector3.ZERO:
		var dx := target_world.x - _hero_world_pos.x
		var dz := target_world.z - _hero_world_pos.z
		if dx * dx + dz * dz > 0.01:
			var yaw := atan2(dx, dz)
			_hero_yaw = yaw
			if is_first_person() and not camera_locked:
				_fp_goal_yaw = wrapf(yaw + PI, -PI, PI)
	if _hero_mark_active:
		_finish_wall_mark_action(true)
	if _hero_atk_active:
		_finalize_unfinished_hero_attack()
		_hero_atk_active = false
	_clear_axe_blade_trail()
	_hero_action_kind = "cast"
	_hero_action_elapsed = 0.0
	_hero_action_dur = 0.58
	_hero_attack_t = _hero_action_dur
	var played_cast := false
	if _hero_anim:
		played_cast = _play_anim(_hero_anim, ["Spell cast", "Spell cast A", "Spell Cast", "Cast"], 1.28, 0.06, true)
		if not played_cast:
			_play_anim(_hero_anim, ["Idle", "idle"], 1.0, 0.06, false)
	_hero_action_use_ik = not played_cast
	if signature=="@relic":return
	var ecol := Color("76dfff") if signature=="Shock" else _elem_color(elem)
	var fwd := Vector3(sin(_hero_yaw), 0.0, cos(_hero_yaw))
	var cast_pt := _hero_world_pos + fwd * 0.50 + Vector3(0.0, 1.20, 0.0)
	_clash.cast(_hero_world_pos,elem,ecol)
	_spawn_impact_flare(cast_pt, ecol, .914)
	_spawn_impact_sparks(cast_pt, (fwd * 0.6 + Vector3.UP * 0.8).normalized(), 14, ecol)
	_trigger_impact_flash(cast_pt, ecol, 4.2)
	if signature=="Shock":
		_play_sfx(VOLTAGE,-5.5,randf_range(.965,1.034))
	elif signature=="Foxfire":
		_play_sfx(KINDLE,-6.3,randf_range(.95,1.038))
	elif _aud_spell_cast:
		_play_sfx(_aud_spell_cast, -5.0, randf_range(0.92, 1.08))


func set_hero_grid(gx: int, gy: int) -> void:
	var ng := Vector2i(gx, gy)
	var wp := grid_to_world(gx, gy)
	wp.y = _get_tile_stand_y(str(cells.get(ng, {}).get("hf", "floor")))
	# Never queue old steps. A new map, teleport or fast travel may skip many tiles.
	var snap := not _hero_initialized or _stair_lock_pending or ng.distance_squared_to(_dcss_grid) > 2 or wp.distance_to(_hero_world_pos) > TILE * 2.1
	if snap:
		_stride_time=1.
		_stride_commit=false
		_stride_fresh=false
	elif ng != _dcss_grid:
		_stride_from=_hero_world_pos
		_stride_dir=Vector2(ng-_dcss_grid).normalized()
		_stride_left=not _stride_left
		_stride_fresh=true
		_stride_commit=not hero_can_fly and not hero_dead
		# Catch up on fast repeated taps without carrying a delayed path.
		var weight:=_pose.load_factor() if is_instance_valid(_pose) else .5
		_stride_seconds=.124 if travel_active else (lerpf(.177,.235,weight) if _stride_time>.81 else .155)
		_stride_time=0.
	_dcss_grid = ng
	_hero_grid = ng
	_hero_initialized = true
	_stair_lock_pending = false
	_hero_target_pos = wp
	if snap:
		if is_instance_valid(_pose):_pose.reset()
		_hero_world_pos = wp
		_hero_vel = Vector3.ZERO
		_hero_knock_vel = Vector3.ZERO
		_hero_recoil = Vector3.ZERO
		_hero_root.position = wp
		_cam_focus = wp + Vector3(0.0, 0.55, 0.0)
		_update_camera(1.0)


# In tileweb, hv comes from map_cell::seen(), not map_cell::visible().
# The same packet's packed background carries TILE_FLAG_MM_UNSEEN and
# TILE_FLAG_UNSEEN. Both are in the low word, even on 64-bit tiles.
const OUT_OF_SIGHT := 0x20000 | 0x40000

static func map_sight(entry: Dictionary, patch: Dictionary) -> int:
	if patch.has("hv"):
		entry["knowledge"] = int(patch.hv)
	var tile: Variant = patch.get("t")
	if tile is Dictionary and tile.has("bg"):
		var word: Variant = tile.bg
		if word is Array:
			word = word[0] if not word.is_empty() else null
		entry["in_view"] = (word is int or word is float) and (int(word) & OUT_OF_SIGHT) == 0
	var memory := int(entry.get("knowledge", 0))
	if memory <= 0:
		return 0
	return 2 if memory == 2 and entry.get("in_view", false) else 1


func apply_map_msg(m: Dictionary) -> void:
	if m.get("clear", false):
		clear_level()

	if m.has("haoke_depth"):
		current_depth=int(m["haoke_depth"])
	if m.has("haoke_branch"):
		current_branch = str(m["haoke_branch"])
		_apply_branch_tint(current_branch)
	if m.has("haoke_place"):
		current_place = str(m["haoke_place"])

	var origin_x := 0
	var origin_y := 0
	var orig = m.get("haoke_origin", null)
	if typeof(orig) == TYPE_ARRAY and orig.size() >= 2:
		origin_x = int(orig[0])
		origin_y = int(orig[1])

	var pl = m.get("haoke_player", null)
	if typeof(pl) == TYPE_ARRAY and pl.size() >= 2:
		set_hero_grid(int(pl[0]), int(pl[1]))

	var raw_cells = m.get("cells", [])
	if typeof(raw_cells) != TYPE_ARRAY or raw_cells.is_empty():
		return

	var cur_x := 0
	var cur_y := 0
	var seen_mon_ids: Dictionary = {}
	var incoming_mons: Array[Dictionary] = []
	var full_clear := bool(m.get("clear", false))

	# 阶段 1：先完整更新全部格子并收集本帧出现的怪物，绝不在循环中途删旧格怪物（彻底根除往右/往下移动 100% 瞬移 Bug！）
	for raw in raw_cells:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var c: Dictionary = raw
		if c.has("x"):
			cur_x = int(c["x"])
		else:
			cur_x += 1
		if c.has("y"):
			cur_y = int(c["y"])

		var gx := origin_x + cur_x
		var gy := origin_y + cur_y
		var key := Vector2i(gx, gy)
		var entry: Dictionary = cells.get(key, {"hf": "unseen", "hv": 0, "hi": null, "hm": null})

		if c.has("f"):entry["f"]=int(c.f)
		if c.has("hf"):
			var new_hf := str(c["hf"])
			# Keep the stair mesh for hatches but distinguish them on the map.
			# Refine other stair-command features only after real discovery.
			if int(c.get("hv",0))>0 and new_hf in ["stairs_up","stairs_down"]:
				var detail:String=chart.Key.feature(c)
				if detail in ["altar","transporter"]:new_hf=detail
			var old_hf := str(entry["hf"])
			# 保留已预下发的整层地形，不被 unseen 抹回空白
			if new_hf != "unseen" or old_hf == "unseen":
				if new_hf != old_hf:
					if _is_wall_feat(new_hf) and not _is_wall_feat(old_hf):
						_walls_added = true
					entry["hf"] = new_hf
					_geometry_dirty = true
		if c.has("hs"):
			var new_hs := str(c["hs"])
			if str(entry.get("hs", "")) != new_hs:
				entry["hs"] = new_hs
				if not _geometry_dirty and int(entry.get("hv", 0)) >= 1:
					_sync_feature_prop(key, str(entry["hf"]), int(entry["hv"]))
		if c.has("hl"):
			entry["hl"] = str(c["hl"])
		var nv := map_sight(entry, c)
		var ov := int(entry["hv"])
		if nv != ov:
			entry["hv"] = nv
			if nv >= 1:
				_explored_cells[key] = true
			if not c.has("hi") and entry.get("hi") is Dictionary:
				_sync_item_prop(key,entry["hi"],nv)
			# Only move changed tiles between lit and memory batches.
			_dirty_vis_keys[key] = true
			if nv < 2 and _cloud_nodes.has(key):
				entry["hc"] = null
				_sync_cloud_prop(key, null, nv)
			elif nv >= 2 and not c.has("hc") and entry.get("hc", null) != null:
				_sync_cloud_prop(key, entry["hc"], nv)
		if c.has("hc"):
			entry["hc"] = c["hc"]
			_sync_cloud_prop(key, c["hc"], int(entry["hv"]))

		if c.has("hi"):
			entry["hi"] = c["hi"]
			_sync_item_prop(key, c["hi"], int(entry["hv"]))

		if c.has("hm"):
			entry["hm"] = c["hm"]
		# Static plants can be remembered without a new monster record on return.
		if nv == 2 and (c.has("hm") or ov != 2) and entry.get("hm") is Dictionary:
			var hm: Dictionary = entry["hm"]
			incoming_mons.append({"grid": key, "hm": hm, "mid": int(hm.get("id", 0))})

		cells[key] = entry
		if _explored_cells.has(key):chart.dirty(key)

	# 阶段 2a：优先按稳定 client_id 精确更新已存在的怪物（平滑追加路径点，绝不瞬移！）
	var unmatched_incoming: Array[Dictionary] = []
	for inc in incoming_mons:
		var mid: int = inc["mid"]
		if mid != 0 and _monsters.has(mid):
			seen_mon_ids[mid] = true
			_dying_monsters.erase(mid)
			_missing_monsters.erase(mid)
			_upsert_monster(mid, inc["grid"], inc["hm"])
		else:
			unmatched_incoming.append(inc)

	# 阶段 2b：对未直接命中的新格怪物，尝试接管本帧刚离开相邻旧格的同种怪物（复用 3D 实例与原位置）
	for inc in unmatched_incoming:
		var key: Vector2i = inc["grid"]
		var hm: Dictionary = inc["hm"]
		var want_mid: int = inc["mid"]
		var sym := str(hm.get("sym", "m"))
		var zh := str(hm.get("zh", "怪物"))
		var adopt_old_id := 0
		var best_d := 4
		for old_id in _monsters.keys():
			if seen_mon_ids.has(old_id):
				continue
			var omd: Dictionary = _monsters[old_id]
			var og: Vector2i = omd["grid"]
			var ocell: Dictionary = cells.get(og, {})
			if typeof(ocell.get("hm", null)) == TYPE_DICTIONARY and int(ocell["hm"].get("id", 0)) == old_id:
				continue # 旧格上仍站着它自己，不能被抢
			if str(omd["sym"]) == sym and str(omd["zh"]) == zh:
				var md_dist := maxi(abs(og.x - key.x), abs(og.y - key.y))
				if md_dist <= 3 and md_dist < best_d:
					best_d = md_dist
					adopt_old_id = old_id
		var final_mid := want_mid if want_mid != 0 else (key.x * 1000 + key.y + 900000)
		if adopt_old_id != 0:
			var omd: Dictionary = _monsters[adopt_old_id]
			_monsters.erase(adopt_old_id)
			_dying_monsters.erase(adopt_old_id)
			_missing_monsters.erase(adopt_old_id)
			_missing_monsters.erase(final_mid)
			_monsters[final_mid] = omd
			seen_mon_ids[final_mid] = true
			_upsert_monster(final_mid, key, hm)
		else:
			seen_mon_ids[final_mid] = true
			_upsert_monster(final_mid, key, hm)

	# 阶段 3：最后才清理真正消失的怪物（若正处于玩家挥斧击杀延迟期内，暂留到斧刃劈中后再移除！）
	var to_remove: Array[int] = []
	for mid in _monsters.keys():
		if seen_mon_ids.has(mid):
			continue
		var mg: Vector2i = _monsters[mid]["grid"]
		var cell_d: Dictionary = cells.get(mg, {})
		var vis := int(cell_d.get("hv", 0))
		var hm = cell_d.get("hm", null)
		var gone := (vis < 2 or typeof(hm) != TYPE_DICTIONARY or (full_clear and not seen_mon_ids.has(mid)))
		if gone:
			if _dying_monsters.has(mid):
				continue
			# 若玩家已显式发起攻击或正处于挥斧命中前摇内，暂留怪物直立直至斧刃真正劈中（p >= HERO_ATK_HIT_P）再倒地成尸！
			if _is_monster_protected_by_hero_attack(mid, mg):
				_missing_monsters.erase(mid)
				_dying_monsters[mid] = _time_s + 1.4
				continue
			# 若该格刚收到击杀事件，原地播放倒地动画。
			if _killed_grids.has(mg) and (_time_s - float(_killed_grids[mg])) <= 1.2:
				_turn_monster_into_corpse(mid, Vector3.ZERO)
				continue
			if _missing_monsters.has(mid):
				continue
			to_remove.append(mid)
	for mid in to_remove:
		if full_clear:
			_record_departed_monster(mid)
			_remove_monster_by_id(mid)
		elif not _missing_monsters.has(mid):
			# 120ms 跨包/拐角缓冲：防止核心分包或高速怪一帧晃出导致模型删掉重建闪烁
			_missing_monsters[mid] = _time_s + 0.12

	# 整层全量初始化包立即重建并点亮火把；同帧多个增量包合并交由当帧 _process（DcssClient priority=-10）只重建 1 次！
	if full_clear and _geometry_dirty and not cells.is_empty():
		_rebuild_dungeon_geometry()


func get_cell_biome(g: Vector2i) -> int:
	if _cell_biomes.has(g):
		return int(_cell_biomes[g])
	var b := BiomeKit.fallback_biome(g.x, g.y, current_branch)
	_cell_biomes[g] = b
	return b


func _paint_biome_from_monster(center: Vector2i, biome_id: int) -> void:
	if biome_id < 0 or biome_id >= BiomeKit.BIOME_COUNT:
		return
	# 以怪物常居点为中心做 BFS 半径 4 格（不穿实心墙，同时把相邻墙面染成该生态，确保房间连贯且怪死后不变！）
	var q: Array[Array] = [[center, 0]]
	var visited: Dictionary = {center: true}
	var changed := false
	while not q.is_empty():
		var item: Array = q.pop_front()
		var g: Vector2i = item[0]
		var dist: int = int(item[1])
		var cur_hf := str(cells.get(g, {}).get("hf", ""))
		if int(_cell_biomes.get(g, -1)) != biome_id:
			_cell_biomes[g] = biome_id
			if _explored_cells.has(g):chart.dirty(g)
			changed = true
		if dist >= 4 or _is_wall_feat(cur_hf):
			continue
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ng: Vector2i = g + d
			if visited.has(ng):
				continue
			visited[ng] = true
			if cells.has(ng) or dist < 2:
				q.append([ng, dist + 1])
	if changed:
		_geometry_dirty = true


func _apply_branch_tint(branch: String) -> void:
	match branch:
		"Lair", "Swamp", "Spider", "Snake", "Slime", "Sewer":
			_mat_floor_los.albedo_color = Color(0.72, 0.82, 0.68)
			_mat_wall_los.albedo_color = Color(0.70, 0.78, 0.66)
		"Shoals":
			_mat_floor_los.albedo_color = Color(0.84, 0.82, 0.72)
			_mat_wall_los.albedo_color = Color(0.72, 0.80, 0.84)
		"Orc", "Bailey", "Gauntlet", "Arena", "Desolation":
			_mat_floor_los.albedo_color = Color(0.84, 0.76, 0.68)
			_mat_wall_los.albedo_color = Color(0.80, 0.72, 0.64)
		"Vaults", "Temple", "Elf", "Bazaar", "Trove":
			_mat_floor_los.albedo_color = Color(0.90, 0.84, 0.70)
			_mat_wall_los.albedo_color = Color(0.88, 0.82, 0.68)
		"IceCv", "Coc":
			_mat_floor_los.albedo_color = Color(0.74, 0.86, 0.96)
			_mat_wall_los.albedo_color = Color(0.70, 0.82, 0.94)
		"Crypt", "Tomb", "Ossuary":
			_mat_floor_los.albedo_color = Color(0.72, 0.76, 0.84)
			_mat_wall_los.albedo_color = Color(0.70, 0.74, 0.82)
		"Hell", "Dis", "Geh", "Tar", "Volcano", "Depths":
			_mat_floor_los.albedo_color = Color(0.82, 0.64, 0.60)
			_mat_wall_los.albedo_color = Color(0.78, 0.58, 0.54)
		"Zot", "Pan", "Abyss", "WizLab", "Zig":
			_mat_floor_los.albedo_color = Color(0.80, 0.72, 0.90)
			_mat_wall_los.albedo_color = Color(0.76, 0.68, 0.88)
		_:
			_mat_floor_los.albedo_color = Color(0.88, 0.84, 0.78)
			_mat_wall_los.albedo_color = Color(0.86, 0.82, 0.76)


func _is_wall_feat(hf: String) -> bool:
	return hf.begins_with("wall_")


func _is_walkable_feat(hf: String) -> bool:
	return hf != "unseen" and not hf.begins_with("wall_")


func _rebuild_dungeon_geometry() -> void:
	_geometry_dirty = false
	_dirty_vis_keys.clear()
	_tile_vis_slot.clear()
	_special_wall_slot.clear()
	_last_cut_grid = _hero_grid
	_last_cut_yaw = _cam_yaw
	var fp_mode := is_first_person()
	_last_was_fp = fp_mode
	var scan_torches := _walls_added or _wall_torches.is_empty()

	var b_floor_los: Array = []
	var b_floor_fog: Array = []
	var b_wall_los: Array = []
	var b_wall_fog: Array = []
	var b_floor_los_k: Array = []
	var b_floor_fog_k: Array = []
	var b_wall_los_k: Array = []
	var b_wall_fog_k: Array = []
	var b_ceil: Array = []
	for _bi in range(BiomeKit.BIOME_COUNT):
		var a1: Array[Transform3D] = []; var k1: Array[Vector2i] = []
		var a2: Array[Transform3D] = []; var k2: Array[Vector2i] = []
		var a3: Array[Transform3D] = []; var k3: Array[Vector2i] = []
		var a4: Array[Transform3D] = []; var k4: Array[Vector2i] = []
		var a5: Array[Transform3D] = []
		b_floor_los.append(a1); b_floor_los_k.append(k1)
		b_floor_fog.append(a2); b_floor_fog_k.append(k2)
		b_wall_los.append(a3); b_wall_los_k.append(k3)
		b_wall_fog.append(a4); b_wall_fog_k.append(k4)
		b_ceil.append(a5)

	var mortar_xf: Array[Transform3D] = []
	var puddle_xf: Array[Transform3D] = []
	var wall_cap_xf: Array[Transform3D] = []
	var wall_metal_xf: Array[Transform3D] = []
	var wall_crystal_xf: Array[Transform3D] = []
	var wall_clear_xf: Array[Transform3D] = []
	var empty_xf: Array[Transform3D] = []
	var water_xf: Array[Transform3D] = []
	var water_shallow_xf: Array[Transform3D] = []
	var lava_xf: Array[Transform3D] = []
	var deco_stal_xf: Array[Transform3D] = []
	var deco_rock_xf: Array[Transform3D] = []
	var deco_mush_xf: Array[Transform3D] = []
	var deco_timber_xf: Array[Transform3D] = []
	var deco_pillar_xf: Array[Transform3D] = []

	# Build all wall buffers at full height. The presentation layer cuts only the foreground.
	var cutaway_walls: Dictionary = {}
	var full_wall_candidates: Array[Dictionary] = []

	var top_mode := is_top_down()
	var wall_h := WALL_H_FP if fp_mode else (WALL_H_TOP if top_mode else WALL_H_3P)
	var wall_scale_y := wall_h / WALL_H_3P
	var wall_mid_y := wall_h * 0.5
	var wall_cap_y := wall_h + 0.05
	var wall_basis := Basis.IDENTITY.scaled(Vector3(1.0, wall_scale_y, 1.0))
	var ceil_basis := Basis(Vector3.RIGHT, PI)

	# 取消手机端 11 格近距丢弃！整层 80x70 地形全部一次性合批留在 GPU MultiMesh（共约几千面，0.05ms），
	# 屏幕内任何角度/距离看得到的墙体与地板均 0 毫秒瞬间呈现，彻底告别走一步蹦一格！
	for key in cells.keys():
		var gx: int = key.x
		var gy: int = key.y
		var c: Dictionary = cells[key]
		var vis := int(c.get("hv", 0))
		var hf := str(c.get("hf", "unseen"))
		if hf == "unseen":
			continue

		var wp := grid_to_world(gx, gy)
		var hhash := int(abs(gx * 73 + gy * 137))
		var rot_q := float(hhash & 3) * PI * 0.5
		var bi := get_cell_biome(key)

		if _is_wall_feat(hf):
			var wxf := Transform3D(wall_basis, wp + Vector3(0.0, wall_mid_y, 0.0))
			if hf == "wall_metal":
				_special_wall_slot[key] = {"mm": _mm_wall_metal, "idx": wall_metal_xf.size(), "xf": wxf}
				wall_metal_xf.append(wxf)
				wall_cap_xf.append(Transform3D(Basis.IDENTITY, wp + Vector3(0.0, wall_cap_y, 0.0)))
			elif hf == "wall_crystal":
				_special_wall_slot[key] = {"mm": _mm_wall_crystal, "idx": wall_crystal_xf.size(), "xf": wxf}
				wall_crystal_xf.append(wxf)
			elif hf == "wall_clear":
				_special_wall_slot[key] = {"mm": _mm_wall_clear, "idx": wall_clear_xf.size(), "xf": wxf}
				wall_clear_xf.append(wxf)
			else:
				if vis >= 2:
					(b_wall_los[bi] as Array[Transform3D]).append(wxf)
					(b_wall_los_k[bi] as Array[Vector2i]).append(key)
				else:
					(b_wall_fog[bi] as Array[Transform3D]).append(wxf)
					(b_wall_fog_k[bi] as Array[Vector2i]).append(key)
				wall_cap_xf.append(Transform3D(Basis.IDENTITY, wp + Vector3(0.0, wall_cap_y, 0.0)))

			if scan_torches and hf != "wall_grate" and hf != "wall_clear" and not _wall_torches.has(key):
				var adj := _find_best_torch_wall_dir(gx, gy)
				if adj != Vector2i.ZERO:
					full_wall_candidates.append({
						"key": key,
						"wp": wp,
						"adj": adj,
						"vis": vis,
					})
			_sync_feature_prop(key, hf, vis)
		else:
			if fp_mode:
				(b_ceil[bi] as Array[Transform3D]).append(Transform3D(ceil_basis, wp + Vector3(0.0, WALL_H_FP, 0.0)))
				# 山洞、苔藓与寒冰洞窟洞顶倒挂钟乳石/冰棱（第一人称抬头震撼立体感）
				if (bi == BiomeKit.BIOME_CAVE or bi == BiomeKit.BIOME_MOSS or bi == BiomeKit.BIOME_ICE) and (hhash % 3 == 0):
					var ox := float((gx * 31 + gy * 17) % 10 - 5) * 0.11
					var oz := float((gx * 19 + gy * 41) % 10 - 5) * 0.11
					var sh := 0.42 + float(hhash % 7) * 0.08
					var sr := 0.55 + float((hhash >> 2) % 5) * 0.12
					deco_stal_xf.append(Transform3D(Basis(Vector3.UP, rot_q).scaled(Vector3(sr, sh, sr)), wp + Vector3(ox, WALL_H_FP + 0.02, oz)))
			if hf == "water_deep" or hf == "sea_edge":
				water_xf.append(Transform3D(Basis.IDENTITY, wp + Vector3(0.0, -0.14, 0.0)))
			elif hf == "water_shallow":
				water_shallow_xf.append(Transform3D(Basis.IDENTITY, wp + Vector3(0.0, -0.04, 0.0)))
			elif hf == "lava" or hf == "lava_edge":
				lava_xf.append(Transform3D(Basis.IDENTITY, wp + Vector3(0.0, -0.10, 0.0)))
			elif hf == "stairs_down" or hf == "branch_down":
				# 下层楼梯自带真实下沉井道，镂空该格地板以便 6 级石阶真实向下延伸
				pass
			else:
				if bi == BiomeKit.BIOME_BRICK:
					var b0 := Basis(Vector3.UP, rot_q).scaled(Vector3(0.50, 1.0, 0.50))
					var fxf0 := Transform3D(b0, wp)
					if vis >= 2:
						(b_floor_los[0] as Array[Transform3D]).append(fxf0)
						(b_floor_los_k[0] as Array[Vector2i]).append(key)
					else:
						(b_floor_fog[0] as Array[Transform3D]).append(fxf0)
						(b_floor_fog_k[0] as Array[Vector2i]).append(key)
					if not _is_mobile_perf:
						if ((gx * 19 + gy * 43) & 3) == 0:
							puddle_xf.append(Transform3D(b0, wp + Vector3(0.0, 0.004, 0.0)))
						mortar_xf.append(Transform3D(b0, wp + Vector3(0.0, -0.022, 0.0)))
				else:
					var fb := Basis(Vector3.UP, rot_q)
					var fxf := Transform3D(fb, wp + Vector3(0.0, 0.001, 0.0))
					if vis >= 2:
						(b_floor_los[bi] as Array[Transform3D]).append(fxf)
						(b_floor_los_k[bi] as Array[Vector2i]).append(key)
					else:
						(b_floor_fog[bi] as Array[Transform3D]).append(fxf)
						(b_floor_fog_k[bi] as Array[Vector2i]).append(key)

				# 贴墙角放置生态 3D 装饰（不挡路中心，绝不堵门/楼梯！）
				if hf == "floor" and (hhash % 2 == 0):
					var wall_d := _find_adj_wall_dir(gx, gy)
					if wall_d != Vector2i.ZERO:
						var edge_p := wp + Vector3(float(wall_d.x) * (TILE * 0.42), 0.0, float(wall_d.y) * (TILE * 0.42))
						var side_off := float(((hhash >> 3) % 5) - 2) * 0.16
						edge_p += Vector3(float(-wall_d.y) * side_off, 0.0, float(wall_d.x) * side_off)
						if bi == BiomeKit.BIOME_CAVE:
							var rs := 0.55 + float(hhash % 4) * 0.18
							deco_rock_xf.append(Transform3D(Basis(Vector3.UP, rot_q).scaled(Vector3(rs, rs * (0.75 + float(hhash % 3) * 0.35), rs)), edge_p))
						elif bi == BiomeKit.BIOME_MOSS:
							if hhash % 4 == 0:
								var ms := 0.72 + float(hhash % 3) * 0.22
								deco_mush_xf.append(Transform3D(Basis(Vector3.UP, rot_q).scaled(Vector3(ms, ms, ms)), edge_p))
							else:
								var rs2 := 0.42 + float(hhash % 3) * 0.14
								deco_rock_xf.append(Transform3D(Basis(Vector3.UP, rot_q).scaled(Vector3(rs2, rs2 * 0.55, rs2)), edge_p))
						elif bi == BiomeKit.BIOME_ORC and (hhash % 4 == 0):
							deco_timber_xf.append(Transform3D(Basis(Vector3.UP, rot_q).scaled(Vector3(1.0, wall_scale_y, 1.0)), edge_p))
						elif (bi == BiomeKit.BIOME_CRYPT or bi == BiomeKit.BIOME_VAULT or bi == BiomeKit.BIOME_ZOT or bi == BiomeKit.BIOME_HELL) and (hhash % 4 == 0):
							deco_pillar_xf.append(Transform3D(Basis(Vector3.UP, rot_q).scaled(Vector3(1.0, wall_scale_y, 1.0)), edge_p))
						elif bi == BiomeKit.BIOME_ICE and (hhash % 3 == 0):
							var rsi := 0.48 + float(hhash % 3) * 0.16
							deco_rock_xf.append(Transform3D(Basis(Vector3.UP, rot_q).scaled(Vector3(rsi, rsi * 1.15, rsi)), edge_p))

			_sync_feature_prop(key, hf, vis)

	for bi in range(BiomeKit.BIOME_COUNT):
		_upload_mm_tracked(_mm_b_floor_los[bi], b_floor_los[bi], b_floor_los_k[bi], 0, bi, true)
		_upload_mm_tracked(_mm_b_floor_fog[bi], b_floor_fog[bi], b_floor_fog_k[bi], 0, bi, false)
		_upload_mm_tracked(_mm_b_wall_los[bi], b_wall_los[bi], b_wall_los_k[bi], 1, bi, true)
		_upload_mm_tracked(_mm_b_wall_fog[bi], b_wall_fog[bi], b_wall_fog_k[bi], 1, bi, false)
		_upload_mm(_mm_b_ceil[bi], b_ceil[bi])
		_mm_b_ceil[bi].visible = fp_mode and not (b_ceil[bi] as Array).is_empty()

	_upload_mm(_mm_mortar, mortar_xf)
	_upload_mm(_mm_puddle, puddle_xf)
	_upload_mm(_mm_wall_cap_all, wall_cap_xf)
	_upload_mm(_mm_wall_metal, wall_metal_xf)
	_upload_mm(_mm_wall_crystal, wall_crystal_xf)
	_upload_mm(_mm_wall_clear, wall_clear_xf)
	_upload_mm(_mm_wall_cut_los, empty_xf)
	_upload_mm(_mm_wall_cut_cap, empty_xf)
	_upload_mm(_mm_water, water_xf)
	_upload_mm(_mm_water_shallow, water_shallow_xf)
	_upload_mm(_mm_lava, lava_xf)
	_basin.rebuild(lava_xf,water_xf,water_shallow_xf)
	_upload_mm(_mm_deco_stalactite, deco_stal_xf)
	_mm_deco_stalactite.visible = fp_mode and not deco_stal_xf.is_empty()
	_upload_mm(_mm_deco_rock, deco_rock_xf)
	_upload_mm(_mm_deco_mushroom, deco_mush_xf)
	_upload_mm(_mm_deco_timber, deco_timber_xf)
	_upload_mm(_mm_deco_pillar, deco_pillar_xf)

	if scan_torches:
		_walls_added = false
		_sync_wall_torches(full_wall_candidates, cutaway_walls)
	else:
		# 仅同步已有火把的 vis，绝不重跑全层候选扫描与间距排序！
		for wk in _wall_torches.keys():
			var td: Dictionary = _wall_torches[wk]
			td["vis"] = int(cells.get(wk, {}).get("hv", 0))
	_sync_wall_marks_visibility(cutaway_walls)
	if _vault:
		_vault.rebuild()
		_basin.survey(_vault)
	_torch_sort_cd = 0.0
	_update_torch_pool(0.0)
	if _stair_arrival_face_pending and _hero_initialized:
		_stair_arrival_face_pending = false
		if _prop_nodes.has(_dcss_grid):
			var sp: Dictionary = _prop_nodes[_dcss_grid]
			var skind := str(sp.get("kind", ""))
			if skind in ["stairs_down", "branch_down", "stairs_up", "branch_up"]:
				var st := _get_stair_progress(_dcss_grid, _hero_world_pos)
				if bool(st.get("ok", false)):
					var su := float(st["u"])
					var sy := (-1.32 * su) if (skind == "stairs_down" or skind == "branch_down") else (1.08 * su)
					_hero_world_pos.y = sy
					_hero_target_pos.y = sy
					if _hero_root:
						_hero_root.position.y = sy
				if is_first_person() and not camera_locked:
					var open_yaw := deg_to_rad(float(sp.get("yaw_deg", 0.0)))
					_fp_goal_yaw = wrapf(open_yaw + PI, -PI, PI)
					_fp_yaw = _fp_goal_yaw
					_update_camera(1.0)


func _find_adj_wall_dir(gx: int, gy: int) -> Vector2i:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nhf := str(cells.get(Vector2i(gx + d.x, gy + d.y), {}).get("hf", ""))
		if _is_wall_feat(nhf) and nhf != "wall_grate":
			return d
	return Vector2i.ZERO


func _find_best_torch_wall_dir(gx: int, gy: int) -> Vector2i:
	# 确定性朝向（不随镜头旋转乱跳），并允许在整层预下发走廊（hv==0）提前挂好实体火把！
	for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		var nc: Dictionary = cells.get(Vector2i(gx + d.x, gy + d.y), {})
		var nhf := str(nc.get("hf", "unseen"))
		if nhf != "unseen" and _is_walkable_feat(nhf) and not nhf.begins_with("door_") and nhf != "water_deep" and nhf != "sea_edge" and nhf != "lava" and nhf != "lava_edge":
			return d
	return Vector2i.ZERO


func _torch_bucket_of(wk: Vector2i) -> Vector2i:
	return Vector2i(floori(float(wk.x) / 3.0), floori(float(wk.y) / 3.0))


func _has_nearby_active_torch(wk: Vector2i, wp: Vector3, min_sq: float) -> bool:
	var bk := _torch_bucket_of(wk)
	for by in range(bk.y - 1, bk.y + 2):
		for bx in range(bk.x - 1, bk.x + 2):
			var arr = _torch_buckets.get(Vector2i(bx, by), null)
			if arr == null:
				continue
			for ek in arr:
				var etd: Dictionary = _wall_torches[ek]
				if bool(etd["active"]) and (etd["wall_wp"] as Vector3).distance_squared_to(wp) < min_sq:
					return true
	return false


func _sync_wall_torches(candidates: Array[Dictionary], cutaway_walls: Dictionary) -> void:
	for wk in _wall_torches.keys():
		var td: Dictionary = _wall_torches[wk]
		var cell_d: Dictionary = cells.get(wk, {})
		td["vis"] = int(cell_d.get("hv", 0))
		td["active"] = (str(cell_d.get("hf", "unseen")) != "unseen")

	if not candidates.is_empty():
		var min_spacing_sq := (TILE * 2.55) * (TILE * 2.55)
		for cand in candidates:
			var wk: Vector2i = cand["key"]
			if _wall_torches.has(wk):
				continue
			var wp: Vector3 = cand["wp"]
			if _has_nearby_active_torch(wk, wp, min_spacing_sq):
				continue
			_register_wall_torch(wk, wp, cand["adj"], int(cand["vis"]))

	# Moonvault provides a moving fill light. A second, player-relative
	# sconce pass would replace fixed wall panels every time a save is loaded.
	if RealmKit.supports(current_branch):
		return
	var near_cnt := 0
	var near_r2 := (TILE * 3.8) * (TILE * 3.8)
	for wk in _wall_torches.keys():
		var td: Dictionary = _wall_torches[wk]
		if bool(td["active"]) and (td["flame_pos"] as Vector3).distance_squared_to(_hero_world_pos) < near_r2:
			near_cnt += 1
	if near_cnt < 2 and not candidates.is_empty():
		var sorted_near := candidates.duplicate()
		sorted_near.sort_custom(func(a, b):
			return (a["wp"] as Vector3).distance_squared_to(_hero_world_pos) < (b["wp"] as Vector3).distance_squared_to(_hero_world_pos)
		)
		var loose_sq := (TILE * 1.6) * (TILE * 1.6)
		for cand in sorted_near:
			if near_cnt >= 2:
				break
			var wk: Vector2i = cand["key"]
			if _wall_torches.has(wk):
				continue
			var wp: Vector3 = cand["wp"]
			if not _has_nearby_active_torch(wk, wp, loose_sq):
				_register_wall_torch(wk, wp, cand["adj"], int(cand["vis"]))
				near_cnt += 1


func _make_torch_fixture() -> Dictionary:
	var holder := Node3D.new()
	holder.visible = false
	_torches_root.add_child(holder)

	const TS := 1.65
	var sconce := _spawn_glb("res://assets/pbr_kit/env/wall_torch_sconce.glb", Vector3(0.0, -2.27 * TS, 0.096 * TS), 0.0, Vector3(TS, TS, TS), holder)
	_style_torch_sconce(sconce)

	var torch_node := _find_node_by_name(sconce, "torch") as Node3D
	var flame_nodes: Array[Node3D] = []
	if torch_node != null:
		for ch in torch_node.find_children("*", "Node3D", true, false):
			var cnm := ch.name.to_lower()
			if (cnm.contains("flame") or cnm.contains("ember")) and (ch as Node3D).visible:
				flame_nodes.append(ch as Node3D)

	# 砍断后留在空铁托架里的焦黑断木茬（共享唯一网格与材质，平时隐藏）
	if _mesh_torch_stub == null:
		_mesh_torch_stub = CylinderMesh.new()
		_mesh_torch_stub.top_radius = 0.028
		_mesh_torch_stub.bottom_radius = 0.036
		_mesh_torch_stub.height = 0.16
		_mesh_torch_stub.radial_segments = 7
	if _mat_torch_stub == null:
		_mat_torch_stub = StandardMaterial3D.new()
		_mat_torch_stub.albedo_color = Color(0.16, 0.11, 0.08)
		_mat_torch_stub.roughness = 0.94
	var stub := MeshInstance3D.new()
	stub.mesh = _mesh_torch_stub
	stub.material_override = _mat_torch_stub
	stub.position = Vector3(0.0, 0.0, 0.18)
	stub.rotation_degrees.x = 18.0
	stub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stub.visible = false
	holder.add_child(stub)

	var ap := _find_anim_player(sconce)
	if ap:
		ap.active = false
		for a in ap.get_animation_list():
			var anim := ap.get_animation(a)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
			ap.play(a)
			break
	return {"node":holder, "torch_node":torch_node, "flame_nodes":flame_nodes, "stub_node":stub, "ap":ap}


func _bind_wall_torch(wk: Vector2i, td: Dictionary) -> void:
	var fixture: Dictionary = _free_sconces.pop_back() if not _free_sconces.is_empty() else _make_torch_fixture()
	var holder: Node3D = fixture.node
	td["node"] = holder
	td["fixture"] = fixture
	var adj: Vector2i = td.adj
	var ratio: float = _vault.sconce_height(td) if _vault else 1.0
	holder.position = td.wall_wp + Vector3(float(adj.x) * (TILE * 0.50), 1.24 * ratio, float(adj.y) * (TILE * 0.50))
	holder.rotation.y = atan2(float(adj.x), float(adj.y))
	holder.scale.y = ratio
	_apply_wall_torch_visual(td)
	var ap: AnimationPlayer = fixture.ap
	if ap and ap.current_animation != &"":
		ap.seek(fmod(absf(float(wk.x * 13 + wk.y * 29)) * 0.37, maxf(0.2, ap.current_animation_length)), true)
	holder.visible = true


func _release_wall_torch(td: Dictionary) -> void:
	var fixture: Dictionary = td["fixture"]
	fixture.node.visible = false
	if fixture.ap:
		fixture.ap.active = false
	td["node"] = null
	td.erase("fixture")
	_free_sconces.append(fixture)


func _register_wall_torch(wk: Vector2i, wall_wp: Vector3, adj: Vector2i, vis: int) -> void:
	var adj_v := Vector3(float(adj.x), 0.0, float(adj.y))
	var flame_world := wall_wp + Vector3(adj_v.x * (TILE * 0.50 + 0.24), 1.50, adj_v.z * (TILE * 0.50 + 0.24))
	var light_world := wall_wp + Vector3(adj_v.x * (TILE * 0.50 + 0.36), 1.58, adj_v.z * (TILE * 0.50 + 0.36))

	var tkey := "%d,%d" % [wk.x, wk.y]
	var saved_state := _get_saved_torch_state(tkey)
	var td := {
		"node": null,
		"wall_wp": wall_wp,
		"flame_pos": flame_world,
		"light_pos": light_world,
		"adj": adj,
		"phase": float((wk.x * 31 + wk.y * 57) & 63) * 0.19,
		"vis": vis,
		"active": true,
		"state": saved_state, # lit / out / taken / cut
		"tkey": tkey,
		"smoke_t": 0.0,
		"smoke_acc": 0.0,
		"energy_mul": 1.0,
	}
	_wall_torches[wk] = td
	var bk := _torch_bucket_of(wk)
	if not _torch_buckets.has(bk):
		_torch_buckets[bk] = []
	(_torch_buckets[bk] as Array).append(wk)


func _style_torch_sconce(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var nm := mi.name.to_lower()
		# 单把火把原含 13 个子网格（5 个半透明火焰 + 3 个火星 + 3 个焰心），手机端保留主焰心/主火焰/1 颗火星/木柄/托架（5 个 Draw Call，省 62% 且火苗依然跳动！）
		if _is_mobile_perf and (nm.contains("ember-1") or nm.contains("ember-2") or nm.contains("flame-body-2") or nm.contains("flame-body-3") or nm.contains("flame-body-4") or nm.contains("flame-core-1") or nm.contains("flame-core-2")):
			mi.visible = false
			return
		var mesh := mi.mesh
		if mesh:
			var mat := _mat_torch_wood
			if nm.contains("flame-core"):
				mat = _mat_torch_core
			elif nm.contains("flame-body"):
				mat = _mat_torch_body
			elif nm.contains("ember"):
				mat = _mat_torch_ember
			elif nm.contains("bracket"):
				mat = _mat_torch_bracket
			for s in range(mesh.get_surface_count()):
				mi.set_surface_override_material(s, mat)
	for ch in node.get_children():
		_style_torch_sconce(ch)


func _prewarm_assets_and_shaders() -> void:
	# 启动时一次性预加载高频 3D 场景与预热 5 套生态着色器，防止跑图切换生态或遇火把时首次卡顿！
	for p in [
		"res://assets/pbr_kit/env/wall_torch_sconce.glb",
		"res://assets/pbr_kit/env/door_oak_leaf.glb",
		"res://assets/pbr_kit/env/stairs_stone.glb",
		"res://assets/pbr_kit/env/bones_rubble.glb",
		"res://assets/pbr_kit/env/gold_hoard.glb",
		"res://assets/pbr_kit/env/potion_emerald.glb",
		"res://assets/pbr_kit/env/tree_gnarled_3d.glb",
	]:
		if not _scene_cache.has(p) and ResourceLoader.exists(p):
			_scene_cache[p] = load(p)
	var tiny := Transform3D(Basis.IDENTITY.scaled(Vector3(0.0005, 0.0005, 0.0005)), Vector3(0.0, -50.0, 0.0))
	var warm_arr: Array[Transform3D] = [tiny]
	for bi in range(1, BiomeKit.BIOME_COUNT):
		_upload_mm(_mm_b_floor_los[bi], warm_arr)
		_upload_mm(_mm_b_floor_fog[bi], warm_arr)
		_upload_mm(_mm_b_wall_los[bi], warm_arr)
		_upload_mm(_mm_b_wall_fog[bi], warm_arr)
	for dm in [_mm_deco_rock, _mm_deco_mushroom, _mm_deco_timber, _mm_deco_pillar, _mm_wall_metal, _mm_wall_crystal, _mm_wall_clear]:
		if dm:
			_upload_mm(dm, warm_arr)


func _upload_mm(mmi: MultiMeshInstance3D, xforms: Array[Transform3D]) -> void:
	var mm := mmi.multimesh
	var n := xforms.size()
	if n > mm.instance_count:
		mm.instance_count = maxi(n, maxi(mm.instance_count * 2, 16))
	if n == 0:
		mm.visible_instance_count = 0
		mmi.visible = false
		return
	var mn := Vector3(1e9, 1e9, 1e9)
	var mx := Vector3(-1e9, -1e9, -1e9)
	for i in range(n):
		var xf := xforms[i]
		mm.set_instance_transform(i, xf)
		var o := xf.origin
		if o.x < mn.x: mn.x = o.x
		if o.y < mn.y: mn.y = o.y
		if o.z < mn.z: mn.z = o.z
		if o.x > mx.x: mx.x = o.x
		if o.y > mx.y: mx.y = o.y
		if o.z > mx.z: mx.z = o.z
	mm.visible_instance_count = n
	var pad := Vector3(TILE, WALL_H_FP + 1.0, TILE)
	mmi.custom_aabb = AABB(mn - pad, (mx - mn) + pad * 2.0)
	mmi.visible = true


func _upload_mm_tracked(mmi: MultiMeshInstance3D, xforms: Array[Transform3D], keys: Array[Vector2i], kind: int, bi: int, is_los: bool) -> void:
	var mm := mmi.multimesh
	var n := xforms.size()
	if n > mm.instance_count:
		mm.instance_count = maxi(n + 64, maxi(mm.instance_count * 2, 64))
	var kcopy: Array[Vector2i] = keys.duplicate()
	if n == 0:
		mm.visible_instance_count = 0
		mmi.visible = false
	else:
		var mn := Vector3(1e9, 1e9, 1e9)
		var mx := Vector3(-1e9, -1e9, -1e9)
		for i in range(n):
			var xf := xforms[i]
			mm.set_instance_transform(i, xf)
			_tile_vis_slot[kcopy[i]] = {"kind": kind, "bi": bi, "los": is_los, "idx": i, "xf": xf}
			var o := xf.origin
			if o.x < mn.x: mn.x = o.x
			if o.y < mn.y: mn.y = o.y
			if o.z < mn.z: mn.z = o.z
			if o.x > mx.x: mx.x = o.x
			if o.y > mx.y: mx.y = o.y
			if o.z > mx.z: mx.z = o.z
		mm.visible_instance_count = n
		var pad := Vector3(TILE, WALL_H_FP + 1.0, TILE)
		mmi.custom_aabb = AABB(mn - pad, (mx - mn) + pad * 2.0)
		mmi.visible = true
	_mm_tracked[mmi.get_instance_id()] = {"mmi": mmi, "keys": kcopy, "count": n, "cap": mm.instance_count}


func _get_vis_mm(kind: int, bi: int, is_los: bool) -> MultiMeshInstance3D:
	if kind == 0:
		return _mm_b_floor_los[bi] if is_los else _mm_b_floor_fog[bi]
	return _mm_b_wall_los[bi] if is_los else _mm_b_wall_fog[bi]


func _flush_dirty_vis_cells() -> void:
	# 走路跨格视野 (hv>=2) 变化时，仅对真正翻转的几十个格做 O(1) 尾部交换，零整层扫描、零 GPU 缓冲重分配！
	var batch := _dirty_vis_keys.keys()
	_basin.sync(batch)
	if _vault: _vault.sync_visibility(batch)
	_dirty_vis_keys.clear()
	var pad := Vector3(TILE, WALL_H_FP + 1.0, TILE)
	var torch_vis_changed := false
	for raw_k in batch:
		var key: Vector2i = raw_k
		var hv := int(cells.get(key, {}).get("hv", 0))
		if _wall_torches.has(key):
			var td: Dictionary = _wall_torches[key]
			td["vis"] = hv
			if (td["light_pos"] as Vector3).distance_squared_to(_hero_world_pos) < 576.0:
				torch_vis_changed = true
		if not _tile_vis_slot.has(key):
			continue
		var slot: Dictionary = _tile_vis_slot[key]
		var want_los := (hv >= 2)
		var old_los := bool(slot["los"])
		if old_los == want_los:
			continue
		var kind := int(slot["kind"])
		var bi := int(slot["bi"])
		var old_mmi := _get_vis_mm(kind, bi, old_los)
		var new_mmi := _get_vis_mm(kind, bi, want_los)
		var old_id := old_mmi.get_instance_id()
		var new_id := new_mmi.get_instance_id()
		if not _mm_tracked.has(old_id) or not _mm_tracked.has(new_id):
			_geometry_dirty = true
			return

		# 1. 从旧 MultiMesh O(1) 交换移除
		var orec: Dictionary = _mm_tracked[old_id]
		var oidx := int(slot["idx"])
		var last_idx := int(orec["count"]) - 1
		var okeys: Array[Vector2i] = orec["keys"]
		if oidx != last_idx:
			var last_k := okeys[last_idx]
			okeys[oidx] = last_k
			var lslot: Dictionary = _tile_vis_slot[last_k]
			lslot["idx"] = oidx
			old_mmi.multimesh.set_instance_transform(oidx, lslot["xf"] as Transform3D)
		okeys.pop_back()
		orec["count"] = last_idx
		old_mmi.multimesh.visible_instance_count = last_idx
		if last_idx <= 0:
			old_mmi.visible = false

		# 2. 追加到新 MultiMesh（按倍增扩容，平时零重分配）
		var nrec: Dictionary = _mm_tracked[new_id]
		var nidx := int(nrec["count"])
		var ncap := int(nrec["cap"])
		var nkeys: Array[Vector2i] = nrec["keys"]
		var nmm := new_mmi.multimesh
		if nidx >= ncap:
			var new_cap := maxi(nidx + 64, maxi(ncap * 2, 64))
			nmm.instance_count = new_cap
			for j in range(nidx):
				nmm.set_instance_transform(j, _tile_vis_slot[nkeys[j]]["xf"] as Transform3D)
			nrec["cap"] = new_cap
		var xf: Transform3D = slot["xf"]
		nmm.set_instance_transform(nidx, xf)
		nkeys.append(key)
		nrec["count"] = nidx + 1
		nmm.visible_instance_count = nidx + 1
		var o := xf.origin
		if nidx == 0:
			new_mmi.custom_aabb = AABB(o - pad, pad * 2.0)
			new_mmi.visible = true
		else:
			new_mmi.custom_aabb = new_mmi.custom_aabb.expand(o - pad).expand(o + pad)
		slot["los"] = want_los
		slot["idx"] = nidx

	if torch_vis_changed:
		_torch_sort_cd = minf(_torch_sort_cd, 0.14)


func _tint_prop(node: Node, col: Color, em_col: Color = Color.BLACK, em_energy: float = 0.0) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh:
			for s in range(mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				var bm := (mat.duplicate() as StandardMaterial3D) if (mat is StandardMaterial3D) else StandardMaterial3D.new()
				if (mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) != 0 and bm.albedo_texture == null:
					bm.vertex_color_use_as_albedo = true
					bm.vertex_color_is_srgb = false
				bm.albedo_color = bm.albedo_color * col
				if em_energy > 0.001:
					bm.emission_enabled = true
					bm.emission = em_col
					bm.emission_energy_multiplier = em_energy
				mi.set_surface_override_material(s, bm)
	for ch in node.get_children():
		_tint_prop(ch, col, em_col, em_energy)


func _tint_water_only(node: Node, col: Color, em_energy: float = 0.0) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh:
			for s in range(mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				var mn := mat.resource_name.to_lower() if mat else ""
				if mn.contains("water") or mat == _mat_water_shader:
					var wm := StandardMaterial3D.new()
					wm.albedo_color = col
					wm.roughness = 0.14
					wm.metallic = 0.18
					if em_energy > 0.001:
						wm.emission_enabled = true
						wm.emission = col
						wm.emission_energy_multiplier = em_energy
					mi.set_surface_override_material(s, wm)
	for ch in node.get_children():
		_tint_water_only(ch, col, em_energy)


func _add_portal_vortex(parent: Node3D, col: Color, energy: float = 2.4, offset: Vector3 = Vector3.ZERO) -> void:
	# 深色半透明能量幕底 + 高亮漩涡/光核叠加，保留外部石拱写实质感的同时让门内能量一眼可辨
	var bg_m := QuadMesh.new()
	bg_m.size = Vector2(0.74, 1.14)
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bg_mat.albedo_color = Color(col.r * 0.34, col.g * 0.34, col.b * 0.34, 0.68)
	var bg_mi := MeshInstance3D.new()
	bg_mi.mesh = bg_m
	bg_mi.material_override = bg_mat
	bg_mi.position = Vector3(0.0, 0.66, 0.0) + offset
	bg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bg_mi)

	var qm := QuadMesh.new()
	qm.size = Vector2(0.84, 1.24)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = _tex_vfx_orb if _tex_vfx_orb else _tex_vfx_vortex
	mat.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy, 0.96)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.68, 0.01) + offset
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _add_halo_orb(parent: Node3D, pos: Vector3, sz: float, col: Color, energy: float = 1.45) -> void:
	var qm := QuadMesh.new()
	qm.size = Vector2(sz, sz)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_texture = _tex_vfx_orb if _tex_vfx_orb else _tex_vfx_star
	mat.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy, 0.85)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _pick_prop_open_yaw(key: Vector2i) -> float:
	# 优先朝向已知可通行的开阔入口，且背面尽量贴墙（如角落楼梯背靠实墙、正面朝向房间，不面朝墙壁）
	var dirs := [
		[Vector2i(0, 1), 0.0],
		[Vector2i(1, 0), 90.0],
		[Vector2i(0, -1), 180.0],
		[Vector2i(-1, 0), 270.0],
	]
	var best_yaw := 0.0
	var best_score := -999
	for d in dirs:
		var dv: Vector2i = d[0] as Vector2i
		var ng: Vector2i = key + dv
		var nhf := str(cells.get(ng, {}).get("hf", "unseen"))
		var sc := 0
		if nhf != "unseen" and not _is_tile_blocking_walk(ng.x, ng.y):
			sc += 10
			var ng2 := key + dv * 2
			var nhf2 := str(cells.get(ng2, {}).get("hf", "unseen"))
			if nhf2 != "unseen" and not _is_tile_blocking_walk(ng2.x, ng2.y):
				sc += 2
		elif nhf == "unseen":
			sc += 1
		else:
			sc -= 20
		var bg := key - dv
		var bhf := str(cells.get(bg, {}).get("hf", "unseen"))
		if _is_wall_feat(bhf):
			sc += 6
		var perp := Vector2i(-dv.y, dv.x)
		if _is_wall_feat(str(cells.get(key + perp, {}).get("hf", ""))) or _is_wall_feat(str(cells.get(key - perp, {}).get("hf", ""))):
			sc += 2
		if sc > best_score:
			best_score = sc
			best_yaw = float(d[1])
	return best_yaw


func _get_stair_progress(g: Vector2i, wpos: Vector3) -> Dictionary:
	if not _prop_nodes.has(g):
		return {"ok": false}
	var p: Dictionary = _prop_nodes[g]
	var kind := str(p.get("kind", ""))
	if not (kind in ["stairs_down", "branch_down", "stairs_up", "branch_up"]):
		return {"ok": false}
	var dir: Vector3 = p.get("stair_dir", Vector3(0.0, 0.0, -1.0)) as Vector3
	var center := grid_to_world(g.x, g.y)
	var rel := Vector3(wpos.x - center.x, 0.0, wpos.z - center.z)
	var along := rel.dot(dir)
	var u := clampf((along + 0.72) / 1.44, 0.0, 1.0)
	return {"ok": true, "kind": kind, "u": u, "dir": dir, "along": along}


func _get_tile_stand_y(hf: String) -> float:
	if hero_can_fly and (hf == "water_deep" or hf == "lava"):
		return 0.22
	if hf == "water_shallow" and not hero_can_fly:
		return -0.05
	match hf:
		"escape_up":
			return 0.06
		"transporter":
			return 0.05
		_:
			return 0.0


func _make_stair_stone_mat(shade: float, accent_col: Color, emit_strength: float = 0.0, uv_scale: Vector3 = Vector3(1.2, 1.2, 1.2)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(shade, shade * 0.96, shade * 0.90, 1.0)
	mat.roughness = 0.86
	mat.metallic = 0.06
	mat.uv1_scale = uv_scale
	if _mat_wall_los is StandardMaterial3D and (_mat_wall_los as StandardMaterial3D).albedo_texture != null:
		mat.albedo_texture = (_mat_wall_los as StandardMaterial3D).albedo_texture
		mat.normal_enabled = (_mat_wall_los as StandardMaterial3D).normal_enabled
		mat.normal_texture = (_mat_wall_los as StandardMaterial3D).normal_texture
	if emit_strength > 0.001:
		mat.emission_enabled = true
		mat.emission = accent_col * emit_strength
		mat.emission_energy_multiplier = 1.0
	return mat


func _add_stair_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_sunken_stairwell(parent: Node3D, accent_col: Color, is_branch: bool) -> void:
	# 真实 3D 下沉式楼梯井（局部 +Z 为敞开入口，沿 -Z 逐级深入至 y=-1.32m / 井底 -1.72m，与周围 1.80m 地板严丝合缝）
	var curb_mat := _make_stair_stone_mat(0.76, accent_col, 0.05 if is_branch else 0.0, Vector3(1.0, 0.5, 1.0))
	var wall_mat := _make_stair_stone_mat(0.50, accent_col, 0.0, Vector3(1.4, 1.6, 1.4))
	var nosing_mat := _make_stair_stone_mat(0.92, accent_col, 0.24 if is_branch else 0.16, Vector3(1.2, 0.25, 0.4))
	if RealmKit.supports(current_branch) and not is_branch:
		wall_mat.albedo_color = Color("533823")
		curb_mat.albedo_color = Color("897456")
		nosing_mat.emission = Color("eeac69")
		nosing_mat.emission_energy_multiplier = .29
		curb_mat.emission_enabled = true
		curb_mat.emission = Color("cc975c")
		curb_mat.emission_energy_multiplier = .038
	var dark_mat := StandardMaterial3D.new()
	dark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_mat.albedo_color = Color(0.015, 0.012, 0.016, 1.0)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.88)

	# 1. 四周严密石框（左/右/后为 0.10m 矮石槛，前入口 +Z 完全齐平无绊脚槛）
	_add_stair_box(parent, Vector3(0.26, 0.14, 1.80), Vector3(-0.77, 0.03, 0.0), curb_mat)
	_add_stair_box(parent, Vector3(0.26, 0.14, 1.80), Vector3(0.77, 0.03, 0.0), curb_mat)
	_add_stair_box(parent, Vector3(1.28, 0.14, 0.20), Vector3(0.0, 0.03, -0.80), curb_mat)
	_add_stair_box(parent, Vector3(1.28, 0.06, 0.18), Vector3(0.0, -0.026, 0.81), curb_mat)
	# 入口地面微亮下指箭标，清晰提示可直接走下
	_add_stair_box(parent, Vector3(0.20, 0.010, 0.032), Vector3(-0.065, 0.009, 0.80), glow_mat, Vector3(0.0, 35.0, 0.0))
	_add_stair_box(parent, Vector3(0.20, 0.010, 0.032), Vector3(0.065, 0.009, 0.80), glow_mat, Vector3(0.0, -35.0, 0.0))

	# 2. 下沉井道四壁与深暗井底（完全封闭，第一人称走下去绝不穿帮看到地底虚空）
	_add_stair_box(parent, Vector3(0.08, 1.82, 1.62), Vector3(-0.68, -0.88, 0.0), wall_mat)
	_add_stair_box(parent, Vector3(0.08, 1.82, 1.62), Vector3(0.68, -0.88, 0.0), wall_mat)
	_add_stair_box(parent, Vector3(1.38, 1.82, 0.08), Vector3(0.0, -0.88, -0.74), wall_mat)
	_add_stair_box(parent, Vector3(1.38, 1.82, 0.08), Vector3(0.0, -0.88, 0.76), wall_mat)
	_add_stair_box(parent, Vector3(1.48, 0.08, 1.64), Vector3(0.0, -1.76, 0.0), dark_mat)

	# 3. 井底深处幽暗通道门洞与微弱暖光（强化向下纵深感）
	_add_stair_box(parent, Vector3(0.90, 0.86, 0.02), Vector3(0.0, -1.26, -0.69), dark_mat)
	_add_stair_box(parent, Vector3(0.035, 0.86, 0.03), Vector3(-0.465, -1.26, -0.685), nosing_mat)
	_add_stair_box(parent, Vector3(0.035, 0.86, 0.03), Vector3(0.465, -1.26, -0.685), nosing_mat)
	_add_stair_box(parent, Vector3(0.96, 0.045, 0.035), Vector3(0.0, -0.82, -0.685), nosing_mat)
	_add_stair_box(parent, Vector3(0.86, 0.022, 0.08), Vector3(0.0, -1.305, -0.64), glow_mat)

	# 4. 6 级实心逐级下沉石阶（越深越暗 + 亮色阶沿包边，三视/一视/顶视皆清晰分层）
	var step_count := 6
	var span_z := 1.42
	var step_d := span_z / float(step_count)
	var bot_y := -1.72
	for i in range(step_count):
		var zc := 0.72 - step_d * (float(i) + 0.5)
		var top_y := -0.22 * float(i + 1)
		var sh := top_y - bot_y
		var shade := lerpf(0.86, 0.40, float(i) / float(step_count - 1))
		var smat := _make_stair_stone_mat(shade, accent_col, (0.04 * float(i) / 5.0) if is_branch else 0.0, Vector3(1.1, sh * 0.65, 0.45))
		if RealmKit.supports(current_branch) and not is_branch:
			smat.emission_enabled = true
			smat.emission = Color("db9952")
			smat.emission_energy_multiplier = lerpf(.140,.026,i*.20)
		_add_stair_box(parent, Vector3(1.26, sh, step_d), Vector3(0.0, bot_y + sh * 0.5, zc), smat)
		_add_stair_box(parent, Vector3(1.27, 0.026, 0.042), Vector3(0.0, top_y - 0.011, zc + step_d * 0.5 - 0.018), nosing_mat)


func _build_rising_staircase(parent: Node3D, accent_col: Color, is_branch: bool) -> void:
	# 真实 3D 敞开式上行石阶（无中央立柱、无封闭围筒，局部 +Z 为入口，沿 -Z 逐级升至 y=+1.08m）
	var curb_mat := _make_stair_stone_mat(0.74, accent_col, 0.05 if is_branch else 0.0, Vector3(0.4, 0.8, 0.4))
	var nosing_mat := _make_stair_stone_mat(0.96, accent_col, 0.22 if is_branch else 0.14, Vector3(1.1, 0.2, 0.35))
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(accent_col.r, accent_col.g, accent_col.b, 0.86)

	var step_count := 6
	var span_z := 1.46
	var step_d := span_z / float(step_count)
	for i in range(step_count):
		var zc := 0.72 - step_d * (float(i) + 0.5)
		var top_y := 0.18 * float(i + 1)
		var shade := lerpf(0.66, 0.96, float(i) / float(step_count - 1))
		var smat := _make_stair_stone_mat(shade, accent_col, 0.0, Vector3(1.1, top_y * 0.65, 0.45))
		_add_stair_box(parent, Vector3(1.18, top_y, step_d), Vector3(0.0, top_y * 0.5, zc), smat)
		_add_stair_box(parent, Vector3(1.20, 0.024, 0.040), Vector3(0.0, top_y - 0.010, zc + step_d * 0.5 - 0.016), nosing_mat)
		# 两侧阶梯状矮护栏（绝不遮挡身体）
		var ch := top_y + 0.08
		_add_stair_box(parent, Vector3(0.14, ch, step_d + 0.01), Vector3(-0.66, ch * 0.5, zc), curb_mat)
		_add_stair_box(parent, Vector3(0.14, ch, step_d + 0.01), Vector3(0.66, ch * 0.5, zc), curb_mat)
	# 顶部平台与微亮上指提示条
	_add_stair_box(parent, Vector3(1.46, 0.08, 0.14), Vector3(0.0, 1.10, -0.78), curb_mat)
	_add_stair_box(parent, Vector3(0.92, 0.022, 0.08), Vector3(0.0, 1.095, -0.68), glow_mat)
	_add_stair_box(parent, Vector3(0.20, 0.010, 0.032), Vector3(-0.065, 0.010, 0.80), glow_mat, Vector3(0.0, 35.0, 0.0))
	_add_stair_box(parent, Vector3(0.20, 0.010, 0.032), Vector3(0.065, 0.010, 0.80), glow_mat, Vector3(0.0, -35.0, 0.0))


func _build_open_dais(parent: Node3D, rim_col: Color, glow_col: Color, with_bollards: bool, bollard_h: float = 0.44, recessed: bool = false) -> void:
	# 360° 敞开式矮石台：中央完全平坦无立柱无围筒，主角与怪物站立在台面 y=0.06m 上绝不穿模
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = rim_col * Color(0.58, 0.56, 0.54, 1.0)
	stone_mat.roughness = 0.86
	stone_mat.metallic = 0.08
	if _mat_wall_los is StandardMaterial3D and (_mat_wall_los as StandardMaterial3D).albedo_texture != null:
		stone_mat.albedo_texture = (_mat_wall_los as StandardMaterial3D).albedo_texture
		stone_mat.normal_enabled = (_mat_wall_los as StandardMaterial3D).normal_enabled
		stone_mat.normal_texture = (_mat_wall_los as StandardMaterial3D).normal_texture

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = rim_col
	trim_mat.roughness = 0.52
	trim_mat.metallic = 0.35
	trim_mat.emission_enabled = true
	trim_mat.emission = glow_col
	trim_mat.emission_energy_multiplier = 0.28

	var base_m := CylinderMesh.new()
	base_m.top_radius = 0.80
	base_m.bottom_radius = 0.86
	base_m.height = 0.04
	base_m.radial_segments = 16
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = base_m
	base_mi.material_override = stone_mat
	base_mi.position = Vector3(0.0, 0.02, 0.0)
	base_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(base_mi)

	var top_m := CylinderMesh.new()
	top_m.top_radius = 0.64
	top_m.bottom_radius = 0.70
	top_m.height = 0.04
	top_m.radial_segments = 16
	var top_mi := MeshInstance3D.new()
	top_mi.mesh = top_m
	var top_mat := stone_mat.duplicate() as StandardMaterial3D
	if recessed:
		top_mat.albedo_color = Color(0.10, 0.09, 0.10, 1.0)
	top_mi.material_override = top_mat
	top_mi.position = Vector3(0.0, 0.04, 0.0)
	top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(top_mi)

	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.54
	ring_m.outer_radius = 0.62
	ring_m.rings = 24
	ring_m.ring_segments = 10
	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = ring_m
	ring_mi.material_override = trim_mat
	ring_mi.position = Vector3(0.0, 0.062, 0.0)
	ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring_mi)

	var disc_m := QuadMesh.new()
	disc_m.size = Vector2(1.08, 1.08)
	var disc_mat := StandardMaterial3D.new()
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	disc_mat.albedo_texture = _tex_vfx_orb if _tex_vfx_orb else _tex_vfx_vortex
	disc_mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.52)
	var disc_mi := MeshInstance3D.new()
	disc_mi.mesh = disc_m
	disc_mi.material_override = disc_mat
	disc_mi.rotation_degrees.x = -90.0
	disc_mi.position = Vector3(0.0, 0.066, 0.0)
	disc_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(disc_mi)

	if with_bollards:
		# 改用贴台矮式四角符文灯座（高度 0.08m），无论正走还是斜角走过台面边缘都绝不穿擦主角小腿
		var h_low := minf(bollard_h, 0.08)
		var p_m := CylinderMesh.new()
		p_m.top_radius = 0.085
		p_m.bottom_radius = 0.11
		p_m.height = h_low
		p_m.radial_segments = 8
		var cap_m := CylinderMesh.new()
		cap_m.top_radius = 0.055
		cap_m.bottom_radius = 0.07
		cap_m.height = 0.025
		cap_m.radial_segments = 8
		var cap_mat := StandardMaterial3D.new()
		cap_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cap_mat.albedo_color = glow_col
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var px: float = sx * 0.72
				var pz: float = sz * 0.72
				var pm := MeshInstance3D.new()
				pm.mesh = p_m
				pm.material_override = stone_mat
				pm.position = Vector3(px, h_low * 0.5, pz)
				pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(pm)
				var cm := MeshInstance3D.new()
				cm.mesh = cap_m
				cm.material_override = cap_mat
				cm.position = Vector3(px, h_low + 0.012, pz)
				cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				parent.add_child(cm)


func _add_floor_threshold_ring(parent: Node3D, col: Color, pos: Vector3, r_in: float = 0.34, r_out: float = 0.40) -> void:
	var rm := TorusMesh.new()
	rm.inner_radius = r_in
	rm.outer_radius = r_out
	rm.rings = 24
	rm.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	var mi := MeshInstance3D.new()
	mi.mesh = rm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _sync_feature_prop(key: Vector2i, hf: String, vis: int) -> void:
	var want := ""
	if hf == "door_closed" or hf == "door_open":
		want = "door"
	elif hf == "door_clear" or hf == "door_sealed":
		want = hf
	elif hf == "stairs_down" or hf == "stairs_up":
		want = hf
	elif hf in ["branch_down", "branch_up", "escape_up", "shop", "temple", "portal_down", "portal_up", "abyss", "statue", "transporter", "altar", "tree", "trap"]:
		want = hf
	elif hf in ["fountain_blue", "fountain_sparkling", "fountain_blood", "fountain_dry"]:
		want = hf
	elif hf.begins_with("fountain"):
		want = "fountain_blue"
	elif hf == "wall_grate":
		want = "grate"

	var hs := str(cells.get(key, {}).get("hs", ""))
	if _prop_nodes.has(key):
		var cur: Dictionary = _prop_nodes[key]
		if str(cur["kind"]) == want and str(cur.get("sub", "")) == hs:
			if want == "door":
				var now_open := (hf == "door_open")
				if now_open != bool(cur["door_open"]):
					if now_open and not _aud_door.is_empty():
						_play_sfx(_aud_door[randi() % _aud_door.size()], -4.0, randf_range(0.92, 1.06))
					cur["door_open"] = now_open
					if _vault and RealmKit.supports(current_branch):_vault.mark_door(cur.node,now_open)
					_active_doors[key] = true
			elif want in ["stairs_down", "stairs_up", "branch_down", "branch_up"] and key != _hero_grid and key != _dcss_grid:
				var new_yaw := _pick_prop_open_yaw(key)
				if absf(new_yaw - float(cur.get("yaw_deg", -999.0))) > 1.0:
					var h_nd: Node3D = cur["node"]
					if is_instance_valid(h_nd):
						h_nd.rotation_degrees.y = new_yaw
					var yr := deg_to_rad(new_yaw)
					cur["yaw_deg"] = new_yaw
					cur["stair_dir"] = Vector3(-sin(yr), 0.0, -cos(yr))
			return
		var old_n: Node3D = cur["node"]
		if is_instance_valid(old_n):
			old_n.queue_free()
		_prop_nodes.erase(key)

	if want == "":
		return

	var wp := grid_to_world(key.x, key.y)
	var holder := Node3D.new()
	holder.position = wp
	_props_root.add_child(holder)

	var door_piv: Node3D = null
	var is_open := (hf == "door_open")

	match want:
		"door":
			var wall_e := _is_wall_feat(str(cells.get(Vector2i(key.x + 1, key.y), {}).get("hf", "")))
			var wall_w := _is_wall_feat(str(cells.get(Vector2i(key.x - 1, key.y), {}).get("hf", "")))
			var rot_y := 0.0 if (wall_e or wall_w) else 90.0
			holder.rotation_degrees.y = rot_y
			door_piv = Node3D.new()
			door_piv.position = Vector3(-0.66, 0.0, 0.0)
			holder.add_child(door_piv)
			if _vault and RealmKit.supports(current_branch):
				_vault.door(holder, door_piv, is_open)
			else:
				var arch := _spawn_glb("res://assets/pbr_kit/env/wall_open_archway.glb", Vector3.ZERO, 0.0, Vector3.ONE, holder)
				_apply_env_materials(arch, _mat_wall_los)
				var leaf := _spawn_glb("res://assets/pbr_kit/env/door_oak_leaf.glb", Vector3.ZERO, 0.0, Vector3.ONE, door_piv)
				_apply_env_materials(leaf, null)
			if hs == "door_runed" and not is_open:
				_add_runed_door_seal(door_piv, holder)
			door_piv.rotation_degrees.y = 95.0 if is_open else 0.0
		"door_clear", "door_sealed":
			var wall_ec := _is_wall_feat(str(cells.get(Vector2i(key.x + 1, key.y), {}).get("hf", "")))
			var wall_wc := _is_wall_feat(str(cells.get(Vector2i(key.x - 1, key.y), {}).get("hf", "")))
			holder.rotation_degrees.y = 0.0 if (wall_ec or wall_wc) else 90.0
			var arch_c := _spawn_glb("res://assets/pbr_kit/env/wall_open_archway.glb", Vector3.ZERO, 0.0, Vector3.ONE, holder)
			_apply_env_materials(arch_c, _mat_wall_los)
			var cdoor := _spawn_glb("res://assets/pbr_kit/env/prop_cell_door.glb", Vector3(-0.18, 0.06, 0.0), 0.0, Vector3(0.92, 0.84, 1.0), holder)
			_apply_env_materials(cdoor, null)
			if want == "door_clear":
				_tint_prop(cdoor, Color(0.68, 0.88, 1.0), Color(0.24, 0.56, 0.82), 0.14)
				if hs == "door_runed":
					_add_runed_door_seal(holder, holder)
			else:
				_tint_prop(cdoor, Color(0.88, 0.54, 0.36), Color(0.76, 0.22, 0.10), 0.26)
		"stairs_down":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			_build_sunken_stairwell(holder, Color(1.0, 0.72, 0.34), false)
			if _vault and RealmKit.supports(current_branch):
				_vault.light_steps(holder)
		"stairs_up":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			_build_rising_staircase(holder, Color(1.0, 0.90, 0.56), false)
		"branch_down":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			_build_sunken_stairwell(holder, Color(1.0, 0.62, 0.22), true)
		"branch_up":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			_build_rising_staircase(holder, Color(0.46, 0.84, 1.0), true)
		"escape_up":
			# 出生点/地牢出口：敞开式鎏金矮石台 + 四角低矮灯柱，彻底告别把主角关在封闭旋转楼梯柱里的穿模！
			if current_branch != "D":
				_build_open_dais(holder, Color(0.92, 0.84, 0.58), Color(1.0, 0.92, 0.56), true, 0.36, false)
		"shop":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var scol := _shop_theme_color(hs)
			var sp := _spawn_glb("res://assets/pbr_kit/env/prop_portal.glb", Vector3(0.0, 0.0, -0.64), 0.0, Vector3(0.38, 0.42, 0.32), holder)
			_apply_env_materials(sp, null)
			_tint_prop(sp, scol.lerp(Color(0.86, 0.80, 0.70), 0.55))
			_add_portal_vortex(holder, scol, 2.2, Vector3(0.0, 0.0, -0.64))
			var sb := _spawn_glb("res://assets/pbr_kit/env/standing_brazier.glb", Vector3(-0.66, 0.0, -0.44), 0.0, Vector3(0.40, 0.42, 0.40), holder)
			_apply_env_materials(sb, null)
			_add_halo_orb(holder, Vector3(-0.66, 0.52, -0.44), 0.46, scol, 1.35)
			_add_floor_threshold_ring(holder, scol, Vector3(0.0, 0.018, 0.14), 0.32, 0.38)
		"temple":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var tp := _spawn_glb("res://assets/pbr_kit/env/prop_portal.glb", Vector3(0.0, 0.0, -0.64), 0.0, Vector3(0.40, 0.44, 0.32), holder)
			_apply_env_materials(tp, null)
			_tint_prop(tp, Color(0.90, 0.88, 0.82))
			_add_portal_vortex(holder, Color(1.0, 0.95, 0.70), 2.3, Vector3(0.0, 0.0, -0.64))
			_add_floor_threshold_ring(holder, Color(1.0, 0.95, 0.70), Vector3(0.0, 0.018, 0.14), 0.32, 0.38)
		"portal_down":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var pd := _spawn_glb("res://assets/pbr_kit/env/prop_portal.glb", Vector3(0.0, 0.0, -0.64), 0.0, Vector3(0.38, 0.42, 0.32), holder)
			_apply_env_materials(pd, null)
			_tint_prop(pd, Color(0.72, 0.66, 0.82))
			_add_portal_vortex(holder, Color(0.68, 0.34, 1.0), 2.6, Vector3(0.0, 0.0, -0.64))
			_add_floor_threshold_ring(holder, Color(0.68, 0.34, 1.0), Vector3(0.0, 0.018, 0.14), 0.32, 0.38)
		"portal_up":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var pu := _spawn_glb("res://assets/pbr_kit/env/prop_portal.glb", Vector3(0.0, 0.0, -0.64), 180.0, Vector3(0.38, 0.42, 0.32), holder)
			_apply_env_materials(pu, null)
			_tint_prop(pu, Color(0.66, 0.78, 0.84))
			_add_portal_vortex(holder, Color(0.32, 0.88, 1.0), 2.4, Vector3(0.0, 0.0, -0.64))
			_add_floor_threshold_ring(holder, Color(0.32, 0.88, 1.0), Vector3(0.0, 0.018, 0.14), 0.32, 0.38)
		"abyss":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var ab := _spawn_glb("res://assets/pbr_kit/env/prop_portal.glb", Vector3(0.0, 0.0, -0.64), 0.0, Vector3(0.40, 0.44, 0.32), holder)
			_apply_env_materials(ab, null)
			_tint_prop(ab, Color(0.62, 0.48, 0.54))
			_add_portal_vortex(holder, Color(0.98, 0.20, 0.48), 2.6, Vector3(0.0, 0.0, -0.64))
			_add_floor_threshold_ring(holder, Color(0.98, 0.20, 0.48), Vector3(0.0, 0.018, 0.14), 0.32, 0.38)
		"statue":
			var stt := _spawn_glb("res://assets/pbr_kit/env/prop_statue.glb", Vector3.ZERO, float((key.x * 37 + key.y * 83) % 4) * 90.0, Vector3(0.74, 0.74, 0.74), holder)
			_apply_env_materials(stt, null)
		"transporter":
			# 贴地发光符文传送阵（不再用高石头挡在格心穿模）
			var trn := _spawn_glb("res://assets/pbr_kit/env/prop_rune_stone.glb", Vector3.ZERO, 0.0, Vector3(1.18, 0.12, 1.18), holder)
			_apply_env_materials(trn, null)
			_tint_prop(trn, Color(0.54, 0.72, 0.80), Color(0.16, 0.62, 0.84), 0.28)
			_add_floor_threshold_ring(holder, Color(0.28, 0.88, 1.0), Vector3(0.0, 0.062, 0.0), 0.42, 0.48)
		"fountain_blue":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var fn := _spawn_glb("res://assets/pbr_kit/env/fountain_sapphire.glb", Vector3(-0.48, 0.0, -0.48), 0.0, Vector3(0.38, 0.40, 0.38), holder)
			_apply_env_materials(fn, _mat_wall_los)
		"fountain_sparkling":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var fns := _spawn_glb("res://assets/pbr_kit/env/fountain_sapphire.glb", Vector3(-0.48, 0.0, -0.48), 0.0, Vector3(0.38, 0.40, 0.38), holder)
			_apply_env_materials(fns, _mat_wall_los)
			_tint_water_only(fns, Color(0.42, 0.88, 1.0), 0.85)
		"fountain_blood":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var fnb := _spawn_glb("res://assets/pbr_kit/env/fountain_sapphire.glb", Vector3(-0.48, 0.0, -0.48), 0.0, Vector3(0.38, 0.40, 0.38), holder)
			_apply_env_materials(fnb, _mat_wall_los)
			_tint_water_only(fnb, Color(0.58, 0.04, 0.05), 0.25)
		"fountain_dry":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var fnd := _spawn_glb("res://assets/pbr_kit/env/prop_well.glb", Vector3(-0.48, 0.0, -0.48), 0.0, Vector3(0.36, 0.38, 0.36), holder)
			_apply_env_materials(fnd, null)
			_tint_prop(fnd, Color(0.76, 0.74, 0.70))
		"altar":
			holder.rotation_degrees.y = _pick_prop_open_yaw(key)
			var acol := _god_theme_color(hs)
			var al := _spawn_glb("res://assets/pbr_kit/env/altar_gothic.glb", Vector3(0.0, 0.0, -0.62), 0.0, Vector3(0.56, 0.56, 0.42), holder)
			_apply_env_materials(al, _mat_wall_los)
			_tint_prop(al, Color(0.88, 0.86, 0.84).lerp(acol, 0.22), acol, 0.16)
			_add_floor_threshold_ring(holder, acol, Vector3(0.0, 0.020, 0.16), 0.32, 0.40)
			_add_halo_orb(holder, Vector3(0.0, 0.96, -0.58), 0.52, acol, 1.35)
			if _mesh_crown_gem:
				var ag := MeshInstance3D.new()
				ag.mesh = _mesh_crown_gem
				ag.scale = Vector3(1.05, 1.25, 1.05)
				ag.position = Vector3(0.0, 0.98, -0.58)
				ag.rotation_degrees = Vector3(35.0, 45.0, 35.0)
				ag.material_override = _make_unshaded_ring_mat(Color(acol.r, acol.g, acol.b, 0.94))
				ag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(ag)
		"tree":
			# Discovered trees in D are batched with the rest of the canopy.
			if not RealmKit.supports(current_branch):
				var rot_t := float((key.x * 53 + key.y * 97) % 360)
				var scl_t := 0.70 + float((key.x * 19 + key.y * 31) & 3) * 0.03
				var tr := _spawn_glb("res://assets/pbr_kit/env/tree_gnarled_3d.glb", Vector3(0.0, 0.04, 0.0), rot_t, Vector3(scl_t, scl_t * 1.05, scl_t), holder)
				_apply_env_materials(tr, null, true)
		"trap":
			_build_trap_prop(holder, hs)
		"grate":
			var gr := _spawn_glb("res://assets/pbr_kit/env/portcullis_grate.glb", Vector3.ZERO, 0.0, Vector3(0.95, 0.95, 0.95), holder)
			_apply_env_materials(gr, _mat_wall_los)

	var hy_deg := holder.rotation_degrees.y
	var hy_rad := deg_to_rad(hy_deg)
	_prop_nodes[key] = {
		"kind": want,
		"sub": hs,
		"node": holder,
		"door_pivot": door_piv,
		"door_open": is_open,
		"door_ang": 95.0 if is_open else 0.0,
		"yaw_deg": hy_deg,
		"stair_dir": Vector3(-sin(hy_rad), 0.0, -cos(hy_rad)),
	}


func _sync_item_prop(key: Vector2i, hi: Variant, vis: int) -> void:
	if typeof(hi) != TYPE_DICTIONARY or vis <= 0:
		_retire_settled_at(key)
		if _item_nodes.has(key):
			var old_nd: Node3D = _item_nodes[key]["node"]
			if is_instance_valid(old_nd):
				old_nd.queue_free()
			_item_nodes.erase(key)
		return

	# A marker remains available on the chart. Keep its 3D glow inside LOS.
	if not _is_remains(hi):
		if _item_nodes.has(key):
			_item_nodes[key].node.visible = vis >= 2
		if vis < 2:
			return
	var cls := int(hi.get("c", 0))
	var nm := str(hi.get("n", "")).to_lower()
	var is_id := bool(hi.get("id", false))
	var is_art := is_id and bool(hi.get("art", false))
	var is_un := is_id and bool(hi.get("un", false))
	var sheen:=GearInfo.sheen(cls,nm) if is_id else 0.
	var icol := int(hi.get("col", 7))
	var sig := "%d_%s_%d%d%d_%d" % [cls, nm, 1 if is_id else 0, 1 if is_art else 0, 1 if is_un else 0, icol]
	if _item_nodes.has(key) and _item_nodes[key]["sig"] == sig:
		return
	_retire_settled_at(key)
	if _item_nodes.has(key):
		var old_nd: Node3D = _item_nodes[key]["node"]
		if is_instance_valid(old_nd):
			old_nd.queue_free()
		_item_nodes.erase(key)

	var wp := grid_to_world(key.x, key.y)
	var holder := Node3D.new()
	holder.position = wp
	_props_root.add_child(holder)

	var yaw_deg := float((key.x * 71 + key.y * 43) % 360)

	# 严格对照 DCSS 0.34.1 object-class-type.h (TAG_MAJOR_VERSION==34):
	# 0=武器, 1=投射物, 2=护甲, 3=魔杖, 5=卷轴, 6=饰品, 7=药水, 8=魔法书, 9=法杖, 12=尸体/骸骨, 13=金币
	var is_corpse := _is_remains(hi)
	if is_corpse:
		# Item updates and the death effect can arrive in either order.
		if _has_corpse_near(wp, 1.15) or _awaiting_fall(key):
			_item_nodes[key] = {"sig": sig, "node": holder}
			return
		var orig_nm := str(hi.get("n", ""))
		var c_sym := _guess_sym_from_corpse_name(orig_nm)
		if c_sym != "":
			_spawn_settled_corpse(wp, deg_to_rad(yaw_deg), c_sym, orig_nm, int(abs(key.x * 131 + key.y * 59)))
		else:
			_make_blood_stain_quad(0.95, Color(0.26, 0.03, 0.025, 0.68), holder, Vector3(0.0, 0.012, 0.0))
			var bones := _spawn_glb("res://assets/pbr_kit/env/bones_rubble.glb", Vector3(0.0, 0.0, 0.0), yaw_deg, Vector3(0.54, 0.54, 0.54), holder)
			_apply_env_materials(bones, null)
		_item_nodes[key] = {"sig": sig, "node": holder}
		return

	var sh := _make_contact_shadow_quad(0.72, 0.72, 0.44, holder)
	sh.position = Vector3(0.0, 0.012, 0.0)

	if cls == 13: # OBJ_GOLD
		var g := _spawn_glb("res://assets/pbr_kit/env/gold_hoard.glb", Vector3.ZERO, yaw_deg, Vector3(0.65, 0.65, 0.65), holder)
		_apply_env_materials(g, null)
	elif cls == 7: # OBJ_POTIONS (按 DCSS 原版 16 色精准染瓶，一眼区分各种未鉴定药水！)
		var p := _spawn_glb("res://assets/pbr_kit/env/potion_emerald.glb", Vector3.ZERO, yaw_deg, Vector3(0.88, 0.88, 0.88), holder)
		_apply_env_materials(p, null)
		var pcol := _dcss_ansi_color(icol)
		_tint_prop(p, pcol, pcol, 0.72)
	elif cls in [0,1,2,3,6,9]:
		var item:=HeroWeaponCatalog.display_spec(cls,nm)
		if not item.is_empty():
			var detail:=_spawn_glb(item.path,Vector3.ZERO,0.,Vector3.ONE,holder)
			HeroWeaponCatalog.Armory.lay_down(detail,item.path,yaw_deg,item.scale)
			_apply_loot_materials(detail,item.metal,item.rough)
			if sheen>0.:_glaze(detail,sheen*.78)
	elif cls == 5: # OBJ_SCROLLS (符文卷轴石/卷轴，按原版颜色区分)
		var sc := _spawn_glb("res://assets/pbr_kit/loot/loot_scroll_stone.glb", Vector3.ZERO, yaw_deg, Vector3(0.42, 0.42, 0.42), holder)
		_apply_loot_materials(sc, 0.08, 0.68)
		if icol != 7 and icol != 15:
			var scol_i := _dcss_ansi_color(icol)
			_tint_prop(sc, Color(0.92, 0.88, 0.82).lerp(scol_i, 0.32), scol_i, 0.14)
	elif cls == 8: # OBJ_BOOKS
		var bk := _spawn_glb("res://assets/pbr_kit/loot/loot_scroll_stone.glb", Vector3.ZERO, yaw_deg, Vector3(0.54, 0.46, 0.54), holder)
		_apply_loot_materials(bk, 0.14, 0.60)
	elif cls == 10 or cls == 15: # OBJ_ORBS (10) / OBJ_RUNES (15)
		var rs := _spawn_glb("res://assets/pbr_kit/env/prop_rune_stone.glb", Vector3.ZERO, yaw_deg, Vector3(0.72, 0.72, 0.72) if cls == 10 else Vector3(0.62, 0.62, 0.62), holder)
		_apply_env_materials(rs, null)
		if cls == 10:
			_tint_prop(rs, Color(0.72, 0.56, 0.86), Color(0.64, 0.24, 0.86), 0.28)
			_add_halo_orb(holder, Vector3(0.0, 0.58, 0.0), 0.92, Color(0.88, 0.42, 1.0), 1.65)
		else:
			_tint_prop(rs, Color(0.86, 0.74, 0.46), Color(0.84, 0.62, 0.14), 0.24)
			_add_halo_orb(holder, Vector3(0.0, 0.48, 0.0), 0.76, Color(1.0, 0.82, 0.24), 1.45)
	else: # 真正可拾取的奇物/护符/宝石小匣
		var ch := _spawn_glb("res://assets/pbr_kit/loot/loot_chest.glb", Vector3.ZERO, yaw_deg, Vector3(0.46, 0.46, 0.46), holder)
		_apply_loot_materials(ch, 0.26, 0.60)

	# 神器/附魔/未鉴定 3D 地面光环（不遮挡本体，一眼认出高价值掉落）
	if is_art:
		_add_floor_threshold_ring(holder, Color(1.0, 0.84, 0.22), Vector3(0.0, 0.022, 0.0), 0.28, 0.35)
		_add_halo_orb(holder, Vector3(0.0, 0.36, 0.0), 0.56, Color(1.0, 0.84, 0.26), 1.35)
	elif sheen>0.:
		_add_floor_threshold_ring(holder,Color("50ecd7"),Vector3(0.,.021,0.),.332,.358)
		_add_halo_orb(holder,Vector3(0.,.16,0.),.61,Color(.29,1.,.91),.65+sheen*.33)
	elif is_un:
		_add_floor_threshold_ring(holder, Color(0.48, 0.82, 1.0), Vector3(0.0, 0.020, 0.0), 0.24, 0.30)
		_add_halo_orb(holder, Vector3(0.0, 0.28, 0.0), 0.38, Color(0.48, 0.82, 1.0), 1.05)
	elif (not is_id) and (cls in [5, 6, 7]):
		if cls == 7:
			var prc := _dcss_ansi_color(icol)
			_add_floor_threshold_ring(holder, Color(prc.r, prc.g, prc.b, 0.62).lerp(Color(0.86, 0.94, 1.0, 0.50), 0.30), Vector3(0.0, 0.018, 0.0), 0.15, 0.19)
		else:
			_add_floor_threshold_ring(holder, Color(0.76, 0.92, 0.96, 0.38), Vector3(0.0, 0.018, 0.0), 0.14, 0.18)

	_item_nodes[key] = {"sig": sig, "node": holder}


func _apply_loot_materials(node: Node, met: float, rough: float, cast_sh: bool = true) -> void:
	HeroWeaponCatalog.Armory.finish(node,met,rough,cast_sh and not _is_mobile_perf)


func _pick_monster_spec(sym: String, zh: String) -> Dictionary:
	return HeroWeaponCatalog.pick_monster_spec(sym, zh)


func _upsert_monster(mid: int, grid: Vector2i, hm: Dictionary) -> void:
	_missing_monsters.erase(mid)
	var wp := grid_to_world(grid.x, grid.y)
	if _monsters.has(mid):
		var md: Dictionary = _monsters[mid]
		var prev_g: Vector2i = md["grid"]
		if prev_g != grid:
			if wp.distance_to(md["pos"] as Vector3) > TILE * 2.15 or md["is_plant"]:
				md["pos"] = wp
				(md["root"] as Node3D).position = wp
			md["grid"] = grid
			md["target"] = wp
		md["zh"] = "狐火" if md.get("move_mode","")=="foxfire" else str(hm.get("zh", md["zh"]))
		md["dmg"] = int(hm.get("dmg", 0))
		md["att"] = int(hm.get("att", 0))
		md["sleep"] = bool(hm.get("sleep", false))
		_sync_monster_tactical_fields(md, hm)
		var tr_u = md.get("top_ring", null)
		if tr_u and is_instance_valid(tr_u):
			var tr_mi := tr_u as MeshInstance3D
			var want_vis := (not is_first_person()) and (is_top_down() or mid != selected_monster_id)
			if tr_mi.visible != want_vis:
				tr_mi.visible = want_vis
			# 攻击高亮窗口内由 _step_monsters_physics 统一维护脚环材质，避免 map 包把亮红环瞬刷回灰白造成红白跳闪
			if (_time_s - float(md.get("last_atk_t", -99.0))) >= 0.80:
				var want_rmat := _pick_monster_ring_mat(md)
				if tr_mi.material_override != want_rmat:
					tr_mi.material_override = want_rmat
		return

	var sym := str(hm.get("sym", "m"))
	var zh := str(hm.get("zh", "怪物"))
	var spec := _pick_monster_spec(sym, zh)
	var prof := BiomeKit.get_combat_and_corpse_profile(sym, zh)

	# 首次见到该怪物时，自动将其所在房间/片区塑造成它常居的生态地形（如蝙蝠->山洞、蜘蛛->苔藓湿穴、兽人->木石营地、骷髅->古墓）
	# The moonlit hall keeps its masonry. A conjuration or ally never repaints a room.
	if not RealmKit.supports(current_branch) and int(hm.get("att",0)) == 0 and not _biome_seeded_mids.has(mid) and not bool(spec["is_plant"]):
		_biome_seeded_mids[mid] = true
		var pref_b := BiomeKit.monster_preferred_biome(sym, zh)
		if pref_b >= 0:
			_paint_biome_from_monster(grid, pref_b)

	# 若该怪物 0.65s 内刚从邻格跨包离开，从其旧世界坐标重生并平滑爬往新格（杜绝跨包瞬移！）
	var spawn_pos := wp
	if _recently_departed.has(mid):
		var rd: Dictionary = _recently_departed[mid]
		if _time_s - float(rd["t"]) <= 0.65 and (rd["pos"] as Vector3).distance_to(wp) < TILE * 1.55 and not bool(spec["is_plant"]):
			spawn_pos = rd["pos"] as Vector3
		_recently_departed.erase(mid)

	var root := Node3D.new()
	root.name = "Mon_%d" % mid
	root.position = spawn_pos
	_actors_root.add_child(root)

	var is_uniq := bool(hm.get("uniq", false))
	var scl := float(spec["scale"]) * (1.08 if is_uniq else 1.0)
	var y_off := float(spec["y_off"])
	var is_plant := bool(spec["is_plant"])
	var model_nd: Node3D
	if spec["move_mode"] == "foxfire":
		var wisp:=preload("res://scripts/foxfire.gd").new()
		wisp.prepare(mid,reduced_motion)
		model_nd=wisp
		if int(hm.get("att",0))>=3:
			# Face away from the caster at birth. From the first step onwards
			# use the entity's actual velocity, never an assumed victim.
			root.rotation.y=atan2(wp.x-_hero_world_pos.x,wp.z-_hero_world_pos.z)
		root.add_child(model_nd)
	elif is_plant and _vault and RealmKit.supports(current_branch):
		model_nd = _vault.shrub(root, grid, scl)
	else:
		model_nd = _spawn_glb(str(spec["path"]), Vector3(0.0, y_off, 0.0), 0.0, Vector3(scl, scl, scl), root)
		if is_plant:
			_apply_env_materials(model_nd, null, true)
		else:
			var is_bespoke := str(spec["path"]).begins_with(HeroWeaponCatalog.BASE_BEYOND_MON)
			_apply_char_materials(model_nd, spec["tint"] as Color, "", sym, zh, is_bespoke)

	var anim := _find_anim_player(model_nd)
	_configure_char_anims(anim)
	if bool(spec["is_fly"]):
		_play_anim(anim, ["Fly", "fly", "Idle"], 1.0, 0.12)
	else:
		_play_anim(anim, ["Idle", "idle"], 1.0, 0.12)

	var sk := _find_skeleton(model_nd)
	var lf_idx := -1
	var rf_idx := -1
	var rest_fy := 0.10
	var lf_sh: MeshInstance3D = null
	var rf_sh: MeshInstance3D = null
	var body_sh: MeshInstance3D = null
	var top_ring: MeshInstance3D = null
	var crown_ring: MeshInstance3D = null
	var boss_gem: MeshInstance3D = null

	var att := int(hm.get("att", 0))
	if not is_plant:
		var sh_w := clampf(float(spec["radius"]) * 2.1, 0.68, 1.25)
		var sh_a := 0.36 if bool(spec["is_fly"]) else 0.56
		body_sh = _make_contact_shadow_quad(sh_w, sh_w, sh_a, root)
		body_sh.position = Vector3(0.0, 0.013, 0.0)
		if _mesh_top_ring:
			top_ring = MeshInstance3D.new()
			top_ring.name = "TopDownRing"
			top_ring.mesh = _mesh_top_ring
			var tr_s := clampf(float(spec["radius"]) / 0.42, 0.92, 1.48)
			top_ring.scale = Vector3(tr_s, 0.08, tr_s)
			top_ring.position = Vector3(0.0, 0.026, 0.0)
			top_ring.material_override = _mat_top_ring_friendly if att >= 3 else _mat_top_ring_hostile
			top_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			top_ring.extra_cull_margin = 2.0
			top_ring.visible = not is_first_person()
			root.add_child(top_ring)
			if is_uniq and _mat_top_ring_crown:
				crown_ring = MeshInstance3D.new()
				crown_ring.name = "UniqueCrownRing"
				crown_ring.mesh = _mesh_top_ring
				crown_ring.scale = Vector3(tr_s * 1.24, 0.10, tr_s * 1.24)
				crown_ring.position = Vector3(0.0, 0.032, 0.0)
				crown_ring.material_override = _mat_top_ring_crown
				crown_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				crown_ring.extra_cull_margin = 2.0
				crown_ring.visible = not is_first_person()
				root.add_child(crown_ring)
		if is_uniq and ((_vault and _vault.realms.boss_halo_mesh() != null) or (_mesh_crown_gem and _mat_crown_gem)):
			boss_gem = MeshInstance3D.new()
			boss_gem.name = "UniqueBossGem"
			var halo_mesh: Mesh = _vault.realms.boss_halo_mesh() if _vault else null
			var halo_mat: Material = _vault.realms.boss_halo_mat() if _vault else null
			if halo_mesh != null and halo_mat != null:
				boss_gem.mesh = halo_mesh
				boss_gem.material_override = halo_mat
				boss_gem.position = Vector3(0.0, float(spec["height"]) * 1.06 + 0.24, 0.0)
				boss_gem.rotation_degrees = Vector3.ZERO
				var hs := clampf(float(spec["radius"]) * 1.45, 0.72, 1.25)
				boss_gem.scale = Vector3(hs, hs, hs)
			else:
				boss_gem.mesh = _mesh_crown_gem
				boss_gem.material_override = _mat_crown_gem
				boss_gem.position = Vector3(0.0, float(spec["height"]) * 1.08 + 0.28, 0.0)
				boss_gem.rotation_degrees = Vector3(35.0, 45.0, 35.0)
			boss_gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			boss_gem.extra_cull_margin = 2.0
			root.add_child(boss_gem)
		if sk and str(spec["move_mode"]) == "biped":
			lf_idx = sk.find_bone("LeftFoot")
			rf_idx = sk.find_bone("RightFoot")
			if lf_idx >= 0 and rf_idx >= 0:
				rest_fy = (sk.global_transform * sk.get_bone_global_pose(lf_idx)).origin.y
				var fsz := clampf(0.30 * scl, 0.22, 0.42)
				lf_sh = _make_contact_shadow_quad(fsz, fsz * 1.35, 0.72, _vfx_root)
				rf_sh = _make_contact_shadow_quad(fsz, fsz * 1.35, 0.72, _vfx_root)
				body_sh.material_override.albedo_color.a = 0.38

	var spin_a := model_nd.find_child("SpinRingA", true, false) as Node3D if model_nd else null
	var spin_b := model_nd.find_child("SpinRingB", true, false) as Node3D if model_nd else null
	_monsters[mid] = {
		"root": root,
		"model": model_nd,
		"spin_a": spin_a,
		"spin_b": spin_b,
		"skel": sk,
		"lf_idx": lf_idx,
		"rf_idx": rf_idx,
		"rest_fy": rest_fy,
		"lf_sh": lf_sh,
		"rf_sh": rf_sh,
		"body_sh": body_sh,
		"top_ring": top_ring,
		"crown_ring": crown_ring,
		"boss_gem": boss_gem,
		"base_tint": spec["tint"] as Color,
		"status_sig": "",
		"anim": anim,
		"pos": spawn_pos,
		"target": wp,
		"recoil": Vector3.ZERO,
		"vel": Vector3.ZERO,
		"knock_vel": Vector3.ZERO,
		"lunge_vel": Vector3.ZERO,
		"yaw": root.rotation.y if spec["move_mode"]=="foxfire" and att>=3 else atan2(_hero_world_pos.x - wp.x, _hero_world_pos.z - wp.z),
		"grid": grid,
		"zh": "狐火" if spec["move_mode"]=="foxfire" else zh,
		"dmg": int(hm.get("dmg", 0)),
		"att": att,
		"sleep": bool(hm.get("sleep", false)),
		"attack_t": 0.0,
		"atk_elapsed": 0.0,
		"atk_total": float(prof["atk_dur"]),
		"atk_lunge_d": 0.55,
		"atk_style": str(prof["atk_style"]),
		"atk_sfx": str(prof["atk_sfx"]),
		"atk_tint": prof["atk_tint"] as Color,
		"atk_has_bolt": bool(prof.get("has_bolt", false)),
		"atk_bolt_col": prof.get("bolt_col", Color(0.9, 0.4, 0.2)) as Color,
		"atk_bolt_sent": false,
		"atk_hit_t": float(prof["atk_hit_t"]),
		"atk_reach": float(prof["atk_reach"]),
		"corpse_style": str(prof["corpse_style"]),
		"corpse_y": float(prof["corpse_y"]),
		"corpse_blood": prof["corpse_blood"] as Color,
		"corpse_blood_sz": float(prof["corpse_blood_sz"]),
		"last_hit_dir": Vector3.ZERO,
		"hit_t": 0.0,
		"last_atk_t": -99.0,
		"atk_side_world": Vector3.ZERO,
		"sym": sym,
		"height": float(spec["height"]),
		"radius": float(spec["radius"]),
		"scale": scl,
		"y_off": y_off,
		"walk_spd": float(spec["walk_spd"]),
		"run_spd": float(spec["run_spd"]),
		"move_mode": str(spec["move_mode"]),
		"is_plant": is_plant,
		"is_fly": bool(spec["is_fly"]),
		"threat": int(hm.get("threat", 1)),
		"uniq": is_uniq,
		"cast": false,
		"rng": false,
		"spd": 10,
		"ac": 0,
		"ev": 10,
		"wl": 0,
		"mhp": "",
		"wpn": "",
		"unus": false,
		"gear": "",
		"st": [],
	}
	var new_md: Dictionary = _monsters[mid]
	_sync_monster_tactical_fields(new_md, hm)
	if top_ring and is_instance_valid(top_ring):
		top_ring.material_override = _pick_monster_ring_mat(new_md)


func _free_monster_nodes(md: Dictionary) -> void:
	for k in ["root", "lf_sh", "rf_sh"]:
		var nd = md.get(k, null)
		if nd != null and is_instance_valid(nd):
			(nd as Node3D).queue_free()


func _remove_monster_at_grid(g: Vector2i) -> void:
	for mid in _monsters.keys():
		if _monsters[mid]["grid"] == g:
			_remove_monster_by_id(mid)
			return


func _remove_monster_by_id(mid: int) -> void:
	if not _monsters.has(mid):
		return
	if selected_monster_id == mid:
		selected_monster_id = 0
		target_changed.emit(0)
	_free_monster_nodes(_monsters[mid])
	_monsters.erase(mid)
	_missing_monsters.erase(mid)


func begin_action_frame() -> void:
	_electric_count=0
	_swing_started = false


func _focus_strike(g: Vector2i) -> void:
	var mid := get_live_monster_id_at_grid(g)
	if mid != 0 and int(_monsters[mid].get("att", 0)) == 0 and mid != selected_monster_id:
		selected_monster_id = mid
		target_changed.emit(mid)


# Axes, auxiliary attacks and extra strikes can emit several results per turn.
# Keep one swing aimed at the original target, and play all reported outcomes.
func _add_secondary(ev: Dictionary) -> void:
	if _hero_atk_active and not _hero_atk_impact_done:
		if ev.kind=="hero_hit" and _hero_wpn_key in ["axe","greataxe","hand_axe"] and ev.get("dg")!=_hero_atk_target_grid:
			_hero_atk_sweep=true
		_followup_impacts.append(ev)
	else:
		_execute_impact(ev)


func play_vfx(fx: Dictionary,signature:String="") -> void:
	var kind := str(fx.get("kind", ""))
	if kind == "melee_hit":
		var ap := grid_to_world(int(fx.get("ax", 0)), int(fx.get("ay", 0)))
		var dp := grid_to_world(int(fx.get("dx", 0)), int(fx.get("dy", 0)))
		var dmg := int(fx.get("dmg", 0))
		var is_pl := bool(fx.get("player", true))
		var crit := bool(fx.get("crit", false))
		var yaw := atan2(dp.x - ap.x, dp.z - ap.z)
		var hit_pt := ap.lerp(dp, 0.62) + Vector3(0.0, 0.92, 0.0)

		var push_dir := (dp - ap)
		push_dir.y = 0.0
		if push_dir.length() > 0.01:
			push_dir = push_dir.normalized()

		if is_pl:
			var struck := Vector2i(int(fx.get("dx", 0)), int(fx.get("dy", 0)))
			if _swing_started:
				_add_secondary({"kind":"hero_hit","dg":struck,"mid":get_live_monster_id_at_grid(struck),
					"hit_pt":dp + Vector3.UP*.72,"dp":dp,"push_dir":push_dir,"dmg":dmg,"crit":crit})
				return
			_swing_started = true
			_focus_strike(struck)
			# 仅收尾上一斧尚未落地的英雄自身结算（绝不提前引爆怪物的 mon_hit！）
			if _hero_atk_active and not _hero_atk_impact_done:
				_finalize_unfinished_hero_attack()
			# 若正在画标记/砍墙则立即中止并重新握回战斧
			if _hero_mark_active:
				_finish_wall_mark_action(true)

			_hero_yaw = yaw
			_hero_atk_dur = _pose.strike_duration(false) if is_instance_valid(_pose) else .52
			_hero_attack_t = _hero_atk_dur
			_hero_atk_active = true
			if is_instance_valid(_form):_form.on_strike()
			_hero_atk_elapsed = 0.0
			_hero_atk_is_crit = crit
			_hero_atk_sweep=false
			_hero_atk_mode = "hit"
			_hero_atk_swing_sfx_done = false
			_hero_atk_impact_done = false
			_hero_atk_need_impact_now = false
			_hero_atk_impact_ev.clear()
			_hero_atk_kill_ev.clear()
			_hero_atk_block_ev.clear()
			_hero_atk_miss_ev.clear()
			_clear_axe_blade_trail()
			_set_axe_trail_colors(crit, "hit")
			if is_first_person() and not camera_locked:
				_fp_goal_yaw = wrapf(yaw + PI, -PI, PI)

			# 若主角或目标怪物因视觉插值滞后或隔墙错位，在出斧前迅速收拢到真实相邻格，避免隔空/隔墙劈砍！
			var dg := Vector2i(int(fx.get("dx", 0)), int(fx.get("dy", 0)))
			var ag_h := Vector2i(int(fx.get("ax", _dcss_grid.x)), int(fx.get("ay", _dcss_grid.y)))
			_hero_atk_target_grid = dg
			var tgt_w := dp + Vector3(0.0, 0.85, 0.0)
			var blood_col := Color(0.42, 0.03, 0.025, 0.88)
			var target_mid := 0
			if _pending_attack_mid != 0 and _monsters.has(_pending_attack_mid) and (_monsters[_pending_attack_mid]["grid"] as Vector2i) == dg:
				target_mid = _pending_attack_mid
			else:
				for mid in _monsters.keys():
					if _monsters[mid]["grid"] == dg:
						target_mid = mid
						break
			if target_mid != 0 and _monsters.has(target_mid):
				var md: Dictionary = _monsters[target_mid]
				var cur_mp: Vector3 = md["pos"]
				if Vector2(cur_mp.x - dp.x, cur_mp.z - dp.z).length() > 1.35 or (not _has_line_of_sight_world(_hero_world_pos, cur_mp) and _has_line_of_sight_world(ap, dp)):
					var snap_mp := Vector3(dp.x, _get_actor_stair_y(dg, dp), dp.z)
					md["pos"] = snap_mp
					if is_instance_valid(md["root"]):
						(md["root"] as Node3D).position = snap_mp
				var mh := float(md["height"])
				tgt_w = (md["pos"] as Vector3) + Vector3(0.0, clampf(mh * 0.62, 0.34, 1.18), 0.0)
				var ms := str(md["sym"])
				var mz := str(md["zh"])
				if ms in ["J", "m"] or mz.contains("软泥") or mz.contains("内质") or mz.contains("史莱姆"):
					blood_col = Color(0.24, 0.68, 0.22, 0.82)
				elif mz.contains("骷髅") or mz.contains("骸骨"):
					blood_col = Color(0.76, 0.72, 0.62, 0.85)
				if _dying_monsters.has(target_mid):
					_dying_monsters[target_mid] = _time_s + 1.4
			var hero_lag := Vector2(_hero_world_pos.x - ap.x, _hero_world_pos.z - ap.z).length()
			if hero_lag > 0.85 or (hero_lag > 0.40 and not _has_line_of_sight_world(_hero_world_pos, tgt_w)):
				var snapped_h := Vector3(ap.x, _hero_world_pos.y, ap.z)
				_hero_world_pos.x = snapped_h.x
				_hero_world_pos.z = snapped_h.z
				_hero_root.position = _hero_world_pos
			# 朝向与击退方向严格指向怪物实时坐标，而非旧格子中心！
			var live_dir := Vector3(tgt_w.x - _hero_world_pos.x, 0.0, tgt_w.z - _hero_world_pos.z)
			if live_dir.length() > 0.05:
				push_dir = live_dir.normalized()
				yaw = atan2(push_dir.x, push_dir.z)
				_hero_yaw = yaw
				_hero_root.rotation.y = yaw
				if is_first_person() and not camera_locked:
					_fp_goal_yaw = wrapf(yaw + PI, -PI, PI)
			_hero_atk_target_world = tgt_w
			_hero_atk_target_mid = target_mid
			_hero_atk_side_world = _compute_corner_side_offset(ag_h, dg)
			var d_flat := Vector2(tgt_w.x - _hero_world_pos.x, tgt_w.z - _hero_world_pos.z).length()
			var tgt_r := float(_monsters[target_mid]["radius"]) if (target_mid != 0 and _monsters.has(target_mid)) else 0.42
			_hero_atk_lunge_max = _compute_hero_melee_lunge(d_flat, tgt_r, false)
			hit_pt = tgt_w - push_dir * (tgt_r * 0.65)
			hit_pt.y = tgt_w.y

			# 保持 Idle 稳固站姿（避免原版 Sword slash 把躯干和手腕拧偏 110°），由 RightArmIK 驱动全套拧腰/前倾/举斧/下劈轨迹！
			_play_anim(_hero_anim, ["Idle", "idle"], 1.0, 0.08, false)

			# 命中结算直接绑定到当前这一斧的 p >= HERO_ATK_HIT_P 且 IK 求解完当帧，绝不靠独立倒计时漂移或提前秒怪！
			_hero_atk_impact_ev = {
				"kind": "hero_hit",
				"dg": dg, "mid": target_mid, "hit_pt": hit_pt, "dp": dp,
				"push_dir": push_dir, "dmg": dmg, "crit": crit, "blood_col": blood_col,
			}
			# 若 kill 事件因底层 TCP 顺序先于 melee_hit 到达，立刻认领并绑定到同一落地帧！
			for di in range(_deferred_kills.size() - 1, -1, -1):
				var dk: Dictionary = _deferred_kills[di]
				var dkg: Vector2i = dk.get("kg", Vector2i(-9999, -9999))
				if dkg == dg or (target_mid != 0 and int(dk.get("mid", 0)) == target_mid):
					_hero_atk_kill_ev = {"kind": "kill", "kp": dk["kp"], "kg": dkg}
					_deferred_kills.remove_at(di)
					break
			# 消耗本次已匹配的攻击意图锁
			if _pending_attack_grid == dg:
				_pending_attack_grid = Vector2i(-9999, -9999)
				_pending_attack_mid = 0
		else:
			var ag := Vector2i(int(fx.get("ax", 0)), int(fx.get("ay", 0)))
			var atk_info := _trigger_monster_attack_anim(ag, yaw)
			# 按该怪物专属攻击前摇延迟命中玩家，让扑击/俯冲/毒咬/重砸真正贴脸接触瞬间触发受击！
			_pending_impacts.append({
				"t": float(atk_info["hit_t"]), "kind": "mon_hit",
				"ap": ap, "dp": dp, "hit_pt": _hero_world_pos + Vector3(0.0, 0.96, 0.0), "yaw": yaw,
				"push_dir": push_dir, "dmg": dmg,
				"atk_sfx": str(atk_info["sfx"]),
				"atk_style": str(atk_info["style"]),
				"atk_tint": atk_info["tint"] as Color,
				"mid": int(atk_info["mid"]),
			})

	elif kind == "game_over":
		game_over_fx.emit(fx)

	elif kind == "ranged_hit":
		var ag_r := Vector2i(int(fx.get("ax", 0)), int(fx.get("ay", 0)))
		var dg_r := Vector2i(int(fx.get("dx", 0)), int(fx.get("dy", 0)))
		var ap_r := grid_to_world(ag_r.x, ag_r.y)
		var dp_r := grid_to_world(dg_r.x, dg_r.y)
		var dmg_r := int(fx.get("dmg", 0))
		var is_pl_r := bool(fx.get("player", true))
		var blk_r := bool(fx.get("blocked", false))
		var mis_r := bool(fx.get("missed", false))
		var proj_r := str(fx.get("proj", "arrow"))
		var yaw_r := atan2(dp_r.x - ap_r.x, dp_r.z - ap_r.z)
		var fwd_r := Vector3(sin(yaw_r), 0.0, cos(yaw_r))
		var from_r := (_hero_world_pos if is_pl_r else ap_r) + fwd_r * 0.42 + Vector3(0.0, 1.18, 0.0)
		var to_r := dp_r + Vector3(0.0, 0.88, 0.0)
		var blood_r := Color(0.42, 0.03, 0.025, 0.88)
		if is_pl_r:
			_focus_strike(dg_r)
		var tmid_r := get_live_monster_id_at_grid(dg_r)
		if tmid_r != 0 and _monsters.has(tmid_r):
			var rmd: Dictionary = _monsters[tmid_r]
			to_r = (rmd["pos"] as Vector3) + Vector3(0.0, clampf(float(rmd["height"]) * 0.62, 0.34, 1.18), 0.0)
			var rms := str(rmd["sym"])
			var rmz := str(rmd["zh"])
			if rms in ["J", "m"] or rmz.contains("软泥") or rmz.contains("内质") or rmz.contains("史莱姆"):
				blood_r = Color(0.24, 0.68, 0.22, 0.82)
			elif rmz.contains("骷髅") or rmz.contains("骸骨"):
				blood_r = Color(0.76, 0.72, 0.62, 0.85)
		if mis_r:
			var side_r := Vector3(-fwd_r.z, 0.0, fwd_r.x)
			to_r += side_r * (0.42 if (randi() & 1) == 0 else -0.42) + Vector3(0.0, 0.16, 0.0)
		var shot_pose:=is_pl_r and is_instance_valid(_form)
		if is_pl_r:
			play_hero_ranged_anim(to_r,proj_r)
			if not shot_pose:_shot_sound(proj_r)
		else:
			_trigger_monster_attack_anim(ag_r, yaw_r)
		var bolt_r := _spawn_arrow_projectile(from_r, to_r, dg_r, proj_r, blk_r, mis_r, dmg_r, blood_r, is_pl_r)
		if shot_pose:
			bolt_r.release=_hero_action_dur*_form.RELEASE
			bolt_r.serial=_form.serial
			bolt_r.node.hide()
		if is_pl_r:_encounter.follow_shot(self,dg_r,float(bolt_r.speed),float(bolt_r.get("release",0.)))
		bolt_r["hero"]=not is_pl_r and dg_r==_dcss_grid
		bolt_r["mid"]=tmid_r
		bolt_r["plant"]=tmid_r!=0 and _monsters.has(tmid_r) and _monsters[tmid_r].get("is_plant",false)
		if is_pl_r:
			for di in range(_deferred_kills.size() - 1, -1, -1):
				var dk: Dictionary = _deferred_kills[di]
				if (dk.get("kg", Vector2i(-9999, -9999)) as Vector2i) == dg_r:
					bolt_r["kill_ev"] = {"kind": "kill", "kp": dk["kp"], "kg": dg_r}
					_deferred_kills.remove_at(di)
					break

	elif kind == "relic":
		_relic.release(fx)

	elif kind == "spell_cast":
		var elem_c := int(fx.get("elem", 0))
		var hint_c := _hero_cast_hint_world if (_time_s - _hero_cast_hint_t) <= 1.4 else Vector3.ZERO
		if _hero_action_kind != "cast" or _hero_action_elapsed > 0.22:
			play_hero_cast_anim(hint_c, elem_c,signature)

	elif kind == "spell_hit":
		var dg_s := Vector2i(int(fx.get("dx", 0)), int(fx.get("dy", 0)))
		var ap := grid_to_world(int(fx.get("ax", 0)), int(fx.get("ay", 0))) + Vector3(0.0, 1.05, 0.0)
		var dp := grid_to_world(dg_s.x, dg_s.y) + Vector3(0.0, 0.95, 0.0)
		var dmg := int(fx.get("dmg", 0))
		var elem := int(fx.get("elem", 0))
		var is_pl_s := bool(fx.get("player", false))
		var from_item:=is_pl_s and int(fx.get("cast",0))>0 and not str(fx.get("art","")).is_empty()
		# Element zero covers many spells. Only accent real player Shock impacts
		# from this selection, and only on squares visible to the player now.
		var electric:=is_pl_s and not from_item and elem==0 and dmg>0 and signature=="Shock" and int(cells.get(dg_s,{}).get("hv",0))==2
		var ecol := Color("76dfff") if electric else _elem_color(elem)
		if is_pl_s:
			ap = _hero_world_pos + Vector3(0.0, 1.15, 0.0)
			if not from_item and (_hero_action_kind != "cast" or _hero_action_elapsed > 0.22):
				play_hero_cast_anim(dp, elem,signature)
		var sid:=get_live_monster_id_at_grid(dg_s)
		if sid and _monsters.has(sid):
			var actor:Dictionary=_monsters[sid]
			dp.y=(actor.pos as Vector3).y+clampf(float(actor.height)*.61,.31,1.36)
		var bolt_s := _relic.reserve(fx,dp,dg_s,sid,ecol) if from_item else _spawn_spell_bolt(ap, dp, ecol, dg_s)
		if is_pl_s and not from_item:_encounter.follow_shot(self,dg_s,float(bolt_s.speed))
		if electric and not reduced_motion and _electric_count<4:
			var arc:=Arc.new()
			(bolt_s.node as Node3D).add_child(arc)
			var origin:=ap
			if ap.distance_to(dp)<.7 or not _has_line_of_sight_world(ap,dp):origin=dp+Vector3.UP*1.34
			else:origin+=ap.direction_to(dp)*.32
			arc.form(origin,dp,dg_s.x*74+dg_s.y*954+int(_time_s*23.))
			bolt_s["arc"]=arc
			_electric_count+=1
		bolt_s["school"]=elem
		bolt_s["damage"]=dmg
		bolt_s["mid"]=sid
		bolt_s["hero"]=not is_pl_s and dg_s==_dcss_grid
		if not is_pl_s:
			_play_sfx(_aud_spell_cast, -5.0, randf_range(0.94, 1.06))
		if is_pl_s:
			for di in range(_deferred_kills.size() - 1, -1, -1):
				var dk: Dictionary = _deferred_kills[di]
				if (dk.get("kg", Vector2i(-9999, -9999)) as Vector2i) == dg_s:
					bolt_s["kill_ev"] = {"kind": "kill", "kp": dk["kp"], "kg": dg_s}
					_deferred_kills.remove_at(di)
					break


	elif kind == "kill":
		var kg := Vector2i(int(fx.get("x", 0)), int(fx.get("y", 0)))
		var kp := grid_to_world(kg.x, kg.y)
		_killed_grids[kg] = _time_s
		if is_hero_pre_impact() and _has_cleave_contact(kg):
			_followup_impacts.append({"kind":"kill","kg":kg,"kp":kp,"contact":true})
			return
		var match_swing := is_hero_pre_impact() and (kg == _hero_atk_target_grid or kp.distance_to(Vector3(_hero_atk_target_world.x, 0.0, _hero_atk_target_world.z)) < TILE * 0.95)
		var bound_bolt := false
		if not match_swing:
			for bi in range(_active_bolts.size() - 1, -1, -1):
				if (_active_bolts[bi].get("dg", Vector2i(-9999, -9999)) as Vector2i) == kg and float(_active_bolts[bi].get("t", 1.0)) < 0.92:
					_active_bolts[bi]["kill_ev"] = {"kind": "kill", "kp": kp, "kg": kg}
					bound_bolt = true
					break
		if match_swing:
			_hero_atk_kill_ev = {"kind": "kill", "kp": kp, "kg": kg}
		elif bound_bolt:
			pass
		elif (_time_s - _pending_attack_t) <= 0.80 and kg == _pending_attack_grid:
			# kill 比 melee_hit/ranged_hit 先到：暂存 0.52s 等命中事件认领并绑定到落地帧
			_deferred_kills.append({"t": 0.52, "kp": kp, "kg": kg, "mid": _pending_attack_mid})
		else:
			_execute_impact({"kind": "kill", "kp": kp, "kg": kg})

	elif kind == "block":
		var bg := Vector2i(int(fx.get("x", 0)), int(fx.get("y", 0)))
		var mp := grid_to_world(bg.x, bg.y) + Vector3(0.0, 0.95, 0.0)
		if bg == _hero_grid or bg == _dcss_grid:
			mp = _hero_world_pos + Vector3(sin(_hero_yaw), 0.0, cos(_hero_yaw)) * 0.45 + Vector3(0.0, 0.98, 0.0)
			_trigger_nearest_adj_monster_swing()
			_shake_t = maxf(_shake_t, 0.09)
			_shake_mag = maxf(_shake_mag, 0.045)
			_execute_impact({"kind": "block_fx", "mp": mp, "hero": true})
		elif maxi(abs(bg.x - _dcss_grid.x), abs(bg.y - _dcss_grid.y)) <= 1 and _hero_action_kind == "" and not (_hero_wpn_key in ["bow","longbow","crossbow","sling","handcannon"]):
			if _swing_started:
				_add_secondary({"kind":"block_fx","mp":mp})
			else:
				_swing_started = true
				_focus_strike(bg)
				_start_hero_nonhit_swing(bg, "block", {"kind": "block_fx", "mp": mp})
		else:
			_execute_impact({"kind": "block_fx", "mp": mp})

	elif kind == "miss":
		var mg := Vector2i(int(fx.get("x", 0)), int(fx.get("y", 0)))
		var mp := grid_to_world(mg.x, mg.y)
		if mg == _hero_grid or mg == _dcss_grid:
			_trigger_nearest_adj_monster_swing()
			if is_instance_valid(_pose):_pose.react("evade")
			_clash.evade(_hero_world_pos,true)
			if not _aud_swing.is_empty():
				_play_sfx(_aud_swing[randi() % _aud_swing.size()],-9.4,randf_range(1.05,1.18))
			_feedback(mp+Vector3.UP*1.46,"闪避",Color("87e7ff"),.61,true)
		elif maxi(abs(mg.x - _dcss_grid.x), abs(mg.y - _dcss_grid.y)) <= 1 and _hero_action_kind == "" and not (_hero_wpn_key in ["bow","longbow","crossbow","sling","handcannon"]):
			if _swing_started:
				_add_secondary({"kind":"miss_fx","mp":mp})
			else:
				_swing_started = true
				_focus_strike(mg)
				_start_hero_nonhit_swing(mg, "miss", {"kind": "miss_fx", "mp": mp})
		else:
			_feedback(mp+Vector3.UP*1.28,"未命中",Color("bacce0"),.614)


func _elem_color(elem: int) -> Color:
	match elem:
		1: return Color(1.0, 0.46, 0.10)
		2: return Color(0.45, 0.86, 1.0)
		3: return Color(0.32, 0.96, 0.38)
		4: return Color(1.0, 0.92, 0.52)
		5: return Color(0.86, 0.30, 0.94)
		_: return Color(0.42, 0.82, 1.0)


func _spawn_crescent_slash(origin: Vector3, yaw: float, core_col: Color, edge_col: Color, scl: float, tilt_deg: float, light := 2.8) -> void:
	var mi:=_strike_paint.take("arc")
	var smat:=mi.material_override as ShaderMaterial
	smat.set_shader_parameter("core_col", core_col)
	smat.set_shader_parameter("edge_col", edge_col)
	smat.set_shader_parameter("progress", 0.0)
	smat.set_shader_parameter("intensity", light)
	mi.position = origin + Vector3(sin(yaw) * 0.22, 0.0, cos(yaw) * 0.22)
	mi.rotation = Vector3(deg_to_rad(10.0), yaw, deg_to_rad(tilt_deg))
	mi.scale = Vector3(scl, scl, scl)
	_active_slashes.append({"node": mi, "mat": smat, "t": 0.0})


func _spawn_impact_flare(pos: Vector3, col: Color, scl: float) -> void:
	var mi:=_strike_paint.take("burst")
	var qm:=mi.mesh as QuadMesh
	qm.size=Vector2(scl,scl)*(.536 if reduced_motion else 1.)
	var mat:=mi.material_override as StandardMaterial3D
	mat.albedo_color=Color(col.r*2.4,col.g*2.4,col.b*2.4,1.)
	mi.position=pos
	_active_flares.append({"node": mi, "mat": mat, "t": 0.0, "max_t": 0.16, "base_s": scl})


func _trigger_impact_flash(pos: Vector3, col: Color, max_e: float) -> void:
	if _impact_flash_light == null:
		return
	if reduced_motion:max_e*=.36
	_impact_flash_light.position = pos
	_impact_flash_light.light_color = col
	_impact_flash_light.light_energy = max_e
	_impact_flash_light.visible = true
	_impact_flash_max_e = max_e
	_impact_flash_t = 0.14


func _spawn_impact_sparks(origin: Vector3, dir: Vector3, cnt: int, tint: Color) -> void:
	_clash.sparks(origin,dir,cnt,tint)


func _spawn_blood_burst(origin: Vector3, dir: Vector3, cnt: int, col: Color) -> void:
	for k in range(cnt):
		if _active_blood_drops.size() >= 36:
			break
		var mi:=_strike_paint.take("drop")
		var mat:=mi.material_override as StandardMaterial3D
		mat.albedo_color=col
		mi.position = origin + Vector3(randf_range(-0.10, 0.10), randf_range(-0.08, 0.12), randf_range(-0.10, 0.10))
		var ang := randf() * TAU
		var spd := randf_range(1.0, 2.8)
		var vel := Vector3(cos(ang) * spd, randf_range(1.0, 2.8), sin(ang) * spd) + dir * randf_range(1.2, 2.6)
		_active_blood_drops.append({
			"node": mi, "vel": vel, "col": col, "t": 0.0, "max_t": 0.85,
		})


func _spawn_spell_bolt(from_pos: Vector3, to_pos: Vector3, col: Color, dg: Vector2i = Vector2i(-9999, -9999)) -> Dictionary:
	var holder := Node3D.new()
	holder.position = from_pos
	_vfx_root.add_child(holder)

	_strike_paint.orb(holder,col)

	var bl := OmniLight3D.new()
	bl.light_color = col
	bl.light_energy = 3.2
	bl.omni_range = 6.5
	bl.shadow_enabled = false
	holder.add_child(bl)

	var dist := maxf(1.0, from_pos.distance_to(to_pos))
	var spd := clampf(16.0 / dist, 3.0, 7.2)
	var entry := {"node": holder, "from": from_pos, "to": to_pos, "col": col, "t": 0.0, "speed": spd, "dg": dg, "is_arrow": false, "kill_ev": {}}
	_active_bolts.append(entry)
	return entry


func _shot_sound(projectile:String)->void:
	if projectile=="net":
		_play_sfx(CAST_NET,-7.)
		return
	var launch:="bow" if projectile=="arrow" else ("bolt" if projectile=="bolt" else "throw")
	_soundscape.play(launch,-5.7,randf_range(.957,1.052),4)


func _spawn_arrow_projectile(from_pos: Vector3, to_pos: Vector3, dg: Vector2i, proj: String, blocked: bool, missed: bool, dmg: int, blood_col: Color, outgoing: bool=false) -> Dictionary:
	var holder := Node3D.new()
	holder.position = from_pos
	_vfx_root.add_child(holder)

	var dvec := to_pos - from_pos
	var dist := maxf(0.4, dvec.length())
	var fdir := dvec / dist
	var ref_u := Vector3.RIGHT if absf(fdir.y) > 0.92 else Vector3.UP
	var side := fdir.cross(ref_u).normalized()
	var up := side.cross(fdir).normalized()
	# 局部 +Y 沿飞行方向 fdir
	holder.basis = Basis(side, fdir, up)

	var plume:MeshInstance3D=_strike_paint.arrow(holder,proj,outgoing and dist>2.2 and not reduced_motion and not is_first_person())

	var spd := clampf(21.0 / dist, 3.6, 10.5)
	if proj=="net" and not reduced_motion:spd=clampf(16.5/dist,2.25,4.9)
	var entry := {
		"node": holder, "from": from_pos, "to": to_pos, "col": Color(1.0, 0.90, 0.56),
		"t": 0.0, "speed": spd, "dg": dg, "is_arrow": true,"projectile":proj,
		"blocked": blocked, "missed": missed, "dmg": dmg, "blood_col": blood_col, "kill_ev": {},
	}
	if plume:
		entry.plume=plume
		entry.length=dist
	if proj=="net":
		entry["woven"]=true
		entry["frame"]=holder.basis
		_strike_paint.snare.fly(holder,entry.frame,from_pos,0.,reduced_motion)
	_active_bolts.append(entry)
	return entry


func _has_line_of_sight_world(a: Vector3, b: Vector3) -> bool:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var dist := d.length()
	if dist < 0.7:
		return true
	var steps := mini(48, maxi(2, int(ceil(dist / 0.28))))
	for i in range(1, steps):
		var frac := float(i) / float(steps)
		if frac * dist < 0.36 or (1.0 - frac) * dist < 0.38:
			continue
		var p := Vector3(lerpf(a.x, b.x, frac), 0.0, lerpf(a.z, b.z, frac))
		var g := world_to_grid(p)
		var hf := str(cells.get(g, {}).get("hf", ""))
		if _is_wall_feat(hf) and hf != "wall_clear" and hf != "wall_grate":
			return false
	return true


func _is_world_point_wall_occluded(cam_pos: Vector3, target_pos: Vector3) -> bool:
	var d := target_pos - cam_pos
	var dist := d.length()
	if dist < 0.65:
		return false
	var wall_h := WALL_H_FP if is_first_person() else (WALL_H_TOP if is_top_down() else WALL_H_3P)
	var steps := mini(52, maxi(2, int(ceil(dist / 0.32))))
	for i in range(1, steps):
		var frac := float(i) / float(steps)
		if frac * dist < 0.30 or (1.0 - frac) * dist < 0.46:
			continue
		var p := cam_pos + d * frac
		if p.y >= wall_h - 0.04:
			continue
		var g := world_to_grid(p)
		var hf := str(cells.get(g, {}).get("hf", ""))
		if _is_wall_feat(hf) and hf != "wall_clear" and hf != "wall_grate":
			if _vault and _vault._active and _vault._lowered.has(g) and p.y>(wall_h+.13)*float(_vault._lowered[g]):continue
			return true
	return false


func _get_actor_stair_y(g: Vector2i, wpos: Vector3) -> float:
	var st := _get_stair_progress(g, wpos)
	if bool(st.get("ok", false)):
		var sk := str(st["kind"])
		var su := float(st["u"])
		return (-1.32 * su) if (sk == "stairs_down" or sk == "branch_down") else (1.08 * su)
	return 0.0


func _has_hostile_within_tiles(center: Vector2i, radius_tiles: int) -> bool:
	for mid in _monsters.keys():
		if _dying_monsters.has(mid) or _missing_monsters.has(mid):
			continue
		var md: Dictionary = _monsters[mid]
		if bool(md["is_plant"]) or int(md.get("att", 0)) >= 2 or bool(md.get("sleep", false)):
			continue
		var mg: Vector2i = md["grid"]
		if maxi(abs(mg.x - center.x), abs(mg.y - center.y)) <= radius_tiles:
			return true
	return false


func _compute_corner_side_offset(ag: Vector2i, dg: Vector2i) -> Vector3:
	# 对角相邻且仅一侧为实墙（如门框/拐角）时，向空地一侧平滑偏出 0.44m 探身绕角挥砍/扑咬，杜绝身体穿进石墙角！
	if abs(dg.x - ag.x) != 1 or abs(dg.y - ag.y) != 1:
		return Vector3.ZERO
	var w_x := _is_wall_feat(str(cells.get(Vector2i(dg.x, ag.y), {}).get("hf", "")))
	var w_y := _is_wall_feat(str(cells.get(Vector2i(ag.x, dg.y), {}).get("hf", "")))
	if w_x and not w_y:
		return Vector3(float(ag.x - dg.x), 0.0, float(dg.y - ag.y)).normalized() * 0.56
	if w_y and not w_x:
		return Vector3(float(dg.x - ag.x), 0.0, float(ag.y - dg.y)).normalized() * 0.56
	return Vector3.ZERO


func _is_xz_point_inside_wall(p: Vector3, radius: float) -> bool:
	var half := TILE * 0.5
	var r2 := radius * radius
	var g := world_to_grid(p)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var tx := g.x + dx
			var ty := g.y + dy
			if not _is_wall_feat(str(cells.get(Vector2i(tx, ty), {}).get("hf", ""))):
				continue
			var cx := float(tx) * TILE
			var cz := float(ty) * TILE
			var clx := clampf(p.x, cx - half, cx + half)
			var clz := clampf(p.z, cz - half, cz + half)
			var vx := p.x - clx
			var vz := p.z - clz
			if vx * vx + vz * vz < r2:
				return true
	return false


func _clamp_lunge_arc_world(origin: Vector3, target_fwd_xz: Vector3, side_world: Vector3, progress_frac: float, radius: float) -> Vector3:
	var pf := clampf(progress_frac, 0.0, 1.0)
	var arc_k := sin(pow(pf, 0.72) * PI)
	var goal := Vector3(target_fwd_xz.x, 0.0, target_fwd_xz.z) + side_world * arc_k
	var dist := goal.length()
	if dist < 0.02:
		return Vector3.ZERO
	var r_chk := maxf(0.18, radius)
	var steps := mini(24, maxi(2, int(ceil(dist / 0.14))))
	var safe := Vector3.ZERO
	for i in range(1, steps + 1):
		var f := float(i) / float(steps)
		var tf := clampf(pf * f, 0.0, 1.0)
		var arc_p := origin + Vector3(target_fwd_xz.x, 0.0, target_fwd_xz.z) * f + side_world * sin(pow(tf, 0.72) * PI)
		if _is_xz_point_inside_wall(arc_p, r_chk):
			break
		safe = arc_p - origin
		safe.y = 0.0
	return safe


func _compute_hero_melee_lunge(d_flat: float, tgt_r: float, is_miss: bool) -> float:
	# 按真实手持兵器模型有效长度计算贴身停靠距离（支持斜角 2.55m 真实踏步贴近，刃口精准落入怪物前胸而非穿出后背）
	var raw_r := float(_hero_wpn_spec.get("reach", 0.90))
	var is_pole := _hero_wpn_key in ["spear","halberd","trident","barbed","glaive"]
	var eff_r := clampf(raw_r * 0.94, 0.86, 1.18) if is_pole else clampf(raw_r * 0.78, 0.46, 0.92)
	var min_body := HERO_RADIUS + tgt_r * 0.56
	var standoff := maxf(min_body, tgt_r * 0.56 + eff_r * 0.98) + (0.08 if is_miss else 0.0)
	return clampf(d_flat - standoff, 0.24, 2.35)


func get_projected_monsters(mark:int=-1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _cam == null:
		return out
	var fp_mode := is_first_person()
	var cam_pos := _cam.global_position
	var cam_inv := _cam.global_transform.affine_inverse()
	for mid in _monsters.keys():
		if _dying_monsters.has(mid) or _missing_monsters.has(mid):continue
		var md: Dictionary = _monsters[mid]
		if bool(md["is_plant"]) or int(cells.get(md.grid,{}).get("hv",0))!=2:
			continue
		var mpos: Vector3 = md["pos"]
		var mg: Vector2i = md["grid"]
		var dist_tiles := maxi(abs(mg.x - _dcss_grid.x), abs(mg.y - _dcss_grid.y))
		var is_sel: bool = (int(mid) == (mark if mark>=0 else selected_monster_id))
		var recent_atk := (_time_s - float(md.get("last_atk_t", -99.0))) <= 2.4
		var att := int(md["att"])
		var body_wp := mpos + Vector3(0.0, float(md["height"]) * 0.58, 0.0)
		var wp: Vector3 = mpos + Vector3(0.0, float(md["height"]) + 0.28, 0.0)
		var occluded := _is_world_point_wall_occluded(cam_pos, body_wp)
		if _cam.is_position_behind(wp):
			# 身后/侧后方的锁敌、刚攻击你的或近距敌对怪物仍返回方向向量，供全视角屏边红标提醒！
			if att >= 2 and not is_sel:
				continue
			if fp_mode and not is_sel and not recent_atk and dist_tiles > 2:
				continue
			var loc := cam_inv * wp
			out.append({
				"id": mid,
				"selected": is_sel,
				"screen": Vector2.ZERO,
				"behind": true,
				"dir_x": loc.x,
				"dir_y": loc.y,
				"occluded": occluded,
				"recent_atk": recent_atk,
				"dist_tiles": dist_tiles,
				"zh": str(md["zh"]),
				"dmg": int(md["dmg"]),
				"att": att,
				"sleep": bool(md["sleep"]),
				"threat": int(md.get("threat", 1)),
				"uniq": bool(md.get("uniq", false)),
				"cast": bool(md.get("cast", false)),
				"rng": bool(md.get("rng", false)),
				"spd": int(md.get("spd", 10)),
				"unus": bool(md.get("unus", false)),
				"gear": str(md.get("gear", "")),
				"st": md.get("st", []) as Array,
			})
			continue
		# _monsters 已严格处于 DCSS 真实视野内（hv>=2）；仅在第一人称隐藏较远且被厚墙完全挡住的非锁定怪
		if fp_mode and occluded and not is_sel and not recent_atk and dist_tiles > 2:
			continue
		var sp := _cam.unproject_position(wp)
		out.append({
			"id": mid,
			"selected": is_sel,
			"screen": sp,
			"behind": false,
			"dir_x": 0.0,
			"dir_y": 0.0,
			"occluded": occluded,
			"recent_atk": recent_atk,
			"dist_tiles": dist_tiles,
			"zh": str(md["zh"]),
			"dmg": int(md["dmg"]),
			"att": att,
			"sleep": bool(md["sleep"]),
			"threat": int(md.get("threat", 1)),
			"uniq": bool(md.get("uniq", false)),
			"cast": bool(md.get("cast", false)),
			"rng": bool(md.get("rng", false)),
			"spd": int(md.get("spd", 10)),
			"unus": bool(md.get("unus", false)),
			"gear": str(md.get("gear", "")),
			"st": md.get("st", []) as Array,
		})
	return out


func _feedback(pos:Vector3,caption:String,col:Color,life:float,hero:=false)->void:
	var g:=_dcss_grid if hero else world_to_grid(pos)
	if not hero and int(cells.get(g,{}).get("hv",0))!=2:return
	var score:=caption.contains("−")
	# Same-location feedback stays on a single visual line for repeated
	# evasions. Damage entries retain their individual values.
	for j in range(floating_popups.size()-1,-1,-1):
		var r:Dictionary=floating_popups[j]
		if r.hero!=hero or r.g!=g:continue
		if not score and caption==r.text and r.t<.346:
			r.count+=1
			r.t=.0
			return
		if not hero and caption=="击杀" and r.score and r.t<.215:
			r.text=str(r.text)+"  击杀"
			r.col=col
			r.max_t=life
			return
		if r.t>.29 and not r.score:floating_popups.remove_at(j)
	if floating_popups.size()>=16:floating_popups.pop_front()
	floating_popups.append({"world":pos,"g":g,"hero":hero,"text":caption,"col":col,"count":1,"t":.0,"max_t":life,"score":score})

func get_projected_popups() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _cam == null:
		return out
	for p in floating_popups:
		var wp: Vector3 = p["world"]
		if _cam.is_position_behind(wp) and not (p.hero and is_first_person()):
			continue
		var frac := clampf(float(p["t"]) / maxf(0.01, float(p["max_t"])), 0.0, 1.0)
		var rise:=.088+.244*frac if reduced_motion else .133+.27*(1.-pow(1.-frac,3.))+.359*frac
		var sp:=get_viewport().get_visible_rect().size*Vector2(.426,.621-.124*frac) if p.hero and is_first_person() else _cam.unproject_position(wp+Vector3.UP*rise)
		var caption:=str(p.text)+(" ×%d"%p.count if p.count>1 else "")
		out.append({
			"screen":sp,"text":caption,"score":p.score,"frac":frac,"hero":p.hero,
			"col": p["col"],
			"alpha": 1.0 - smoothstep(0.60, 1.0, frac),
		})
	return out


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_time_s += delta
	_soundscape.tick(delta,_hero_initialized and visible and not hero_dead)

	# 整层地形已全量驻留 GPU，且取消了墙面消失，平时走路跨格无需重建整张地图（仅切换一三视或收到新 map 包时更新！）
	if is_first_person() != _last_was_fp:
		_geometry_dirty = true

	if _geometry_dirty:
		_rebuild_dungeon_geometry()
	elif not _dirty_vis_keys.is_empty():
		_flush_dirty_vis_cells()

	_basin.advance(delta)
	_step_hero_physics(delta)
	_step_hero_right_arm_actions(delta)
	_step_pending_impacts(delta)
	_step_dying_monsters()
	_step_corpses(delta)
	_step_monsters_physics(delta)
	_step_torches_and_smoke(delta)
	_step_clouds(delta)
	_update_tactical_grid()
	_step_target_ring(delta)

	if not _active_doors.is_empty():
		var done_doors: Array[Vector2i] = []
		for dk_raw in _active_doors.keys():
			var key: Vector2i = dk_raw
			if not _prop_nodes.has(key):
				done_doors.append(key)
				continue
			var pd: Dictionary = _prop_nodes[key]
			if pd["door_pivot"] == null:
				done_doors.append(key)
				continue
			var goal_ang := 95.0 if bool(pd["door_open"]) else 0.0
			var ang := lerpf(float(pd["door_ang"]), goal_ang, 1.0 - exp(-8.0 * delta))
			if absf(ang - goal_ang) < 0.08:
				ang = goal_ang
				done_doors.append(key)
			pd["door_ang"] = ang
			(pd["door_pivot"] as Node3D).rotation_degrees.y = ang
		for key in done_doors:
			_active_doors.erase(key)

	_update_torch_pool(delta)
	_step_combat_vfx(delta)
	_step_chalk_dust(delta)

	for i in range(floating_popups.size() - 1, -1, -1):
		var fp := floating_popups[i]
		fp["t"] = float(fp["t"]) + delta
		if float(fp["t"]) >= float(fp["max_t"]):
			floating_popups.remove_at(i)

	for i in range(_active_bootprints.size() - 1, -1, -1):
		var bp := _active_bootprints[i]
		bp["t"] = float(bp["t"]) + delta
		var frac := float(bp["t"]) / 2.6
		if frac >= 1.0:
			(bp["node"] as Node3D).queue_free()
			_active_bootprints.remove_at(i)
		else:
			(bp["mat"] as StandardMaterial3D).albedo_color.a = float(bp["max_a"]) * (1.0 - smoothstep(0.30, 1.0, frac))

	for i in range(_active_blood_stains.size() - 1, -1, -1):
		var bs := _active_blood_stains[i]
		bs["t"] = float(bs["t"]) + delta
		var frac := float(bs["t"]) / 18.0
		if frac >= 1.0:
			_strike_paint.release("stain",bs.node)
			_active_blood_stains.remove_at(i)
		else:
			(bs["mat"] as StandardMaterial3D).albedo_color.a = float(bs["max_a"]) * (1.0 - smoothstep(0.65, 1.0, frac))

	if _move_marker_t > 0.0:
		_move_marker_t = maxf(0.0, _move_marker_t - delta)
		_move_marker.visible = _move_marker_t > 0.02
		var sc := 0.85 + 0.20 * (1.0 - _move_marker_t / 0.45)
		_move_marker.scale = Vector3(sc, 0.06, sc)

	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)

	_update_camera(1.0 - exp(-12.0 * delta), delta)
	if _vault: _vault.tick(delta)
	_mantle.update_pose(delta)


func _step_combat_vfx(delta: float) -> void:
	if _impact_flash_t > 0.0:
		_impact_flash_t = maxf(0.0, _impact_flash_t - delta)
		var f := _impact_flash_t / 0.14
		_impact_flash_light.light_energy = _impact_flash_max_e * f * f
		_impact_flash_light.visible = _impact_flash_t > 0.005

	var slash_dt := delta * (0.10 if _hero_hitstop_t > 0.0 else 1.0)
	for i in range(_active_slashes.size() - 1, -1, -1):
		var sl := _active_slashes[i]
		sl["t"] = float(sl["t"]) + slash_dt * 3.8
		if float(sl["t"]) >= 1.0:
			_strike_paint.release("arc",sl.node)
			_active_slashes.remove_at(i)
		else:
			(sl["mat"] as ShaderMaterial).set_shader_parameter("progress", float(sl["t"]))

	for i in range(_active_flares.size() - 1, -1, -1):
		var fl := _active_flares[i]
		fl["t"] = float(fl["t"]) + delta
		var frac := float(fl["t"]) / float(fl["max_t"])
		if frac >= 1.0:
			_strike_paint.release("burst",fl.node)
			_active_flares.remove_at(i)
		else:
			var nd: Node3D = fl["node"]
			var sc := float(fl["base_s"]) * (0.45 + sin(frac * PI) * 0.95)
			nd.scale = Vector3(sc, sc, sc)
			(fl["mat"] as StandardMaterial3D).albedo_color.a = 1.0 - smoothstep(0.35, 1.0, frac)

	_fury.tick(delta)
	if _grasp.state!=0:_grasp.tick(delta)
	_clash.tick(delta)
	_relic.tick(delta)

	for i in range(_active_blood_drops.size() - 1, -1, -1):
		var bd := _active_blood_drops[i]
		bd["t"] = float(bd["t"]) + delta
		var nd: Node3D = bd["node"]
		var v: Vector3 = bd["vel"]
		v.y -= 12.0 * delta
		var np := nd.position + v * delta
		if np.y <= 0.018 or float(bd["t"]) >= float(bd["max_t"]):
			if np.y <= 0.03 and _active_blood_stains.size() < 24:
				var c: Color = bd["col"]
				var stain := _make_blood_stain_quad(randf_range(0.18, 0.34), Color(c.r, c.g, c.b, 0.62), _vfx_root, Vector3(np.x, 0.015, np.z))
				_active_blood_stains.append(stain)
			_strike_paint.release("drop",nd as MeshInstance3D)
			_active_blood_drops.remove_at(i)
		else:
			bd["vel"] = v
			nd.position = np
			var bspd := v.length()
			if bspd > 0.2:
				var bdir := v / bspd
				var ref_u := Vector3.RIGHT if absf(bdir.y) > 0.92 else Vector3.UP
				var bside := bdir.cross(ref_u).normalized()
				var bfwd := bside.cross(bdir).normalized()
				nd.basis = Basis(bside, bdir, bfwd)
				nd.scale = Vector3(0.75, clampf(bspd * 0.55, 0.95, 2.8), 0.75)

	for i in range(_active_bolts.size() - 1, -1, -1):
		var bt := _active_bolts[i]
		if bt.has("relic"):
			if not _relic.ready(bt,delta):continue
			var power_pt:Vector3=bt.to
			if int(bt.damage)>0 and _relic.seen(bt.dg):
				_projectile_reaction(bt,(power_pt-(bt["from"] as Vector3)).normalized())
				_feedback(power_pt+Vector3.UP*1.04,"−%d"%int(bt.damage),bt.col,.93,false)
			if bt.has("kill_ev"):_execute_impact(bt.kill_ev)
			_active_bolts.remove_at(i)
			continue
		var travel:=delta
		if bt.has("release"):
			bt.release=float(bt.release)-delta
			if bt.release>0.:continue
			travel=clampf(-float(bt.release),.0,delta)
			bt.erase("release")
			# A later command cannot redirect an earlier shot. If the pose
			# changed in a skipped frame the stored start still resolves it.
			if is_instance_valid(_form) and bt.serial==_form.serial and _hero_action_kind=="ranged" and _form.aim_world!=Vector3.ZERO:
				var origin:Vector3=_form.aim_world
				var line:Vector3=bt.to-origin
				if line.length()>.14 and origin.distance_to(_hero_world_pos)<2.65:
					bt["from"]=origin
					var ahead:=line.normalized()
					var cross0:=ahead.cross(Vector3.UP if absf(ahead.y)<.92 else Vector3.RIGHT).normalized()
					bt.node.basis=Basis(cross0,ahead,cross0.cross(ahead))
					if bt.has("frame"):bt.frame=bt.node.basis
					if bt.has("length"):bt.length=line.length()
			bt.node.show()
			_shot_sound(str(bt.projectile))
		var spd := float(bt.get("speed", 4.2))
		bt["t"] = float(bt["t"]) + travel * spd
		if float(bt["t"]) >= 1.0:
			var hit_p: Vector3 = bt["to"]
			var dg_b: Vector2i = bt.get("dg", Vector2i(-9999, -9999))
			if _pending_attack_grid == dg_b:
				_pending_attack_grid = Vector2i(-9999, -9999)
				_pending_attack_mid = 0
			if bool(bt.get("is_arrow", false)):
				var dmg_a := int(bt.get("dmg", 0))
				var blk_a := bool(bt.get("blocked", false))
				var mis_a := bool(bt.get("missed", false))
				if blk_a:
					_execute_impact({"kind": "block_fx", "mp":hit_p,"hero":bt.get("hero",false)})
				elif mis_a:
					_execute_impact({"kind":"miss_fx","projectile":true,"mp":hit_p-Vector3.UP*.44,"hero":bt.get("hero",false)})
				else:
					var pdir := hit_p - (bt["from"] as Vector3)
					pdir.y = 0.0
					pdir = pdir.normalized() if pdir.length() > 0.01 else Vector3.FORWARD
					var plant:=bool(bt.get("plant",false))
					var victim:=bool(bt.get("hero",false))
					var tint:=Color("ff6555") if victim else Color("ffe397")
					if not bt.get("woven",false):_clash.impact(hit_p,pdir,tint,dmg_a>=8,plant)
					if not plant and not bt.get("woven",false):
						_spawn_impact_sparks(hit_p,pdir,10,tint)
						_spawn_impact_flare(hit_p,tint,.578)
						_trigger_impact_flash(hit_p,tint,1.944)
					if dmg_a>0:
						if not plant:_spawn_blood_burst(hit_p,pdir,5,bt.get("blood_col",Color(.45,.04,.03,.89)))
						_projectile_reaction(bt,pdir)
						_feedback(hit_p+Vector3.UP*.62,"−%d"%dmg_a,Color("8ae287") if plant else tint,.834,victim)
					if bt.get("woven",false):
						_soundscape.play("cloth_drop",-8.8,1.13)
					elif dmg_a<=0:
						_soundscape.play("graze",-7.1)
					else:
						_soundscape.play("stone" if bt.projectile in ["stone","rock","sling"] else "arrow",-4.2,randf_range(.948,1.067),4)
			else:
				var bc: Color = bt["col"]
				var damage:=int(bt.get("damage",0))
				if bt.has("school"):
					_clash.spell(hit_p,int(bt.school),bc)
					if damage>0:
						_projectile_reaction(bt,(hit_p-(bt["from"] as Vector3)).normalized())
						_feedback(hit_p+Vector3.UP*.68,"−%d"%damage,Color("ff7254") if bt.hero else bc,.84,bt.hero)
				else:
					_spawn_impact_sparks(hit_p,Vector3.UP,12,bc)
				_spawn_impact_flare(hit_p,bc,.939)
				_trigger_impact_flash(hit_p,bc,4.03)
				_soundscape.hit_spell(int(bt.get("school",0)))
			var kev: Dictionary = bt.get("kill_ev", {})
			if not kev.is_empty():
				_execute_impact(kev)
			(bt["node"] as Node3D).queue_free()
			_active_bolts.remove_at(i)
		else:
			var np := (bt["from"] as Vector3).lerp(bt["to"] as Vector3, float(bt["t"]))
			if bt.get("woven",false):_strike_paint.snare.fly(bt.node,bt.frame,np,float(bt.t),reduced_motion)
			else:(bt["node"] as Node3D).position = np
			if bt.has("plume"):
				var length:=minf(3.4,float(bt.length)*float(bt.t)-.32)
				bt.plume.visible=length>.16 and not reduced_motion and not is_first_person()
				if bt.plume.visible:bt.plume.scale=Vector3(1.,length,1.)
			if bt.has("arc"):bt.arc.follow(float(bt.t),reduced_motion)
			if bt.has("school"):
				_clash.streak(np,((bt["to"] as Vector3)-(bt["from"] as Vector3)).normalized(),int(bt.school),bt.col)


func _projectile_reaction(bolt:Dictionary,dir:Vector3)->void:
	if bolt.get("hero",false):
		if is_instance_valid(_pose):_pose.react("hurt")
		var damage:=int(bolt.get("dmg",bolt.get("damage",0)))
		if damage>0:hero_hurt.emit(clampf(.18+damage*.061,.2,.84))
		return
	var mid:=int(bolt.get("mid",0))
	if not _monsters.has(mid):return
	var md:Dictionary=_monsters[mid]
	if md.get("is_plant",false) or md.grid!=bolt.dg:return
	md.hit_t=.201
	md.last_hit_dir=dir
	md.knock_vel=Vector3(dir.x,0.,dir.z)*1.71

func _update_torch_pool(delta: float = 0.016) -> void:
	# 火把优先级排序改为 0.25s 节流（角色位移 > 0.45m 或地图/火把状态变更时立即重排）
	# 同时纳入：1) 主角左手手持火把（最高优先级，绝不新增额外灯！）；2) 墙面点燃火把；3) 掉落地面仍在燃烧的火把
	_torch_sort_cd -= delta
	var cur_cdist := 0.0 if is_first_person() else _cam_dist
	var need_sort := _torch_cached_scored.is_empty() or _torch_sort_cd <= 0.0 or _torch_sort_pos.distance_squared_to(_hero_world_pos) > 0.64 or absf(cur_cdist - _torch_sort_cam_dist) > 2.5 or hero_has_torch or (not _dropped_torches.is_empty())
	if need_sort:
		_torch_sort_cd = 0.18 if (hero_has_torch or not _dropped_torches.is_empty()) else 0.30
		_torch_sort_pos = _hero_world_pos
		_torch_sort_cam_dist = cur_cdist
		var scored: Array[Array] = []
		if hero_has_torch and hero_torch_lit:
			var hfp := _hero_world_pos + Vector3(0.0, 1.32, 0.0) + Vector3(sin(_hero_yaw), 0.0, cos(_hero_yaw)) * 0.42
			if _hero_torch_tip and is_instance_valid(_hero_torch_tip):
				hfp = _hero_torch_tip.global_position
			var hlp := hfp + Vector3(0.0, 0.16, 0.0)
			scored.append([-100.0, {"light_pos": hlp, "flame_pos": hfp, "phase": 0.7, "energy_mul": 1.15, "tkey": "__HERO__"}])
		var range_r := 26.0 if _is_mobile_perf else 38.0
		var range2 := range_r * range_r
		# 屏外墙面火把动态隐藏并彻底关闭 AnimationPlayer（active=false），按当前视距留足 7m+ 余量绝不穿帮！
		var vis_r := 26.0 if is_first_person() else clampf(cur_cdist * 1.15 + 7.0, 22.0, 32.0)
		var vis_r2 := vis_r * vis_r
		var anim_r := minf(vis_r, 16.0 if _is_mobile_perf else 28.0)
		var anim_r2 := anim_r * anim_r
		var show_unseen := is_first_person() or not RealmKit.supports(current_branch)
		var to_mount: Array[Vector2i] = []
		for wk in _wall_torches:
			var td: Dictionary = _wall_torches[wk]
			var is_act := bool(td["active"])
			var is_lit := is_act and str(td.get("state", "lit")) == "lit"
			var lp: Vector3 = td["light_pos"]
			var d2 := lp.distance_squared_to(_hero_world_pos)
			if is_act and d2 < vis_r2 and (show_unseen or int(td["vis"]) > 0):
				if td.node == null:
					to_mount.append(wk)
				else:
					_set_sconce_playing(td, is_lit and d2 < anim_r2)
			elif td.node != null:
				_release_wall_torch(td)
			if not is_lit:
				continue
			if d2 < range2:
				var prio := d2 * (0.60 if int(td["vis"]) >= 2 else (1.05 if int(td["vis"]) == 1 else 1.25))
				# 当前阴影火把加 0.62 迟滞权重，防止在两把火把中点走动时阴影频繁来回跳闪重绘 6 面立方体贴图！
				if str(td.get("tkey", "")) == _active_shadow_torch_key:
					prio *= 0.62
				scored.append([prio, td])
		# Return every departing instance before allocating another one.
		for wk in to_mount:
			var td: Dictionary = _wall_torches[wk]
			_bind_wall_torch(wk, td)
			_set_sconce_playing(td, td.state == "lit" and (td.light_pos as Vector3).distance_squared_to(_hero_world_pos) < anim_r2)
		for dt in _dropped_torches:
			if not bool(dt["lit"]):
				continue
			var dp: Vector3 = dt["pos"]
			var d2 := dp.distance_squared_to(_hero_world_pos)
			if d2 < range2:
				var frac := clampf(float(dt["burn_t"]) / maxf(0.1, float(dt["burn_max"])), 0.0, 1.0)
				scored.append([d2 * 0.55, {"light_pos": dp + Vector3(0.0, 0.28, 0.0), "flame_pos": dp + Vector3(0.0, 0.14, 0.0), "phase": float(dt["phase"]), "energy_mul": 0.18 + 0.82 * frac, "tkey": "__DROP__"}])
		scored.sort_custom(func(a, b): return a[0] < b[0])
		_torch_cached_scored = scored
		_active_shadow_torch_key = str(scored[0][1].get("tkey", "")) if not scored.is_empty() else ""

	elif delta < 0.024 and _free_sconces.size() < 4 and _torches_root.get_child_count() < 16 and not _wall_torches.is_empty():
		# A small reserve for exploring a new hall. At most one per idle frame.
		_free_sconces.append(_make_torch_fixture())

	var scored := _torch_cached_scored
	var pool_n := _torch_pool.size()
	for i in range(pool_n):
		var slot := _torch_pool[i]
		var omni: OmniLight3D = slot["light"]
		var cp: CPUParticles3D = slot["sparks"]
		if i < scored.size():
			var td: Dictionary = scored[i][1]
			var lp: Vector3 = td["light_pos"]
			var fp: Vector3 = td["flame_pos"]
			if _vault:
				var height_scale: float = _vault.sconce_height(td)
				lp.y *= height_scale
				fp.y *= height_scale
			var ph := float(td["phase"])
			var emul := float(td.get("energy_mul", 1.0))
			var fl := 1.0 + (0.038 if emul > 0.4 else 0.16) * sin(_time_s * 4.0 + ph) + (0.018 if emul > 0.4 else 0.08) * cos(_time_s * 8.2 + ph * 1.37)
			var is_sh := (i < _max_shadow_torches)
			if _is_mobile_perf and is_sh and not hero_has_torch:
				omni.position = lp
			else:
				var jitter := Vector3(sin(_time_s * 11.3 + ph) * 0.012, cos(_time_s * 14.1 + ph) * 0.010, cos(_time_s * 9.7 + ph) * 0.012)
				omni.position = lp + jitter
			var was_vis := omni.visible
			omni.visible = true
			var base_e := 4.45 if is_sh else 3.85
			if _vault:
				var radius: float = slot["original_range"]
				var lit_wall: bool = _vault.uses_sconce(td)
				if lit_wall:
					# Keep the emissive heart of the torch but cut off its reach
					# before several sconces bleach the same section of paving.
					base_e *= .525
					radius *= .625
				if not is_equal_approx(omni.omni_range, radius):
					omni.omni_range = radius
			var want_e := maxf(0.12, base_e * fl * emul)
			var cur_tk := str(td.get("tkey", ""))
			if not was_vis or str(slot.get("tkey", "")) == "":
				omni.light_energy = want_e
			else:
				omni.light_energy = lerpf(omni.light_energy, want_e, 1.0 - exp(-9.0 * delta))
			slot["tkey"] = cur_tk
			cp.position = fp + Vector3(0.0, 0.14 + (_torches_root.position.y if _torches_root else 0.0), 0.0)
			# 手机端拉远俯视（>14.5m）时 3cm 火星已小于 1 像素，关闭粒子发射省下 6 次 CPU 粒子模拟与绘制调用
			var show_sparks := emul > 0.18 and (not _is_mobile_perf or is_first_person() or _cam_dist <= 14.5) and (not RealmKit.supports(current_branch) or int(td.get("vis",2)) > 0 or is_first_person())
			if cp.emitting != show_sparks:
				cp.emitting = show_sparks
			if cp.visible != show_sparks:
				cp.visible = show_sparks
		else:
			omni.visible = false
			slot["tkey"] = ""
			cp.emitting = false
			cp.visible = false

	# 更新最近 2 盏壁挂火把的空间 3D 实时燃烧噼啪循环音！
	if need_sort:
		for ti in range(_sfx_torch_3d.size()):
			var p3 := _sfx_torch_3d[ti]
			if ti < scored.size():
				var fp: Vector3 = scored[ti][1]["flame_pos"]
				p3.position = fp
				if not p3.playing and p3.stream != null:
					var slen := p3.stream.get_length()
					p3.play(randf() * minf(2.0, slen * 0.5) if slen > 0.2 else 0.0)
			else:
				if p3.playing:
					p3.stop()


func _update_camera(alpha: float, delta: float = 0.016) -> void:
	var shake := Vector3.ZERO
	if _shake_t > 0.0 and not reduced_motion:
		shake = Vector3(sin(_time_s * 55.0) * _shake_mag, cos(_time_s * 62.0) * _shake_mag * 0.4, cos(_time_s * 48.0) * _shake_mag) * (_shake_t / 0.16)

	if is_first_person():
		_fp_yaw = lerp_angle(_fp_yaw, _fp_goal_yaw, 1.0 - exp(-18.0 * delta))
		_fp_pitch = lerpf(_fp_pitch, _fp_goal_pitch, 1.0 - exp(-18.0 * delta))

		# 真实身体第一人称：主角躯干实时紧跟视线转身，摄像机直接安装在真实 Head 骨骼眼眶位置！
		var eye_fwd := Vector3(-sin(_fp_yaw), 0.0, -cos(_fp_yaw))
		if _hero_root:
			_hero_root.rotation.y = wrapf(_fp_yaw + PI, -PI, PI)

		var raw_eye_y := _hero_world_pos.y + 1.32
		var raw_head_fwd := 0.0
		if _hero_skel and _hero_head_idx >= 0:
			var head_w := (_hero_skel.global_transform * _hero_skel.get_bone_global_pose(_hero_head_idx)).origin
			# 眼睛在 Head 骨骼上方约 0.14m；挥砍或奔跑前倾时同步跟踪头部水平前探，避免镜头滞后卡进铁领口！
			raw_eye_y = maxf(head_w.y + _hero_eye_y_add, _hero_world_pos.y + 1.08)
			raw_head_fwd = clampf((head_w - _hero_world_pos).dot(eye_fwd), -0.06, 0.45)
		var smooth_k := 10.0 if _hero_atk_active else 20.0
		var lunge_fwd := _hero_model.position.z if _hero_model != null else 0.0
		var lunge_side := _hero_model.position.x if _hero_model != null else 0.0
		var raw_eye_fwd := _hero_eye_fwd + maxf(lunge_fwd, raw_head_fwd)
		if alpha >= 0.99:
			_fp_eye_y_smooth = raw_eye_y
			_fp_eye_fwd_smooth = raw_eye_fwd
		else:
			_fp_eye_y_smooth = lerpf(_fp_eye_y_smooth, raw_eye_y, 1.0 - exp(-smooth_k * delta))
			_fp_eye_fwd_smooth = lerpf(_fp_eye_fwd_smooth, raw_eye_fwd, 1.0 - exp(-18.0 * delta))

		# 真实眼眶黄金位置（随前踏与绕角侧移同步移动，并做墙体裁剪防止贴墙挥砍时镜头钻进石砖内部！）
		var eye_right := _hero_root.global_transform.basis.x if _hero_root != null else Vector3.RIGHT
		var eye_off := eye_fwd * _fp_eye_fwd_smooth + eye_right * lunge_side
		if _is_xz_point_inside_wall(Vector3(_hero_world_pos.x + eye_off.x, 0.0, _hero_world_pos.z + eye_off.z), 0.18):
			eye_off = _clamp_lunge_arc_world(_hero_world_pos, eye_off, Vector3.ZERO, 1.0, 0.18)
		var eye_pos := Vector3(_hero_world_pos.x + eye_off.x, _fp_eye_y_smooth, _hero_world_pos.z + eye_off.z) + shake
		_cam_pivot.position = eye_pos
		_cam.position = Vector3.ZERO
		_cam.rotation = Vector3(_fp_pitch, _fp_yaw, 0.0)
		return

	_cam_yaw = lerpf(_cam_yaw, _goal_yaw, alpha)
	_cam_pitch = lerpf(_cam_pitch, _goal_pitch, alpha)
	_cam_dist = lerpf(_cam_dist, _goal_dist, alpha)
	var target_focus := _hero_world_pos + Vector3(0.0, 0.55, 0.0)
	_cam_focus = _cam_focus.lerp(target_focus, alpha)

	var pitch_r := deg_to_rad(_cam_pitch)
	var yaw_r := deg_to_rad(_cam_yaw)
	var shot_distance: float = _vault.framed_distance(_cam_dist, delta) if _vault else _cam_dist
	_encounter.update(self,delta,yaw_r,pitch_r,shot_distance)
	shot_distance+=_encounter.pull
	var horiz := cos(pitch_r) * shot_distance
	var offset := Vector3(sin(yaw_r) * horiz, sin(pitch_r) * shot_distance, cos(yaw_r) * horiz)
	_cam_pivot.position = _cam_focus + _encounter.lead + shake
	_cam.position = offset
	_cam.look_at(_cam_pivot.position, Vector3.UP)
	if _hero_top_ring and is_instance_valid(_hero_top_ring):
		var show_hr := is_top_down() and _hero_initialized and not hero_dead
		if _hero_top_ring.visible != show_hr:
			_hero_top_ring.visible = show_hr
		if show_hr:
			_hero_top_ring.position = _hero_world_pos + Vector3(0.0, 0.028, 0.0)


func _spawn_glb(path: String, pos: Vector3, rot_y_deg: float, scl: Vector3, parent: Node3D) -> Node3D:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	var ps := _scene_cache[path] as PackedScene
	if ps == null:
		return Node3D.new()
	var inst := ps.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	inst.scale = scl
	parent.add_child(inst)
	return inst


func _apply_env_materials(node: Node, stone_mat: Material, is_tree: bool = false) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if _is_mobile_perf else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mesh := mi.mesh
		if mesh:
			for s in range(mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				var mn := mat.resource_name.to_lower() if mat else ""
				if is_tree:
					mi.set_surface_override_material(s, _mat_tree_pbr)
				elif stone_mat != null and (mn.contains("floor") or mn.contains("wall") or mn.contains("trim") or mn.contains("recess") or mn.contains("fountainstone")):
					mi.set_surface_override_material(s, stone_mat)
				elif mn.contains("sapphirewater"):
					mi.set_surface_override_material(s, _mat_water_shader)
				elif mat is BaseMaterial3D:
					var bm := mat.duplicate() as BaseMaterial3D
					bm.texture_filter = _tex_filter_mode
					if (mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) != 0 and bm.albedo_texture == null:
						bm.vertex_color_use_as_albedo = true
						bm.vertex_color_is_srgb = false
					if mn.contains("oak") or mn.contains("wood"):
						bm.cull_mode = BaseMaterial3D.CULL_DISABLED
						bm.albedo_color = bm.albedo_color * Color(0.76, 0.70, 0.64)
					mi.set_surface_override_material(s, bm)
	for ch in node.get_children():
		_apply_env_materials(ch, stone_mat, is_tree)


func _ensure_char_vc_shaders() -> void:
	if _char_vc_shader_opaque != null:
		return
	var body := Regalia.INLAY + """
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.5;
uniform float bounce_lift : hint_range(0.0, 1.0) = 0.0;
uniform float champion = 0.0;
uniform float item_sheen = 0.0;
uniform vec4 thread_dye = vec4(0.);
uniform float scales = 0.;
uniform float russet = 0.;
uniform float braid = 0.;
uniform float hostile = 0.0;
uniform float bespoke = 0.0;
uniform float steel = 0.0;
uniform float fabric = 0.0;
uniform vec3 status_color : source_color = vec3(0.0);
uniform float status_tint : hint_range(0.0, 2.0) = 0.0;
uniform float status_rim : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	vec3 base = COLOR.rgb * albedo_color.rgb;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.45);
	float hi = max(base.r,max(base.g,base.b));
	vec3 soft = base * (1.46 / (1.0 + hi*1.54));
	// Treat white hair and skin separately from the metal on the pauldrons.
	base = mix(base,soft,champion);
	base *= vec3(1.0+.24*fabric,1.0+.067*fabric,1.0+.125*fabric);
	if(thread_dye.a>.0) {
		float fold=clamp(.338+1.13*hi,.348,1.084);
		base=mix(base,thread_dye.rgb*fold,thread_dye.a);
	}
	float horn=1.-smoothstep(.25,.62,hi);
	base+=scales*horn*vec3(.025,.123,.206)*(.45+hi+.86*rim);
	base+=russet*horn*vec3(.23,.081,.039)*(.26+hi+.89*rim);
	float gilt=0.;
	if(braid>.5) {
		vec2 q=UV2;
		float w=clamp(fwidth(q.y),.018,.079);
		float h=q.y+.088*abs(q.x-.5);
		if(braid>1.5) {
			float ribbon=abs(fract((q.x+.12*sin(q.y*3.7)+q.y*.23)*6.)-.5);
			base*=.64+.36*smoothstep(.07,.38,ribbon);
			base+=vec3(.14,.074,.013)*smoothstep(.27,.47,ribbon)*smoothstep(.36,.85,q.y);
		} else {
			float rimline=1.-smoothstep(.037,.056+w*.61,abs(h-.225));
			float cord=1.-smoothstep(.009,.017+w*.42,abs(h-.338));
			float high=1.-smoothstep(.017,.038+w*.22,abs(h-.873));
			float stars=1.-smoothstep(.054,.088+w*.46,abs(fract(q.x*9.)-.5)*.33+abs(h-.221));
			base*=.71+.31*smoothstep(.29,.46,h);
			gilt=max(.8*rimline+.19*stars,max(.52*cord,.72*high));
		}
	}
	if(livery>.5 && livery<2.5) {
		gilt=inlay(UV2);
		if(livery>1.5) {
			float radius=length(UV2-.5)*2.;
			float inset=smoothstep(.26,.34,radius)*(1.-smoothstep(.81,.86,radius));
			base=mix(base,base*.218+vec3(.016,.072,.118),inset);
			base=mix(base,vec3(.042,.316,.397),1.-smoothstep(.123,.212,radius));
		}
	}
	float warm=smoothstep(.016,.11,base.r-base.b);
	float old_gold=warm*enamel;
	base=mix(base,vec3(.91,.582,.167),gilt*.88);
	base=mix(base,base*vec3(1.14,1.08,.93),old_gold);
	ALBEDO = base;
	METALLIC = mix(mix(metallic_val,.39,steel),.56,gilt);
	ROUGHNESS = mix(mix(max(.48,roughness_val),.325,steel),.36,gilt);
	SPECULAR = mix(.21,.47,steel);
	float hemi = .35+.65*ndv;
	vec3 edge = mix(vec3(.19,.55,.84),vec3(1.,.69,.32),smoothstep(-.41,.47,NORMAL.x));
	vec3 em = base * vec3(1.,.81,.7) * (bounce_lift * (1.0 - bespoke * 0.72) * hemi) * (.46+champion*.69);
	em += edge * rim * (.04+.288*champion) * (.75+.25*NORMAL.y) * (1.0 - bespoke * 0.45);
	vec3 reflection = reflect(-VIEW,NORMAL);
	float sky = smoothstep(-.18,.12,reflection.y);
	float band = 1.-smoothstep(.0,.105,abs(reflection.y-.19-reflection.x*.11));
	em += steel*(.48+hi)*mix(vec3(.144,.070,.036),vec3(.17,.267,.352),sky)*(.52+1.03*band);
	em += steel * (.204+rim) * smoothstep(.72,1.,reflection.x) * vec3(.69,.31,.12);
	// Warm reflected lantern light lifts facial planes under the brow without
	// turning pale hair into a flat white patch. Use view-space normals so
	// the figure also reads against a window or when orbiting the camera.
	float face_light = smoothstep(-.37,.97,dot(NORMAL,normalize(vec3(-.46,-.04,.86))));
	float wrap = (.19+.39*face_light)*(1.-.61*smoothstep(.59,.97,hi));
	em += champion*base*vec3(1.,.88,.77)*wrap*(1.-.81*steel);
	em += champion*edge*pow(1.-ndv,4.)*.18;
	em += steel*vec3(.157,.208,.271)*(.31+.69*max(0.,NORMAL.y));
	float sky_mark=1.-smoothstep(.026,.17,abs(reflection.y-.63+.28*reflection.x));
	float seam=1.-smoothstep(.0,.087,abs(reflection.y+.29+reflection.x*.22));
	em += steel*(vec3(.17,.286,.416)*sky_mark+vec3(.225,.132,.041)*seam)*(.43+hi);
	em += old_gold*vec3(.241,.137,.032)*(.38+.62*face_light);
	em += gilt*vec3(.335,.189,.048)*(.43+.57*face_light);
	em += complexion*base*vec3(.94,1.01,1.08)*(.125+.29*face_light)*smoothstep(.043,.265,hi);
	em += champion*edge*rim*.19;
	em += fabric*base*vec3(.34,.22,.40)*(.31+.69*face_light);
	// A diffuse sky reflection separates dark coats and wings from basalt.
	// Suppress legacy grey coat lift on calibrated bespoke Blender 5.2 monsters
	// so dark obsidian/crimson/glacial armor matches physical AgX contrast.
	float coat=(1.-champion)*(1.-bespoke*.94)*(1.-smoothstep(.06,.32,hi));
	float up=clamp(NORMAL.y*.64+.55,0.,1.);
	vec3 mantle=sqrt(max(base,vec3(0.)))*vec3(.243,.28,.322)*(.45+.84*up);
	mantle+=vec3(.164,.234,.318)*rim*(.56+up);
	mantle+=(vec3(.031,.036,.044)+vec3(.12,.154,.198)*up*up)*smoothstep(.0007,.016,hi);
	em += coat*mantle;
	if(bespoke > 0.5) {
		float lo = min(base.r, min(base.g, base.b));
		float chroma = hi - lo;
		float hot_core = smoothstep(0.45, 0.88, hi) * smoothstep(0.22, 0.58, chroma);
		em += base * hot_core * 0.34;
	}
	// Warm key on one side, cool glancing light along the other. This is
	// additive on the existing surface, not a through-wall outline pass.
	float moon=smoothstep(-.48,.37,NORMAL.x);
	float steep=smoothstep(.65,.97,abs(INV_VIEW_MATRIX[2].y));
	vec3 high=mix(vec3(.39,.656,.845),vec3(1.,.585,.316),moon);
	float crest=pow(1.-ndv,3.04)*(.551+.217*steep);
	em+=hostile*(high*(crest+.078*up*up)+base*vec3(.219,.172,.157))*(1.-min(.7,status_tint*2.));
	if(item_sheen>0.){
		float lit=(.33+steel*.47)*(.36+1.02*rim+.69*seam+.22*hi);
		em+=vec3(.081,.83,.772)*lit*item_sheen;
	}
	em += base * status_color * status_tint + status_color * (rim * status_rim);
	EMISSION = em;
"""
	_char_vc_shader_opaque = Shader.new()
	_char_vc_shader_opaque.code = "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley, specular_schlick_ggx;\n" + body + "}\n"
	_char_vc_shader_alpha = Shader.new()
	_char_vc_shader_alpha.code = "shader_type spatial;\nrender_mode cull_disabled, diffuse_burley, specular_schlick_ggx, depth_draw_opaque;\n" + body + "\tALPHA = 0.40;\n}\n"


func _apply_char_materials(node: Node, tint: Color, gear: String = "", mon_sym: String = "", mon_zh: String = "", is_bespoke: bool = false) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# 扩大骨骼网格视锥裁剪余量并禁用遮挡剔除，防止顶视图/广角边缘把飞行/爬行/高速动画怪物误裁剪消失
		mi.extra_cull_margin = maxf(mi.extra_cull_margin, 3.0)
		mi.ignore_occlusion_culling = true
		var champion := gear != "" or (_hero_root != null and _hero_root.is_ancestor_of(mi))
		var part := String(mi.name).to_lower()
		var design := Regalia.prepare(mi, part, gear) if champion else 0
		var mesh := mi.mesh
		if mesh:
			for s in range(mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				var bm: StandardMaterial3D = (mat.duplicate() as StandardMaterial3D) if (mat is StandardMaterial3D) else StandardMaterial3D.new()
				var has_vc: bool = (int(mesh.surface_get_format(s)) & Mesh.ARRAY_FORMAT_COLOR) != 0
				if has_vc and bm.albedo_texture == null:
					# 全部 Polyfork & Blender 角色/怪物为顶点色模型：使用共享着色器将暖底亮与状态光乘在 COLOR_0 上，彻底杜绝纯白发灰
					_ensure_char_vc_shaders()
					var shm := ShaderMaterial.new()
					shm.shader = _char_vc_shader_opaque
					shm.set_shader_parameter("albedo_color", bm.albedo_color * tint)
					shm.set_shader_parameter("metallic_val", minf(bm.metallic, 0.30 if _is_mobile_perf else 0.42))
					shm.set_shader_parameter("roughness_val", clampf(bm.roughness, 0.36, 0.68))
					shm.set_shader_parameter("bounce_lift", 0.24 if _is_mobile_perf else 0.16)
					shm.set_shader_parameter("champion", 1.0 if champion else 0.0)
					if champion:
						shm.set_shader_parameter("livery",float(design))
						if design==3:
							if part=="garment-hair":shm.set_shader_parameter("braid",2.)
							elif _human_archer or _hero_species_key.begins_with("drac_") or _hero_species_key in ["minotaur","tengu"]:
								shm.set_shader_parameter("braid",1.)
						if gear == "" and part in ["mesh_0","body","head"]:
							shm.set_shader_parameter("complexion",1.0)
						if part in ["garment-robe", "garment-helmet", "garment-belt", "garment-book"]:
							shm.set_shader_parameter("enamel", 1.0)
						if gear != "":
							var metal := part.contains("metal") or part.contains("blade") or part.contains("edge") or part.contains("head")
							var patina := .88 if metal else (.38 if gear == "shield" else .0)
							if gear == "iron" and not metal and not part.contains("matte"):
								patina = .47
							shm.set_shader_parameter("steel", patina)
							if _is_mobile_perf:
								mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						elif part in ["garment-armour", "garment-helmet", "garment-breastplate", "garment-gauntlets", "garment-pauldrons", "garment-greaves", "garment-vambraces", "garment-tassets"]:
							shm.set_shader_parameter("steel", 1.0)
						elif part in ["garment-robe", "garment-sash", "garment-tabard", "garment-cape"]:
							shm.set_shader_parameter("fabric", 1.0)
						if gear.is_empty():Regalia.dress(shm,_hero_species_key,part,_human_archer)
					else:
						MonsterRegalia.style_monster_shader(shm, part, mon_sym, mon_zh, is_bespoke)
					shm.set_shader_parameter("status_color", Color.BLACK)
					shm.set_shader_parameter("status_tint", 0.0)
					shm.set_shader_parameter("status_rim", 0.0)
					mi.set_surface_override_material(s, shm)
					continue
				bm.texture_filter = _tex_filter_mode
				bm.metallic = minf(bm.metallic, 0.30 if _is_mobile_perf else 0.42)
				bm.roughness = clampf(bm.roughness, 0.36, 0.68)
				bm.rim_enabled = not _is_mobile_perf
				bm.rim = 0.20
				bm.rim_tint = 0.42
				bm.albedo_color = bm.albedo_color * tint
				if bm.albedo_texture != null:
					bm.emission_enabled = true
					bm.emission_texture = bm.albedo_texture
					bm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					bm.emission = Color(1.0, 0.78, 0.56) * tint * (0.12 if _is_mobile_perf else 0.08)
					bm.emission_energy_multiplier = 1.0
				else:
					bm.emission_enabled = false
				mi.set_surface_override_material(s, bm)
	for ch in node.get_children():
		_apply_char_materials(ch, tint, gear, mon_sym, mon_zh, is_bespoke)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var ap := _find_anim_player(ch)
		if ap != null:
			return ap
	return null


func _configure_char_anims(ap: AnimationPlayer) -> void:
	if ap == null:
		return
	for a in ap.get_animation_list():
		var anim := ap.get_animation(a)
		if anim == null:
			continue
		var low := a.to_lower()
		if low.contains("idle") or low.contains("walk") or low.contains("run") or low.contains("fly") or low.contains("crawl"):
			anim.loop_mode = Animation.LOOP_LINEAR
		else:
			anim.loop_mode = Animation.LOOP_NONE


func _play_anim(ap: AnimationPlayer, names: Array[String], speed_scale: float = 1.0, blend: float = 0.14, force_restart: bool = false) -> bool:
	if ap == null:
		return false
	var anims := ap.get_animation_list()
	for target in names:
		for a in anims:
			if a.to_lower().contains(target.to_lower()):
				ap.speed_scale = speed_scale
				if force_restart or ap.current_animation != a or not ap.is_playing():
					ap.play(a, blend)
				return true
	return false


func _is_tile_blocking_walk(gx: int, gy: int, for_hero: bool = true, allow_liquid: bool = false) -> bool:
	var c: Dictionary = cells.get(Vector2i(gx, gy), {})
	var hf := str(c.get("hf", "unseen"))
	if hf == "unseen" or hf.begins_with("wall_") or hf == "tree" or hf == "statue" or hf == "door_closed" or hf == "door_clear" or hf == "door_sealed" or hf == "sea_edge" or hf == "lava_edge":
		return true
	if hf == "water_deep":
		return not (allow_liquid or (for_hero and (hero_can_swim or hero_can_fly)))
	if hf == "lava":
		return not (allow_liquid or (for_hero and hero_can_fly))
	return false


func _is_tile_walkable_or_door(gx: int, gy: int, for_hero: bool = true) -> bool:
	if not _is_tile_blocking_walk(gx, gy, for_hero):
		return true
	var hf := str(cells.get(Vector2i(gx, gy), {}).get("hf", ""))
	return hf == "door_closed" or hf == "door_clear"


func _has_monster_at_grid(g: Vector2i) -> bool:
	for mid in _monsters.keys():
		var md: Dictionary = _monsters[mid]
		if md["grid"] == g and not _dying_monsters.has(mid) and not _missing_monsters.has(mid):
			var att := int(md.get("att", 0))
			# 友方/善意中立（如狐火、召唤物，att>=3）允许换位穿行；中立静止植物（att>=1）不永久封死出口；敌对目标（att==0）严禁走路自动普攻！
			if att >= 3 or (bool(md.get("is_plant", false)) and att >= 1):
				continue
			return true
	var cd: Dictionary = cells.get(g, {})
	if int(cd.get("hv", 0)) >= 2 and typeof(cd.get("hm", null)) == TYPE_DICTIONARY:
		var hm: Dictionary = cd["hm"]
		if int(hm.get("att", 0)) >= 3:
			return false
		return true
	return false


func has_live_monster_at_grid(g: Vector2i) -> bool:
	return _has_monster_at_grid(g)


func get_live_monster_id_at_grid(g: Vector2i) -> int:
	for mid in _monsters.keys():
		if _monsters[mid]["grid"] == g and not _dying_monsters.has(mid) and not _missing_monsters.has(mid) and not bool(_monsters[mid].get("is_plant", false)):
			return mid
	return 0


func notify_attack_intent(target_grid: Vector2i, target_mid: int = 0) -> void:
	_pending_attack_grid = target_grid
	_pending_attack_mid = target_mid
	_pending_attack_t = _time_s


func is_hero_swing_busy() -> bool:
	if _hero_action_kind != "" and (_hero_action_elapsed / maxf(0.1, _hero_action_dur)) < 0.65:
		return true
	return _hero_atk_active and (_hero_atk_elapsed / maxf(0.1, _hero_atk_dur)) < 0.74


func is_hero_pre_impact() -> bool:
	return _hero_atk_active and not _hero_atk_impact_done


func _has_cleave_contact(g: Vector2i) -> bool:
	for extra in _followup_impacts:
		if extra.get("kind")=="hero_hit" and extra.get("dg")==g:
			return true
	return false


func _is_monster_protected_by_hero_attack(mid: int, mg: Vector2i) -> bool:
	for bt in _active_bolts:
		if (bt.get("dg", Vector2i(-9999, -9999)) as Vector2i) == mg:
			return true
	if is_hero_pre_impact():
		if (mid != 0 and mid == _hero_atk_target_mid) or mg == _hero_atk_target_grid or _has_cleave_contact(mg):
			return true
		if grid_to_world(mg.x, mg.y).distance_to(Vector3(_hero_atk_target_world.x, 0.0, _hero_atk_target_world.z)) < TILE * 0.9:
			return true
	if (_time_s - _pending_attack_t) <= 0.90:
		if (mid != 0 and mid == _pending_attack_mid) or mg == _pending_attack_grid:
			return true
	return false


# A bounded slide follows the last acknowledged grid center. Recoil is purely
# visual, so bumps, water, stairs and attacks never produce synthetic input.
func _tile_slide(from: Vector3, to: Vector3, delta: float) -> Vector3:
	var gap := to - from
	var span := maxf(absf(gap.x), absf(gap.z))
	if span < 0.001:
		return to
	return from.lerp(to, minf(1.0, maxf(TILE / 0.145, span * 9.0) * delta / span))


func _step_hero_physics(delta: float) -> void:
	if not _hero_initialized:
		return
	if hero_dead:
		_hero_vel = Vector3.ZERO
		_hero_knock_vel = Vector3.ZERO
		_hero_death_t = minf(1.0, _hero_death_t + delta * 2.2)
		if _hero_model and is_instance_valid(_hero_model):
			var u := _hero_death_t * _hero_death_t * (3.0 - 2.0 * _hero_death_t)
			var y0 := float(_hero_spec.get("y_off", -0.012))
			_hero_model.rotation.x = lerpf(0.0, -PI * 0.48, u)
			_hero_model.rotation.z = lerpf(0.0, 0.14, u)
			_hero_model.position.x = lerpf(_hero_model.position.x, 0.0, 1.0 - exp(-10.0 * delta))
			_hero_model.position.y = lerpf(y0, 0.14, u)
			_hero_model.position.z = lerpf(_hero_model.position.z, 0.0, 1.0 - exp(-10.0 * delta))
		return

	_hero_attack_t = maxf(0.0, _hero_attack_t - delta)
	var cand:=_hero_target_pos
	if _stride_time<1.:
		var step_rate:=1./_stride_seconds
		if _hero_attack_t>.0:step_rate*=2.3
		_stride_time=minf(1.,_stride_time+delta*step_rate)
		var t:=_stride_time
		var f:=t+.666*t*(1.-t)*(2.*t-1.)
		cand=_stride_from.lerp(_hero_target_pos,f)
	var target_y := _get_actor_stair_y(_hero_grid, cand)
	cand.y = lerpf(_hero_world_pos.y, target_y, 1.0 - exp(-25.0 * delta))
	_hero_vel = ((cand - _hero_world_pos) / maxf(delta, 0.0001)).limit_length(HERO_MAX_SPEED)
	_hero_world_pos = cand
	_hero_knock_vel = _hero_knock_vel.move_toward(Vector3.ZERO, 16.0 * delta)
	_hero_recoil = (_hero_recoil + _hero_knock_vel * delta).limit_length(TILE * .115) * exp(-13.0 * delta)
	_hero_root.position = cand + _hero_recoil
	if _stride_commit and not hero_can_fly and _is_puddle_tile(_hero_grid):
		_hero_wet_boot_steps = 5
	var hspd := Vector2(_hero_vel.x, _hero_vel.z).length()
	var prev_yaw := _hero_root.rotation.y
	if is_first_person():
		# A sideways step in first person must not rotate the next direction.
		_hero_yaw = wrapf(_fp_yaw + PI, -PI, PI)
	elif hspd > 0.20 and _hero_attack_t <= 0.0:
		_hero_yaw = atan2(_hero_vel.x, _hero_vel.z)

	var posed_yaw: float = _vault.idle_facing(_hero_yaw, hspd) if _vault else _hero_yaw
	_hero_root.rotation.y = lerp_angle(prev_yaw, posed_yaw, 1.0 - exp((-21.0 if hspd>.2 else -15.0) * delta))
	var yaw_rate := wrapf(_hero_root.rotation.y - prev_yaw, -PI, PI) / maxf(0.001, delta)

	if _hero_model:
		var goal_pitch := clampf(hspd * 0.018, 0.0, 0.091)
		var goal_roll := clampf(-yaw_rate * 0.018 * clampf(hspd / 3.0, 0.0, 1.0), -0.13, 0.13)
		_hero_model.rotation.x = lerpf(_hero_model.rotation.x, goal_pitch, 1.0 - exp(-12.0 * delta))
		_hero_model.rotation.z = lerpf(_hero_model.rotation.z, goal_roll, 1.0 - exp(-12.0 * delta))

	if _hero_attack_t <= 0.0:
		if _hero_anim and (_stride_time<1. or _stride_fresh) and not hero_can_fly:
			var first_tick:=_stride_fresh or "run" not in _hero_anim.current_animation.to_lower()
			if first_tick and _play_anim(_hero_anim,["Run","run","Walk"],1.0,.041):
				var period:=_hero_anim.current_animation_length
				_hero_anim.speed_scale=period*.5/_stride_seconds
				# Start from alternate support feet, including on consecutive
				# single taps separated by any amount of time spent thinking.
				_hero_anim.seek(period*(.573 if _stride_left else .073),true)
		else:
			_update_biped_gait(_hero_anim, hspd, _hero_walk_nat_spd, _hero_run_nat_spd)
	if is_instance_valid(_pose):_pose.tick(delta,hspd,yaw_rate)
	_stride_fresh=false

	_update_hero_foot_grounding(delta, hspd)


func _update_hero_foot_grounding(delta: float, hspd: float) -> void:
	if _hero_step_cd > 0.0:
		_hero_step_cd = maxf(0.0, _hero_step_cd - delta)
	if _hero_skel == null or _hero_lf_idx < 0 or _hero_rf_idx < 0:
		return

	var lf_w := (_hero_skel.global_transform * _hero_skel.get_bone_global_pose(_hero_lf_idx)).origin
	var rf_w := (_hero_skel.global_transform * _hero_skel.get_bone_global_pose(_hero_rf_idx)).origin

	if _hero_lf_shadow: _hero_lf_shadow.visible = true
	if _hero_rf_shadow: _hero_rf_shadow.visible = true
	_place_boot_shadow(_hero_lf_shadow, lf_w, _hero_root.rotation.y, 0.105)
	_place_boot_shadow(_hero_rf_shadow, rf_w, _hero_root.rotation.y, 0.105)

	if not _stride_commit or _stride_time<.76:return
	var at:=lf_w if _stride_left else rf_w
	var ground:=_hero_world_pos.y
	if at.y-ground>.15 and _stride_time<.96:return
	_stride_commit=false
	if hero_can_fly or hero_dead:return
	if world_to_grid(at)!=_hero_grid or at.distance_squared_to(_hero_world_pos)>.84:
		var off:=_stride_dir.orthogonal()*(.14 if _stride_left else -.14)
		at=_hero_world_pos+Vector3(off.x,0.,off.y)
	_on_hero_footstep(at,_stride_left,maxf(2.54,hspd))


func _place_boot_shadow(sh: MeshInstance3D, foot_world: Vector3, yaw: float, rest_y: float) -> void:
	if sh == null:
		return
	sh.position = Vector3(foot_world.x, 0.015, foot_world.z)
	sh.rotation.y = yaw
	var lift := clampf((foot_world.y - rest_y) / 0.18, 0.0, 1.0)
	var sc := lerpf(1.0, 0.62, lift)
	sh.scale = Vector3(sc, 1.0, sc)
	var mat := sh.material_override as StandardMaterial3D
	if mat:
		mat.albedo_color.a = lerpf(0.82, 0.18, lift)


func _on_hero_footstep(foot_world: Vector3, is_left: bool, hspd: float) -> void:
	var fg := world_to_grid(foot_world)
	if is_instance_valid(_pose):_pose.land()
	var hf := str(cells.get(fg, {}).get("hf", ""))
	if hf in ["water_shallow","water_deep"]:_basin.splash(foot_world)
	if _vault and _vault._active:_vault.footfall(foot_world,_stride_dir,_is_puddle_tile(fg))
	if _hero_wet_boot_steps > 0 and hf != "water_shallow" and hf != "water_deep":
		if _active_bootprints.size() >= 12:
			var oldest := _active_bootprints[0]
			(oldest["node"] as Node3D).queue_free()
			_active_bootprints.remove_at(0)
		var wetness := float(_hero_wet_boot_steps) / 5.0
		var max_a := 0.48 * wetness
		var bp := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.19, 0.29)
		bp.mesh = pm
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_texture = _tex_bootprint
		bmat.albedo_color = Color(0.03, 0.03, 0.035, max_a)
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bp.material_override = bmat
		bp.position = Vector3(foot_world.x, 0.016, foot_world.z)
		bp.rotation.y = _hero_root.rotation.y
		bp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vfx_root.add_child(bp)
		_active_bootprints.append({"node": bp, "mat": bmat, "t": 0.0, "max_a": max_a})
		_hero_wet_boot_steps -= 1

	# 按当前格和靴重搭配鞋底、甲片或衣料。步频由脚掌落地时刻控制。
	if _hero_step_cd <= 0.0:
		_hero_step_cd = .094 if _stride_seconds<.16 else .14
		var surface:String=_vault.tread_surface(fg) if _vault else ""
		if hf in ["water_shallow","water_deep"] or (surface.is_empty() and _is_puddle_tile(fg)):surface="pool"
		if surface.is_empty() and _vault and _vault._active and hf=="floor":
			surface=["slate","moss","cinder","marble","marble","bronze"][_vault.realms.zone(fg)]
		if surface.is_empty():surface="slate"
		var step_index:=0 if is_left else 1
		var bank:Array=_soles.get(surface,[])
		var pitch:=lerpf(1.057,.922,boot_load)*randf_range(.956,1.048)
		var volume:=lerpf(-12.5,-10.5,boot_load)-(.0 if _stride_seconds>=.16 else 3.15)
		if surface=="velvet":volume-=2.5
		if bank.size()>=4:step_index+=(_stone_pair*2)%bank.size()
		if not is_left:_stone_pair=(_stone_pair+1)%6
		if not bank.is_empty():_play_sfx(bank[step_index%bank.size()],volume,pitch)
		var metal:Array=_soles.get("mail",[])
		if boot_load>.39 and not metal.is_empty():
			_play_sfx(metal[step_index%metal.size()],volume-lerpf(19.,10.,boot_load),pitch*1.038)
		elif boot_load<=.39 and (_stride_seconds>=.16 or is_left):
			var thread:Array=_soles.get("weave",[])
			if not thread.is_empty():_play_sfx(thread[step_index%thread.size()],volume-11.3,pitch)
		if surface=="bronze" and fg==_vault._seal and _time_s-_last_chime>1.65:
			_play_sfx(_seal_note,-24.3,1.)
			_last_chime=_time_s


func _update_biped_gait(ap: AnimationPlayer, hspd: float, walk_nat_spd: float = HERO_WALK_NAT_SPD, run_nat_spd: float = HERO_RUN_NAT_SPD) -> void:
	if ap == null:
		return
	if hspd < 0.16:
		_play_anim(ap, ["Idle", "idle"], 1.0, 0.16)
	elif hspd < run_nat_spd * 1.10:
		var ws := clampf(hspd / maxf(0.18, walk_nat_spd), 0.55, 2.85)
		_play_anim(ap, ["Walk", "walk"], ws, 0.12)
	else:
		var rs := clampf(hspd / maxf(0.35, run_nat_spd), 0.95, 3.60)
		_play_anim(ap, ["Run", "run", "Walk"], rs, 0.12)


func _step_monsters_physics(delta: float) -> void:
	var mids := _monsters.keys()
	for mid in mids:
		var md: Dictionary = _monsters[mid]
		var nd: Node3D = md["root"]
		if not is_instance_valid(nd) or bool(md["is_plant"]):
			continue

		if md.has("binding"):
			var free_to_draw:=not _missing_monsters.has(mid) and not _dying_monsters.has(mid) and int(cells.get(md.grid,{}).get("hv",0))==2
			_strike_paint.snare.step(md,delta,free_to_draw,_active_bolts,reduced_motion)
		if float(md["attack_t"]) > 0.0:
			md["attack_t"] = maxf(0.0, float(md["attack_t"]) - delta)
		if float(md["hit_t"]) > 0.0:
			md["hit_t"] = maxf(0.0, float(md["hit_t"]) - delta)

		var cur_p: Vector3 = md["pos"]
		var tgt: Vector3 = md["target"]
		var dlen := cur_p.distance_to(tgt)
		var cand := _tile_slide(cur_p, tgt, delta)
		var mr := float(md["radius"])
		var real_v := ((cand - cur_p) / maxf(delta, .0001)).limit_length(3.15)
		real_v.y = 0.0
		md["vel"] = real_v
		cand.y = lerpf(cur_p.y, _get_actor_stair_y(md["grid"], cand), 1.0 - exp(-23.0 * delta))
		md["pos"] = cand
		var kick := (md["knock_vel"] as Vector3).move_toward(Vector3.ZERO, 15.0 * delta)
		var lunge := (md["lunge_vel"] as Vector3).move_toward(Vector3.ZERO, 14.0 * delta)
		md["knock_vel"] = kick
		md["lunge_vel"] = lunge
		var recoil := ((md["recoil"] as Vector3) + (kick + lunge) * delta).limit_length(TILE * .14) * exp(-11.0 * delta)
		md["recoil"] = recoil
		nd.position = cand + recoil
		var tr_m = md.get("top_ring", null)
		if tr_m and is_instance_valid(tr_m):
			var tr_mi := tr_m as MeshInstance3D
			var show_tr := (not is_first_person()) and (is_top_down() or int(mid) != selected_monster_id)
			if tr_mi.visible != show_tr:
				tr_mi.visible = show_tr
			if show_tr:
				var base_s := clampf(mr / 0.42, 0.92, 1.48) * (1.104 if is_top_down() else .879)
				var atk_age := _time_s - float(md.get("last_atk_t", -99.0))
				var m_thr := int(md.get("threat", 1))
				var m_uniq := bool(md.get("uniq", false))
				var want_rmat: StandardMaterial3D
				if atk_age >= 0.0 and atk_age < 0.75:
					base_s *= 1.10 + 0.035 * sin(_time_s * 6.5)
					want_rmat = _mat_top_ring_nasty if _mat_top_ring_nasty else _mat_top_ring_hostile
				elif m_uniq or (int(md["att"]) == 0 and m_thr >= 3):
					base_s *= 1.04 + 0.045 * sin(_time_s * 5.0)
					want_rmat = _pick_monster_ring_mat(md)
				else:
					want_rmat = _pick_monster_ring_mat(md)
				if tr_mi.material_override != want_rmat:
					tr_mi.material_override = want_rmat
				tr_mi.scale = Vector3(base_s, 0.08, base_s)

		var raw_mspd := Vector2(real_v.x, real_v.z).length()
		var mspd := lerpf(float(md.get("anim_spd", 0.0)), raw_mspd, clampf(1.0 - exp(-14.0 * delta), 0.0, 1.0))
		if mspd < 0.03:
			mspd = 0.0
		md["anim_spd"] = mspd
		var mg_cur: Vector2i = md["grid"]
		var adj_hero := maxi(abs(mg_cur.x - _dcss_grid.x), abs(mg_cur.y - _dcss_grid.y)) <= 1
		if float(md["attack_t"]) > 0.0 or (adj_hero and mspd < 0.30 and not bool(md["sleep"]) and int(md.get("att", 0)) == 0):
			var aim_h := Vector2(_hero_world_pos.x - cand.x, _hero_world_pos.z - cand.z)
			if aim_h.length() > 0.05:
				md["yaw"] = atan2(aim_h.x, aim_h.y)
		elif raw_mspd > 0.35 and dlen > 0.14:
			md["yaw"] = atan2(real_v.x, real_v.z)
		nd.rotation.y = lerp_angle(nd.rotation.y, float(md["yaw"]), clampf(1.0 - exp((-26.0 if float(md["attack_t"]) > 0.0 else -12.0) * delta), 0.0, 1.0))

		var anim: AnimationPlayer = md["anim"]
		var model_nd: Node3D = md["model"]
		var mode := str(md["move_mode"])
		var sleeping := bool(md["sleep"])

		if anim and float(md["attack_t"]) <= 0.0:
			if sleeping and mspd < 0.15:
				_play_anim(anim, ["Fly" if bool(md["is_fly"]) else "Idle", "idle"], 0.45, 0.20)
			elif mode == "fly":
				var fs := clampf(1.0 + mspd * 0.42, 0.85, 2.2)
				_play_anim(anim, ["Fly", "fly", "Run", "Idle"], fs, 0.12)
			elif mode == "crawl":
				if mspd < 0.15:
					_play_anim(anim, ["Idle", "idle"], 0.85, 0.18)
				else:
					var cs := clampf(mspd / maxf(0.35, float(md["walk_spd"])), 0.75, 2.8)
					_play_anim(anim, ["Crawl", "crawl", "Walk"], cs, 0.14)
			else:
				_update_biped_gait(anim, mspd, float(md["walk_spd"]), float(md["run_spd"]))

		if model_nd:
			var hit_lean := -0.24 * (float(md["hit_t"]) / 0.24) if float(md["hit_t"]) > 0.0 else 0.0
			var scl_base := float(md["scale"])
			var y_base := float(md["y_off"])
			var atk_rem := float(md["attack_t"])
			if atk_rem > 0.0:
				var atk_tot := maxf(0.18, float(md.get("atk_total", 0.78)))
				var atk_el := clampf(float(md.get("atk_elapsed", 0.0)) + delta, 0.0, atk_tot)
				md["atk_elapsed"] = atk_el
				var u := atk_el / atk_tot
				var astyle := str(md.get("atk_style", "axe_cleave"))
				var ld := float(md.get("atk_lunge_d", 0.65))
				var pos_off := Vector3.ZERO
				var rot_off := Vector3.ZERO
				var scl_mul := Vector3.ONE
				# 绕开胶囊排斥，在 model_nd 局部空间做真实蓄力->贴脸接触->回位曲线！
				if astyle == "swoop_bite": # 蝙蝠：先拉高后仰，再俯冲直扑胸口/面门
					if u < 0.36:
						var k := smoothstep(0.0, 0.36, u)
						pos_off = Vector3(0.0, 0.56 * k, -0.22 * k)
						rot_off.x = -0.35 * k
					elif u < 0.52:
						var k := (u - 0.36) / 0.16
						var e := k * k * (2.2 - 1.2 * k)
						pos_off = Vector3(0.0, lerpf(0.56, 0.38, e), lerpf(-0.22, ld * 1.05, e))
						rot_off.x = lerpf(-0.35, 0.62, e)
					else:
						var k := smoothstep(0.52, 1.0, u)
						pos_off = Vector3(0.0, 0.38 * (1.0 - k), ld * 1.05 * (1.0 - k))
						rot_off.x = 0.62 * (1.0 - k)
				elif astyle == "pounce_bite": # 鼠/犬/蜥/蛙：压低蓄力后抛物线飞扑咬击
					if u < 0.32:
						var k := smoothstep(0.0, 0.32, u)
						pos_off.z = -0.18 * k
						scl_mul = Vector3(1.08, 1.0 - 0.24 * k, 0.90)
						rot_off.x = -0.16 * k
					elif u < 0.50:
						var k := (u - 0.32) / 0.18
						pos_off = Vector3(0.0, sin(k * PI) * 0.46, lerpf(-0.18, ld * 1.08, k))
						rot_off.x = lerpf(-0.16, 0.38, k)
						scl_mul = Vector3(0.92, 1.08, 1.18)
					else:
						var k := smoothstep(0.50, 1.0, u)
						pos_off = Vector3(0.0, sin((1.0 - k) * PI) * 0.16, ld * 1.08 * (1.0 - k))
						rot_off.x = 0.38 * (1.0 - k)
				elif astyle == "cobra_strike": # 蛇：盘身昂首后仰再闪电直线毒咬
					if u < 0.28:
						var k := smoothstep(0.0, 0.28, u)
						pos_off = Vector3(0.0, 0.14 * k, -0.22 * k)
						rot_off.x = -0.58 * k
						scl_mul = Vector3(1.06, 1.0 + 0.20 * k, 0.88)
					elif u < 0.42:
						var k := (u - 0.28) / 0.14
						pos_off = Vector3(0.0, 0.18, lerpf(-0.22, ld * 1.15, k))
						rot_off.x = lerpf(-0.58, 0.48, k)
						scl_mul = Vector3(0.86, 0.95, 1.28)
					else:
						var k := smoothstep(0.42, 1.0, u)
						pos_off = Vector3(0.0, 0.18 * (1.0 - k), ld * 1.15 * (1.0 - k))
						rot_off.x = 0.48 * (1.0 - k)
				elif astyle == "spider_lunge": # 蜘蛛：立起前半身张螯猛扑
					if u < 0.30:
						var k := smoothstep(0.0, 0.30, u)
						pos_off = Vector3(0.0, 0.18 * k, -0.14 * k)
						rot_off.x = -0.68 * k
					elif u < 0.48:
						var k := (u - 0.30) / 0.18
						pos_off = Vector3(0.0, lerpf(0.18, 0.26, sin(k * PI)), lerpf(-0.14, ld * 1.05, k))
						rot_off.x = lerpf(-0.68, 0.32, k)
					else:
						var k := smoothstep(0.48, 1.0, u)
						pos_off.z = ld * 1.05 * (1.0 - k)
						rot_off.x = 0.32 * (1.0 - k)
				elif astyle == "slug_spit" or astyle == "acid_splash" or astyle == "spell_bolt": # 史莱姆/蛞蝓喷酸 / 法师施法
					if u < 0.40:
						var k := smoothstep(0.0, 0.40, u)
						scl_mul = Vector3(1.0 + 0.22 * k, 1.0 + 0.28 * k, 1.0 - 0.16 * k) if (astyle == "slug_spit" or astyle == "acid_splash") else Vector3.ONE
						rot_off.x = -0.24 * k
					elif u < 0.56:
						var k := (u - 0.40) / 0.16
						pos_off.z = ld * 0.46 * sin(k * PI)
						rot_off.x = 0.28 * sin(k * PI)
						if astyle == "acid_splash":
							scl_mul = Vector3(1.18, 0.80, 1.24)
						if not bool(md.get("atk_bolt_sent", false)) and bool(md.get("atk_has_bolt", false)):
							md["atk_bolt_sent"] = true
							var from_p: Vector3 = cand + Vector3(0.0, float(md["height"]) * 0.65, 0.0)
							_spawn_spell_bolt(from_p, _hero_world_pos + Vector3(0.0, 0.92, 0.0), md.get("atk_bolt_col", Color(0.4, 0.95, 0.3)) as Color)
				elif astyle == "breath_cone": # 巨龙/火焰法球：昂首深吸后前冲喷吐锥形冲击波
					if u < 0.36:
						var k := smoothstep(0.0, 0.36, u)
						pos_off = Vector3(0.0, 0.22 * k, -0.20 * k)
						rot_off.x = -0.36 * k
						scl_mul = Vector3(1.0 + 0.12 * k, 1.0 + 0.14 * k, 1.0 - 0.08 * k)
					elif u < 0.56:
						var k := (u - 0.36) / 0.20
						pos_off = Vector3(0.0, lerpf(0.22, 0.10, k), lerpf(-0.20, ld * 0.58, k))
						rot_off.x = lerpf(-0.36, 0.32, k)
						scl_mul = Vector3(1.06, 0.96, 1.12)
					else:
						var k := smoothstep(0.56, 1.0, u)
						pos_off = Vector3(0.0, 0.10 * (1.0 - k), ld * 0.58 * (1.0 - k))
						rot_off.x = 0.32 * (1.0 - k)
				elif astyle == "heavy_slam": # 巨魔/食人魔：高举重砸贴脸
					if u < 0.40:
						var k := smoothstep(0.0, 0.40, u)
						pos_off = Vector3(0.0, 0.14 * k, -0.18 * k)
						rot_off.x = -0.28 * k
					elif u < 0.58:
						var k := (u - 0.40) / 0.18
						var e := k * k
						pos_off = Vector3(0.0, 0.14 * (1.0 - e), lerpf(-0.18, ld, e))
						rot_off.x = lerpf(-0.28, 0.42, e)
					else:
						var k := smoothstep(0.58, 1.0, u)
						pos_off.z = ld * (1.0 - k)
						rot_off.x = 0.42 * (1.0 - k)
				else: # axe_cleave / spear_stab / claw_rend / ghost_chill
					var thrust_m := 1.08 if astyle == "spear_stab" else (0.98 if astyle == "axe_cleave" else 1.02)
					if u < 0.34:
						var k := smoothstep(0.0, 0.34, u)
						pos_off.z = -0.14 * k
						rot_off.y = (-0.36 if astyle == "axe_cleave" else 0.0) * k
						rot_off.x = -0.14 * k
					elif u < 0.52:
						var k := (u - 0.34) / 0.18
						pos_off.z = lerpf(-0.14, ld * thrust_m, k)
						if astyle == "ghost_chill":
							pos_off.y = 0.24 * sin(k * PI)
						rot_off.y = (lerpf(-0.36, 0.42, k) if astyle == "axe_cleave" else 0.0)
						rot_off.x = lerpf(-0.14, 0.30, k)
					else:
						var k := smoothstep(0.52, 1.0, u)
						pos_off.z = ld * thrust_m * (1.0 - k)
						rot_off.y = (0.42 if astyle == "axe_cleave" else 0.0) * (1.0 - k)
						rot_off.x = 0.30 * (1.0 - k)
				# 远距离对角贴身（ld > 0.72）在蓄力段同步迈步靠近，不再瞬间瞬移；并做墙角绕行与实墙裁剪，绝不穿墙也不穿过主角躯干！
				var cur_d_to_h := Vector2(_hero_world_pos.x - cand.x, _hero_world_pos.z - cand.z).length()
				var max_body_z := maxf(0.24, cur_d_to_h - 0.54)
				if pos_off.z > max_body_z:
					pos_off.z = max_body_z
				if pos_off.z < 0.0 and ld > 0.72 and astyle != "slug_spit" and astyle != "spell_bolt":
					pos_off.z = ld * 0.38 * smoothstep(0.0, 0.30, u)
				if pos_off.z > 0.01:
					var myaw := nd.rotation.y
					var mfwd := Vector3(sin(myaw), 0.0, cos(myaw))
					var mside: Vector3 = md.get("atk_side_world", Vector3.ZERO) as Vector3
					var pfrac := clampf(pos_off.z / maxf(0.20, ld), 0.0, 1.0)
					var safe_w := _clamp_lunge_arc_world(cand, mfwd * pos_off.z, mside, pfrac, maxf(0.19, mr * 0.54))
					pos_off.x = safe_w.x * cos(myaw) - safe_w.z * sin(myaw)
					pos_off.z = safe_w.x * sin(myaw) + safe_w.z * cos(myaw)
				model_nd.position = Vector3(pos_off.x, y_base + pos_off.y, pos_off.z)
				model_nd.rotation = Vector3(rot_off.x + hit_lean, rot_off.y, rot_off.z)
				model_nd.scale = Vector3(scl_base * scl_mul.x, scl_base * scl_mul.y, scl_base * scl_mul.z)
			else:
				model_nd.position = model_nd.position.lerp(Vector3(0.0, y_base, 0.0), 1.0 - exp(-16.0 * delta))
				var crawl_fac := clampf(mspd / 1.2, 0.0, 1.0)
				if mode=="foxfire":model_nd.glide(mspd,reduced_motion)
				if mode == "crawl":
					var ph := _time_s * (5.2 + mspd * 2.4) + float(mid % 17)
					var w := sin(ph) * crawl_fac
					var arch := maxf(0.0, w)
					model_nd.scale = Vector3(scl_base * (1.0 - 0.11 * w), scl_base * (1.0 + 0.16 * arch), scl_base * (1.0 - 0.15 * w))
					model_nd.rotation.y = lerpf(model_nd.rotation.y, sin(ph * 0.5) * 0.14 * crawl_fac, 1.0 - exp(-10.0 * delta))
					model_nd.rotation.z = lerpf(model_nd.rotation.z, 0.0, 1.0 - exp(-10.0 * delta))
				elif mode == "slither":
					var ph := _time_s * (6.2 + mspd * 2.6) + float(mid % 13)
					model_nd.scale = Vector3(scl_base, scl_base, scl_base)
					model_nd.rotation.y = lerpf(model_nd.rotation.y, sin(ph) * 0.28 * crawl_fac, 1.0 - exp(-12.0 * delta))
					model_nd.rotation.z = lerpf(model_nd.rotation.z, cos(ph) * 0.09 * crawl_fac, 1.0 - exp(-12.0 * delta))
				elif mode == "quadruped":
					var ph := _time_s * (7.5 + mspd * 3.0) + float(mid % 11)
					model_nd.scale = Vector3(scl_base, scl_base, scl_base)
					model_nd.rotation.y = lerpf(model_nd.rotation.y, 0.0, 1.0 - exp(-12.0 * delta))
					model_nd.rotation.z = lerpf(model_nd.rotation.z, sin(ph) * 0.06 * crawl_fac, 1.0 - exp(-12.0 * delta))
				elif mode == "orb_spin" or mode == "lich_hover" or mode == "frost_hover" or mode == "demon_hover":
					var ph := _time_s * (2.6 if mode == "orb_spin" else 2.1) + float(mid % 13)
					var bob := (0.14 if mode == "orb_spin" else 0.09) * sin(ph)
					model_nd.position.y = lerpf(model_nd.position.y, y_base + bob, 1.0 - exp(-10.0 * delta))
					model_nd.scale = Vector3(scl_base, scl_base, scl_base)
					model_nd.rotation.y = lerpf(model_nd.rotation.y, sin(ph * 0.6) * 0.14, 1.0 - exp(-8.0 * delta))
					model_nd.rotation.z = lerpf(model_nd.rotation.z, cos(ph * 0.5) * 0.06, 1.0 - exp(-8.0 * delta))
				elif mode == "slime_pulse":
					var ph := _time_s * (3.6 + mspd * 2.2) + float(mid % 17)
					var w := sin(ph) * (0.09 + 0.08 * crawl_fac)
					model_nd.scale = Vector3(scl_base * (1.0 - w), scl_base * (1.0 + w * 1.45), scl_base * (1.0 - w))
					model_nd.rotation.y = lerpf(model_nd.rotation.y, sin(ph * 0.5) * 0.10, 1.0 - exp(-10.0 * delta))
					model_nd.rotation.z = lerpf(model_nd.rotation.z, 0.0, 1.0 - exp(-10.0 * delta))
				elif mode == "hydra":
					var ph := _time_s * (3.2 + mspd * 2.4) + float(mid % 11)
					model_nd.scale = Vector3(scl_base, scl_base, scl_base)
					model_nd.rotation.y = lerpf(model_nd.rotation.y, sin(ph) * (0.12 + 0.16 * crawl_fac), 1.0 - exp(-10.0 * delta))
					model_nd.rotation.z = lerpf(model_nd.rotation.z, cos(ph) * 0.05, 1.0 - exp(-10.0 * delta))
				else:
					model_nd.scale = Vector3(scl_base, scl_base, scl_base)
					model_nd.rotation.y = lerpf(model_nd.rotation.y, 0.0, 1.0 - exp(-12.0 * delta))
					model_nd.rotation.z = lerpf(model_nd.rotation.z, 0.0, 1.0 - exp(-12.0 * delta))
				model_nd.rotation.x = lerpf(model_nd.rotation.x, clampf(mspd * 0.018, 0.0, 0.09) + hit_lean, 1.0 - exp(-14.0 * delta))
			# Animate bespoke local-pivot spinning rings (Orb of Fire / Watcher Eye / Lich / Abyss Star)
			if not reduced_motion:
				var ring_mul := 3.2 if atk_rem > 0.0 else 1.0
				var sa = md.get("spin_a", null)
				if sa and is_instance_valid(sa):
					var sa_nd := sa as Node3D
					sa_nd.rotation.y += delta * 1.45 * ring_mul
					sa_nd.rotation.x += delta * 0.62 * ring_mul
				var sb = md.get("spin_b", null)
				if sb and is_instance_valid(sb):
					var sb_nd := sb as Node3D
					sb_nd.rotation.y -= delta * 2.15 * ring_mul
					sb_nd.rotation.z += delta * 0.88 * ring_mul

		var sk: Skeleton3D = md["skel"]
		if tr_m and is_instance_valid(tr_m) and model_nd:
			(tr_m as Node3D).position = Vector3(model_nd.position.x, 0.026, model_nd.position.z)
		var cr_m = md.get("crown_ring", null)
		if cr_m and is_instance_valid(cr_m) and model_nd:
			var cr_nd := cr_m as Node3D
			cr_nd.visible = not is_first_person()
			cr_nd.position = Vector3(model_nd.position.x, 0.032, model_nd.position.z)
		var bg_m = md.get("boss_gem", null)
		if bg_m and is_instance_valid(bg_m) and model_nd:
			var bg_nd := bg_m as Node3D
			bg_nd.position = Vector3(model_nd.position.x, float(md["height"]) * 1.08 + 0.28 + 0.05 * sin(_time_s * 4.2 + float(int(mid) % 7)), model_nd.position.z)
			bg_nd.rotation.y += delta * 2.2
		var lfi := int(md["lf_idx"])
		var rfi := int(md["rf_idx"])
		if sk and lfi >= 0 and rfi >= 0:
			var lfw := (sk.global_transform * sk.get_bone_global_pose(lfi)).origin
			var rfw := (sk.global_transform * sk.get_bone_global_pose(rfi)).origin
			var rfy := float(md["rest_fy"])
			_place_boot_shadow(md["lf_sh"] as MeshInstance3D, lfw, nd.rotation.y, rfy)
			_place_boot_shadow(md["rf_sh"] as MeshInstance3D, rfw, nd.rotation.y, rfy)


# ==============================================================================
#  真实身体第一人称辅助 / 三段式战斧劈砍 / 延迟命中 / 墙面白色粉笔标记系统
# ==============================================================================

func _find_node_by_name(node: Node, target_name: String) -> Node:
	if node == null:
		return null
	if node.name == target_name:
		return node
	for ch in node.get_children():
		var found := _find_node_by_name(ch, target_name)
		if found != null:
			return found
	return null


func _collect_named_meshes(node: Node, names: Array[String], out: Array[MeshInstance3D]) -> void:
	if node == null:
		return
	if node is MeshInstance3D and names.has(node.name):
		out.append(node as MeshInstance3D)
	for ch in node.get_children():
		_collect_named_meshes(ch, names, out)


func _record_departed_monster(mid: int) -> void:
	if not _monsters.has(mid):
		return
	var md: Dictionary = _monsters[mid]
	_recently_departed[mid] = {
		"pos": md["pos"], "sym": md["sym"], "zh": md["zh"], "t": _time_s,
	}
	# 清理过期 1 秒以上的短期位置缓存
	if _recently_departed.size() > 24:
		var ks := _recently_departed.keys()
		for k in ks:
			if _time_s - float(_recently_departed[k]["t"]) > 1.0:
				_recently_departed.erase(k)


func _step_dying_monsters() -> void:
	if not _missing_monsters.is_empty():
		var gone_mids: Array[int] = []
		for mmid in _missing_monsters.keys():
			if _time_s >= float(_missing_monsters[mmid]):
				gone_mids.append(int(mmid))
		for mmid in gone_mids:
			_missing_monsters.erase(mmid)
			if _monsters.has(mmid) and not _dying_monsters.has(mmid):
				var mmg: Vector2i = _monsters[mmid]["grid"]
				if _killed_grids.has(mmg) and (_time_s - float(_killed_grids[mmg])) <= 1.8:
					_turn_monster_into_corpse(mmid, Vector3.ZERO)
				else:
					_record_departed_monster(mmid)
					_remove_monster_by_id(mmid)
	if _dying_monsters.is_empty():
		return
	var expired: Array[int] = []
	for mid in _dying_monsters.keys():
		if _monsters.has(mid) and _is_monster_protected_by_hero_attack(mid, _monsters[mid]["grid"] as Vector2i):
			continue
		if _time_s >= float(_dying_monsters[mid]):
			expired.append(mid)
	for mid in expired:
		_dying_monsters.erase(mid)
		if _monsters.has(mid):
			var mg: Vector2i = _monsters[mid]["grid"]
			if _killed_grids.has(mg) and (_time_s - float(_killed_grids[mg])) <= 2.2:
				var hdir: Vector3 = _monsters[mid].get("last_hit_dir", Vector3.ZERO)
				_turn_monster_into_corpse(mid, hdir)
			else:
				_remove_monster_by_id(mid)


func _flush_pending_impacts() -> void:
	if _pending_impacts.is_empty():
		return
	var batch := _pending_impacts.duplicate()
	_pending_impacts.clear()
	for ev in batch:
		_execute_impact(ev)


func _step_pending_impacts(delta: float) -> void:
	if _hero_hitstop_t > 0.0:
		_hero_hitstop_t = maxf(0.0, _hero_hitstop_t - delta)
		if _hero_hitstop_t <= 0.0 and _hero_anim != null and _hero_atk_active:
			_hero_anim.speed_scale = 0.52

	if not _deferred_kills.is_empty():
		var due_k: Array[Dictionary] = []
		for i in range(_deferred_kills.size() - 1, -1, -1):
			var dk: Dictionary = _deferred_kills[i]
			var dkg: Vector2i = dk.get("kg", Vector2i(-9999, -9999))
			if is_hero_pre_impact() and dkg == _hero_atk_target_grid:
				continue
			dk["t"] = float(dk["t"]) - delta
			if float(dk["t"]) <= 0.0:
				due_k.append({"kind": "kill", "kp": dk["kp"], "kg": dkg})
				_deferred_kills.remove_at(i)
		for evk in due_k:
			_execute_impact(evk)

	if _pending_impacts.is_empty():
		return
	var due: Array[Dictionary] = []
	for i in range(_pending_impacts.size() - 1, -1, -1):
		var ev := _pending_impacts[i]
		ev["t"] = float(ev["t"]) - delta
		if float(ev["t"]) <= 0.0:
			due.append(ev)
			_pending_impacts.remove_at(i)
	for ev in due:
		_execute_impact(ev)


func _hero_attack_style() -> String:
	var k := _hero_wpn_key
	if k in ["axe", "greataxe", "hand_axe", "halberd", "glaive", "falchion", "sword", "greatsword", "katana"]:
		return "axe_cleave"
	if k in ["rapier", "dagger", "jdagger", "spear", "trident", "barbed", "shortsword"]:
		return "pierce_thrust"
	if k in ["maul", "warhammer", "mace", "flail", "star", "great_mace", "heavy_flail", "spiked", "giant_club", "warpick"]:
		return "heavy_quake"
	if k in ["astaff", "dstaff", "wand"]:
		return "arcane_vortex"
	if k == "unarmed":
		if _hero_species_key in ["deep_dweller", "ghoul_hero", "dark_knight_vp", "dark_knight_ds"] or _hero_species_key.begins_with("drac_"):
			return "claw_rend"
		return "palm_impact"
	if k == "qstaff":
		return "palm_impact"
	return "axe_cleave"


func _execute_impact(ev: Dictionary) -> void:
	var kind := str(ev.get("kind", ""))
	if kind == "swing_sfx":
		if not _aud_swing.is_empty():
			_play_sfx(_aud_swing[randi() % _aud_swing.size()], -7.3, randf_range(0.86, 1.035))
	elif kind == "hero_slash":
		var yaw := float(ev.get("yaw", _hero_yaw))
		var crit := bool(ev.get("crit", false))
		var tgt_y := float(ev.get("tgt_y", 0.95))
		var slash_y := clampf(lerpf(tgt_y, 1.24, 0.45) if is_first_person() else tgt_y + 0.12, 0.65, 1.38)
		var core_c := Color(1.0, 0.97, 0.88) if not crit else Color(1.0, 0.95, 0.66)
		var edge_c := Color(0.98, 0.52, 0.12) if not crit else Color(1.0, 0.24, 0.04)
		var sl_scl := 1.18 if crit else 0.98
		# 竖斜大弧刀光（tilt=62° 贴合真实从右上方狠劈向下的战斧轨迹！）
		_spawn_crescent_slash(_hero_world_pos + Vector3(0.0, slash_y, 0.0), yaw, core_c, edge_c, sl_scl, 62.0)
		if crit:
			_spawn_crescent_slash(_hero_world_pos + Vector3(0.0, slash_y + 0.05, 0.0), yaw, Color(1.0, 1.0, 0.95), Color(1.0, 0.72, 0.18), sl_scl * 0.85, 38.0)
	elif kind == "hero_hit":
		var hit_pt: Vector3 = ev["hit_pt"]
		var dp: Vector3 = ev["dp"]
		var push_dir: Vector3 = ev["push_dir"]
		var dmg := int(ev.get("dmg", 0))
		var crit := bool(ev.get("crit", false))
		var blood_col: Color = ev.get("blood_col", Color(0.42, 0.03, 0.025, 0.88))
		var target_mid := int(ev.get("mid", 0))
		var dg: Vector2i = ev.get("dg", Vector2i.ZERO)

		# 若怪物仍在场且移动过，追踪其最新实时位置，并把命中点贴死在实时战斧钢刃接触怪物表面的位置！
		var blade_pt_v = ev.get("blade_pt", null)
		var mon_surface := hit_pt
		var has_mon_ref := false
		var plant:=false
		if target_mid != 0 and _monsters.has(target_mid):
			var md: Dictionary = _monsters[target_mid]
			var mh := float(md["height"])
			var mr := float(md["radius"])
			dp = md["pos"] as Vector3
			mon_surface = dp + Vector3(0.0, clampf(mh * 0.62, 0.34, 1.15), 0.0) - push_dir * (mr * 0.72)
			has_mon_ref = true
			plant=bool(md.get("is_plant",false))
			md["knock_vel"] = push_dir * (.0 if plant else (3.6 if crit else 2.4))
			md["hit_t"] = 0.24
			md["last_hit_dir"] = push_dir
		else:
			for mid in _monsters.keys():
				if _monsters[mid]["grid"] == dg:
					var md2: Dictionary = _monsters[mid]
					dp = md2["pos"] as Vector3
					mon_surface = dp + Vector3(0.0, clampf(float(md2["height"]) * 0.62, 0.34, 1.15), 0.0) - push_dir * (float(md2["radius"]) * 0.72)
					has_mon_ref = true
					plant=bool(md2.get("is_plant",false))
					md2["knock_vel"] = push_dir * (.0 if plant else (3.6 if crit else 2.4))
					md2["hit_t"] = 0.24
					md2["last_hit_dir"] = push_dir
					break
		if typeof(blade_pt_v) == TYPE_VECTOR3:
			var bp := blade_pt_v as Vector3
			if has_mon_ref:
				hit_pt=mon_surface.lerp(bp,.36) if bp.distance_squared_to(mon_surface)<.71 else mon_surface
			else:
				hit_pt=bp if bp.distance_squared_to(hit_pt)<1.21 else hit_pt
		elif has_mon_ref:
			hit_pt = mon_surface

		# 75ms 顿帧（真实战斧劈进怪物肉体的重量卡肉感！）
		if plant:
			_clash.impact(hit_pt,push_dir,Color("88eb81"),false,true)
			_play_sfx(_soles.moss[0] if not _soles.moss.is_empty() else _aud_hit_chop,-11.5,1.32)
			return
		var heavy:=crit or dmg>=8
		var hard:=_hero_wpn_key in ["maul","greataxe","axe","hand_axe","warhammer","mace","flail","star","great_mace","heavy_flail","spiked","giant_club"]
		var nimble:=_hero_wpn_key in ["rapier","dagger","jdagger","unarmed","shortsword","whip"]
		var blade_col:=Color("ffcc70") if hard else Color("ffe6a7")
		if nimble:blade_col=Color("bdf1ff")
		if _fury.active():blade_col=Color("ff7744")
		if crit:blade_col=Color("ff932e")
		if dmg<=0:blade_col=Color("c0cfdd")
		var stop:=.083 if heavy else (.035 if nimble else (.058 if hard else .049))
		if reduced_motion:stop*=.54
		if _hero_atk_active and (_hero_atk_target_grid==dg or _has_cleave_contact(dg)):
			_hero_hitstop_t=maxf(_hero_hitstop_t,stop)
			if _hero_anim!=null:_hero_anim.speed_scale=.094
		_clash.attack_vfx(_hero_attack_style(),hit_pt,push_dir,blade_col,heavy,_hero_world_pos)
		_spawn_impact_sparks(hit_pt,push_dir,20 if heavy else 10,blade_col)
		_spawn_impact_flare(hit_pt,blade_col,.713 if heavy else .521)
		_trigger_impact_flash(hit_pt,blade_col,3.47 if heavy else 2.53)
		var clip:=_aud_hit_heavy if heavy else (_aud_hit_chop if hard else _aud_hit_sword)
		if dmg<=0:clip=_soundscape.clip("graze")
		elif not heavy and nimble:clip=_soundscape.clip("fist" if _hero_wpn_key=="unarmed" else "stab")
		_soundscape.voice(clip,-7.2 if dmg<=0 else (-3.35 if heavy else -4.81),randf_range(.948,1.064),4)
		_shake_t=.138 if heavy else .089
		_shake_mag=.084 if heavy else (.028 if nimble else .043)
		if dmg>0:_spawn_blood_burst(hit_pt,push_dir,8 if heavy else 4,blood_col)
		var label:=("暴击 −%d"%dmg) if crit else ("−%d"%dmg if dmg>0 else "未破防")
		_feedback(dp+Vector3.UP*1.337,label,blade_col,.813)
	elif kind == "mon_hit":
		var ap: Vector3 = ev["ap"]
		var dp: Vector3 = _hero_world_pos
		var yaw := float(ev.get("yaw", 0.0))
		var push_dir: Vector3 = ev["push_dir"]
		var dmg := int(ev.get("dmg", 0))
		var atk_sfx := str(ev.get("atk_sfx", "beast"))
		var atk_style := str(ev.get("atk_style", "axe_cleave"))
		var atk_tint: Color = ev.get("atk_tint", Color(1.0, 0.42, 0.24))
		var atk_mid := int(ev.get("mid", 0))
		var mon_h := float(_monsters[atk_mid]["height"]) if (atk_mid != 0 and _monsters.has(atk_mid)) else 1.25
		if atk_mid != 0 and _monsters.has(atk_mid):
			var live_mp: Vector3 = _monsters[atk_mid]["pos"]
			var ld_v := Vector3(_hero_world_pos.x - live_mp.x, 0.0, _hero_world_pos.z - live_mp.z)
			if ld_v.length() > 0.05:
				push_dir = ld_v.normalized()
				yaw = atan2(push_dir.x, push_dir.z)
		var contact_y := clampf(mon_h * 0.62, 0.48, 1.06)
		# 命中特效直接贴在主角迎向怪物的前胸/躯干表面，高度随怪物真实体型匹配！
		var hit_pt: Vector3 = _hero_world_pos - push_dir * 0.36 + Vector3(0.0, contact_y, 0.0)
		if atk_style == "axe_cleave":
			_spawn_crescent_slash(hit_pt, yaw, Color(1.0, 0.88, 0.80), atk_tint, 0.72, -34.0)
		_clash.attack_vfx(atk_style, hit_pt, push_dir, atk_tint, dmg >= 8 or atk_style in ["heavy_slam", "breath_cone"], ap)
		_spawn_impact_sparks(hit_pt, push_dir, 14 if atk_style == "heavy_slam" else 9, atk_tint)
		_spawn_impact_flare(hit_pt, atk_tint, .749)
		_trigger_impact_flash(hit_pt, atk_tint, 3.2)
		if dmg > 0:
			_spawn_blood_burst(hit_pt, push_dir, 8, Color(0.45, 0.03, 0.025, 0.85))
			hero_hurt.emit(clampf(float(dmg) / 10.0, 0.35, 1.0))
		if dmg>0 and is_instance_valid(_pose):_pose.react("hurt")
		_hero_knock_vel = push_dir * (3.2 if atk_style == "heavy_slam" else 2.0)
		_shake_t = 0.24 if atk_style == "heavy_slam" else 0.15
		_shake_mag = 0.16 if atk_style == "heavy_slam" else 0.09
		match atk_sfx:
			"bite": _play_sfx(_aud_mon_bite if _aud_mon_bite else _aud_hit_beast, -3.5, randf_range(0.92, 1.12))
			"ogre": _play_sfx(_aud_mon_ogre if _aud_mon_ogre else _aud_hit_heavy, -2.5, randf_range(0.84, 0.98))
			"slime": _play_sfx(_aud_mon_slime if _aud_mon_slime else _aud_hit_beast, -4.0, randf_range(0.90, 1.08))
			"spell": _play_sfx(_aud_spell_hit if _aud_spell_hit else _aud_hit_beast, -4.0, randf_range(0.92, 1.08))
			"sword": _play_sfx(_aud_hit_sword, -4.0, randf_range(0.88, 1.04))
			_: _play_sfx(_aud_hit_beast, -4.0, randf_range(0.90, 1.06))
		_feedback(dp+Vector3.UP*1.485,"−%d"%dmg if dmg>0 else "未破防",Color("ff7865") if dmg>0 else Color("b7d6eb"),.847,true)
	elif kind == "kill":
		var kp: Vector3 = ev["kp"]
		var kg: Vector2i = ev.get("kg", world_to_grid(kp))
		_killed_grids[kg] = _time_s
		# 对该格暂留的怪物播放倒地动画，后续遗骸服从地图物品记录。
		var dead_plant:=false
		var notable:=false
		var kill_mids: Array[int] = []
		for mid in _monsters.keys():
			# The flame can have reached the same tile as its victim already.
			# Let the next authoritative map update retire the flame itself.
			if _monsters[mid].get("move_mode","")=="foxfire":continue
			if _monsters[mid]["grid"] == kg or _dying_monsters.has(mid) and (_monsters[mid]["pos"] as Vector3).distance_to(kp) < TILE * 0.9:
				kill_mids.append(mid)
		for mid in kill_mids:
			_dying_monsters.erase(mid)
			var hdir: Vector3 = _monsters[mid].get("last_hit_dir", Vector3.ZERO)
			kp = _monsters[mid]["pos"] as Vector3
			dead_plant=bool(_monsters[mid].get("is_plant",false))
			notable=bool(_monsters[mid].get("uniq",false)) or int(_monsters[mid].get("threat",1))>=2
			if dead_plant:_remove_monster_by_id(mid)
			else:_turn_monster_into_corpse(mid,hdir)
		_clash.finish(kp,notable,dead_plant)
		if dead_plant:return
		_shake_t = 0.14
		_shake_mag = 0.09
		var vfx_pt_v = ev.get("vfx_pt", null)
		var burst_pt := (vfx_pt_v as Vector3) if typeof(vfx_pt_v) == TYPE_VECTOR3 else (kp + Vector3(0.0, 0.75, 0.0))
		if not ev.get("contact",false):
			_spawn_impact_flare(burst_pt, Color(1.0,.74,.41), .731 if notable else .461)
		_soundscape.play("finish1" if notable else "finish0",-10.3 if notable else -12.,randf_range(.935,1.087),2)
		_feedback(kp+Vector3.UP*1.399,"击杀",Color("ffd673"),.936)
	elif kind == "block_fx":
		var mp: Vector3 = ev["mp"]
		if ev.get("hero",false) and is_instance_valid(_pose):_pose.react("block")
		_hero_hitstop_t = maxf(_hero_hitstop_t, 0.040)
		_clash.parry(mp,ev.get("hero",false))
		_spawn_impact_flare(mp,Color("b0e7ff"),.691)
		_trigger_impact_flash(mp,Color("80d1ff"),3.114)
		_play_sfx(_aud_block_metal if (randi() & 1) == 0 else _aud_block_chain, -3.5, randf_range(0.94, 1.10))
		_feedback(mp+Vector3.UP*.45,"格挡",Color("aceaff"),.675,ev.get("hero",false))
	elif kind == "miss_fx":
		var mp: Vector3 = ev["mp"]
		var dodged:=bool(ev.get("hero",false))
		_clash.evade(mp,dodged)
		if dodged or ev.get("projectile",false):_soundscape.play("miss",-10.6 if dodged else -11.2,randf_range(.943,1.044),2)
		if dodged and is_instance_valid(_pose):_pose.react("evade")
		_feedback(mp+Vector3.UP*1.28,"闪避" if dodged else "未命中",Color("87e7ff") if dodged else Color("bacce0"),.614,dodged)


func _step_hero_right_arm_actions(delta: float) -> void:
	if is_instance_valid(_form):_form.advance(delta)
	if _hero_arm_ik == null or _hero_root == null:
		return
	if hero_dead:
		_axe_trail_sample_now = false
		_hero_arm_ik.ik_weight = 0.0
		return

	# 1. 慢速有力三段式战斧劈砍（蓄力高举 -> 加速下劈 -> 命中停顿 -> 沉稳收斧）
	_axe_trail_sample_now = false
	if _hero_atk_active:
		var dt_eff := delta * (0.10 if _hero_hitstop_t > 0.0 else 1.0)
		_hero_atk_elapsed += dt_eff
		var p := _hero_atk_elapsed / maxf(0.1, _hero_atk_dur)
		if p >= 0.28 and not _hero_atk_swing_sfx_done:
			_hero_atk_swing_sfx_done = true
			if not _aud_swing.is_empty():
				_play_sfx(_aud_swing[randi() % _aud_swing.size()], -7.3, randf_range(0.86, 1.035))
		if p >= HERO_ATK_HIT_P and not _hero_atk_impact_done:
			_hero_atk_impact_done = true
			_hero_atk_need_impact_now = true
		# 仅在真正高速下劈段（0.32..0.54）采样钢刃拖尾，杜绝蓄力停顿与收斧回拉出现多余短尾！
		_axe_trail_sample_now = (p >= 0.32 and p <= 0.54)
		if p >= 1.0:
			if not _hero_atk_impact_done or _hero_atk_need_impact_now:
				_finalize_unfinished_hero_attack()
			_hero_atk_active = false
			_hero_atk_side_world = Vector3.ZERO
			_axe_trail_sample_now = false
			_hero_arm_ik.hand_extra_in_root = false
			_hero_arm_ik.ik_weight = 0.0
			if _hero_model:
				_hero_model.position.x = 0.0
				_hero_model.position.z = 0.0
			return

		if is_instance_valid(_form):
			_hero_arm_ik.ik_weight=0.
			_form.advance_swing(p)
			return

		# 动态前踏贴身：按目标实时距离在 _hero_root 空间（+Z 朝前，-X 为右手，+Y 朝上）驱动纯旋转 IK 与刃口朝向，
		# 保证无论第一/第三人称，主角始终正面迎敌、钢刃严格朝前下斜劈进怪物胸口！
		var lmax := _hero_atk_lunge_max
		var tgt_y := clampf(_hero_atk_target_world.y, 0.42, 1.22)
		if _hero_atk_target_mid != 0 and _monsters.has(_hero_atk_target_mid):
			var tmd: Dictionary = _monsters[_hero_atk_target_mid]
			var tmpos: Vector3 = tmd["pos"]
			_hero_atk_target_world = tmpos + Vector3(0.0, clampf(float(tmd["height"]) * 0.62, 0.34, 1.18), 0.0)
			tgt_y = clampf(_hero_atk_target_world.y, 0.38, 1.22)
			var live_d := Vector2(tmpos.x - _hero_world_pos.x, tmpos.z - _hero_world_pos.z).length()
			lmax = _compute_hero_melee_lunge(live_d, float(tmd["radius"]), _hero_atk_mode == "miss")
			_hero_atk_lunge_max = lmax
		var p_rest := Vector3(-0.40, 0.72, 0.06)
		var p_wind := Vector3(-0.34, 1.44, 0.24)
		var p_apex := Vector3(-0.22, 1.46, lmax * 0.45 + 0.42)
		var p_hit := Vector3(-0.08, clampf(tgt_y + 0.16, 0.84, 1.30), lmax + 0.44)
		var p_follow := Vector3(0.10, clampf(tgt_y - 0.12, 0.58, 1.04), lmax * 0.76 + 0.34)
		var pole_l := Vector3(-0.88, 1.18, lmax * 0.45 + 0.10)
		if _hero_species_key != "dwarf" and _hero_arm_ik.has_idle_reference():
			var sh_l := _hero_arm_ik.get_idle_shoulder_local()
			var r_s := clampf(_hero_arm_ik.get_idle_reach() / 0.48, 0.78, 1.42)
			var dy := sh_l.y - 1.05
			var dx := sh_l.x - (-0.30)
			p_rest = Vector3(-0.40 * r_s + dx, 0.72 + dy, 0.06 * r_s)
			p_wind = Vector3(-0.34 * r_s + dx, 1.44 + dy, 0.24 * r_s)
			p_apex = Vector3(-0.22 * r_s + dx, 1.46 + dy, lmax * 0.45 + 0.42 * r_s)
			p_hit = Vector3(-0.08 * r_s + dx * 0.4, clampf(tgt_y + 0.16, 0.76 + dy * 0.35, 1.34 + dy * 0.65), lmax + 0.44 * r_s)
			p_follow = Vector3(0.10 * r_s, clampf(tgt_y - 0.12, 0.52 + dy * 0.35, 1.08 + dy * 0.65), lmax * 0.76 + 0.34 * r_s)
			pole_l = Vector3(-0.88 * r_s + dx, 1.18 + dy, lmax * 0.45 + 0.10)

		var thrust:=_hero_wpn_key in ["dagger","jdagger","rapier","shortsword","spear","trident","barbed","unarmed"]
		var sweep:=_hero_atk_sweep
		if thrust:
			# Withdraw beside the ribs and extend in line with the point.
			p_wind=Vector3(p_rest.x,p_rest.y+.214,p_rest.z-.13)
			p_apex=Vector3(p_wind.x*.69,lerpf(p_wind.y,p_hit.y,.62),p_hit.z*.4)
			p_hit.z+=.074
			p_follow=p_hit.lerp(p_wind,.287)
			pole_l.z-=.19
		elif sweep:
			p_wind+=Vector3(-.142,-.26,-.14)
			p_apex+=Vector3(-.271,-.33,.0)
			p_follow.x+=.23
		var hand_tgt_l := p_wind
		var w := 1.0
		var twist := 0.0
		var pitch := 0.0
		var lunge_z := 0.0
		var hand_rot := Vector3.ZERO

		var wind_step := (lmax * 0.44) if lmax > 0.72 else -0.05
		if p < 0.32:
			# 蓄力高举战斧过右肩；对角等较远距离在蓄力段同步迈步贴近，避免最后 0.16s 瞬移感
			var u := smoothstep(0.0, 0.32, p)
			hand_tgt_l = p_rest.lerp(p_wind, u)
			w = smoothstep(0.0, 0.14, p)
			twist = lerpf(0.0, -0.26, u)
			pitch = lerpf(0.0, -0.06, u)
			hand_rot = Vector3(lerpf(0.0, -1.10, u), lerpf(0.0, -0.16, u), lerpf(0.0, 0.36, u))
			lunge_z = lerpf(0.0, wind_step, u)
		elif p < 0.50:
			# 加速斜下劈大弧（从右上方经头顶前方狠狠斜劈进怪物胸口，钢刃全程领跑轨迹！）
			var u := (p - 0.32) / 0.18
			var ease_u := u * u * (2.4 - 1.4 * u)
			var ab := p_wind.lerp(p_apex, ease_u)
			var bc := p_apex.lerp(p_hit, ease_u)
			hand_tgt_l = ab.lerp(bc, ease_u)
			w = 1.0
			twist = lerpf(-0.26, 0.22, ease_u)
			pitch = lerpf(-0.06, 0.14, ease_u)
			hand_rot = Vector3(lerpf(-1.10, -0.04, ease_u), lerpf(-0.16, 0.18, ease_u), lerpf(0.36, 0.50, ease_u))
			lunge_z = lerpf(wind_step, lmax, ease_u)
		elif p < 0.64:
			# 劈中怪物后的惯性下压与停顿
			var u := smoothstep(0.50, 0.64, p)
			hand_tgt_l = p_hit.lerp(p_follow, u)
			w = 1.0
			twist = lerpf(0.22, 0.28, u)
			pitch = lerpf(0.14, 0.16, u)
			hand_rot = Vector3(lerpf(-0.04, 0.34, u), lerpf(0.18, 0.26, u), 0.50)
			lunge_z = lerpf(lmax, lmax * 0.78, u)
		else:
			# 沉稳收回右臂与战斧
			var u := smoothstep(0.64, 1.0, p)
			hand_tgt_l = p_follow.lerp(p_rest, u)
			w = 1.0 - smoothstep(0.72, 1.0, p)
			twist = lerpf(0.28, 0.0, u)
			pitch = lerpf(0.16, 0.0, u)
			hand_rot = Vector3(lerpf(0.34, 0.0, u), lerpf(0.26, 0.0, u), lerpf(0.50, 0.0, u))
			lunge_z = lerpf(lmax * 0.78, 0.0, u)

		if thrust:
			var poke:=smoothstep(.108,.42,p)*(1.-smoothstep(.561,.93,p))
			hand_rot=Vector3(lerpf(hand_rot.x*.3,.087,poke),hand_rot.y*.42,hand_rot.z*.281)
			twist*=.644
			pitch+=.044*poke
		elif sweep:
			twist*=1.26
			hand_rot.z+=smoothstep(.244,.428,p)*(1.-smoothstep(.625,.923,p))*.345
		var final_lx := 0.0
		var final_lz := lunge_z
		if lunge_z > 0.01:
			var byaw_h := _hero_root.rotation.y
			var fwd_h := Vector3(sin(byaw_h), 0.0, cos(byaw_h))
			var pfrac_h := clampf(lunge_z / maxf(0.18, lmax), 0.0, 1.0)
			var safe_hw := _clamp_lunge_arc_world(_hero_world_pos, fwd_h * lunge_z, _hero_atk_side_world, pfrac_h, HERO_RADIUS * 0.72)
			final_lx = safe_hw.x * cos(byaw_h) - safe_hw.z * sin(byaw_h)
			final_lz = safe_hw.x * sin(byaw_h) + safe_hw.z * cos(byaw_h)
			var dz_corr := final_lz - lunge_z
			hand_tgt_l.x += final_lx
			hand_tgt_l.z += dz_corr
			pole_l.x += final_lx
			pole_l.z += dz_corr
		_hero_arm_ik.steady_hold_mode = true
		_hero_arm_ik.hand_extra_in_root = true
		_hero_arm_ik.use_root_space = true
		_hero_arm_ik.target_root_node = _hero_root
		_hero_arm_ik.target_local_in_root = hand_tgt_l
		_hero_arm_ik.pole_local_in_root = pole_l
		_hero_arm_ik.shoulder_fwd_rad = 0.24
		_hero_arm_ik.shoulder_lift_rad = 0.14
		_hero_arm_ik.ik_weight = w
		_hero_arm_ik.spine_twist_rad = twist
		_hero_arm_ik.spine_pitch_rad = pitch
		_hero_arm_ik.hand_lock_to_rest = false
		_hero_arm_ik.hand_extra_euler = hand_rot
		if _hero_model:
			_hero_model.position.x = final_lx
			_hero_model.position.z = final_lz
		return

	# 2. 真实挥动右手战斧劈砍石墙（留下永久斧痕 / / × / > / <）或砍断墙面火把！
	if _hero_mark_active:
		var dt_m := delta * (0.14 if _hero_hitstop_t > 0.0 else 1.0)
		_hero_mark_elapsed += dt_m
		var p := _hero_mark_elapsed / maxf(0.12, _hero_mark_dur)
		if p >= 1.0:
			_finish_wall_mark_action(false)
			return

		var byaw := _hero_root.rotation.y
		var fwd := Vector3(sin(byaw), 0.0, cos(byaw))
		var right := Vector3(-cos(byaw), 0.0, sin(byaw))
		var is_two := (not _hero_mark_is_torch_chop) and _hero_mark_kind >= 2
		var stroke_idx := 0
		var su := p
		if is_two:
			stroke_idx = 0 if p < 0.50 else 1
			su = (p / 0.50) if p < 0.50 else ((p - 0.50) / 0.50)

		var u_start := 0.0 if stroke_idx == 0 else 0.54
		var u_end := 1.0 if (not is_two or stroke_idx == 1) else 0.46
		var uv0 := BiomeKit.sample_gash_stroke_uv(_hero_mark_kind, u_start) if not _hero_mark_is_torch_chop else Vector2(0.35, -0.20)
		var uv1 := BiomeKit.sample_gash_stroke_uv(_hero_mark_kind, u_end) if not _hero_mark_is_torch_chop else Vector2(-0.35, 0.20)
		var mark_sz := 0.78
		var wp0 := _hero_mark_center + _hero_mark_right * (uv0.x * mark_sz) + Vector3.UP * (-uv0.y * mark_sz) + _hero_mark_normal * 0.22
		var wp1 := _hero_mark_center + _hero_mark_right * (uv1.x * mark_sz) + Vector3.UP * (-uv1.y * mark_sz) + _hero_mark_normal * 0.14
		var wind_pt := _hero_world_pos + Vector3(0.0, 1.56, 0.0) + right * (0.28 if stroke_idx == 0 else -0.05) + fwd * 0.24
		var hand_tgt := wind_pt
		var lunge_z := 0.0
		var twist := 0.0
		var pitch := 0.0
		var hand_rot := Vector3.ZERO
		var prog := 0.0
		var dist_wall := Vector2(_hero_mark_center.x - _hero_world_pos.x, _hero_mark_center.z - _hero_world_pos.z).length()
		var lmax_w := clampf(dist_wall - 0.78, 0.12, 0.72)

		if su < 0.34:
			var k := smoothstep(0.0, 0.34, su)
			hand_tgt = (_hero_world_pos + Vector3(0.0, 0.86, 0.0) + right * 0.40 + fwd * 0.16).lerp(wind_pt, k)
			lunge_z = lerpf(0.0, -0.06, k)
			twist = lerpf(0.0, -0.32, k)
			hand_rot = Vector3(lerpf(0.0, -0.58, k), 0.0, 0.0)
			prog = 0.0 if stroke_idx == 0 else 0.50
		elif su < 0.58:
			var k := (su - 0.34) / 0.24
			var e := k * k * (2.3 - 1.3 * k)
			hand_tgt = wp0.lerp(wp1, e)
			lunge_z = lerpf(-0.06, lmax_w, e)
			twist = lerpf(-0.32, 0.32, e)
			pitch = lerpf(-0.08, 0.16, e)
			hand_rot = Vector3(lerpf(-0.58, 0.88, e), 0.0, lerpf(0.0, -0.22, e))
			prog = lerpf(u_start, u_end, e)
			# 砍墙/砍火把下劈阶段同步启用钢刃刀光采样，命中特效延后至当帧 IK 求解后从真实钢刃处爆发！
			if _axe_trail_pts.is_empty():
				_set_axe_trail_colors(false, "wall")
			_axe_trail_sample_now = true
			if k >= 0.38:
				if stroke_idx == 0 and not _hero_mark_stroke1_hit:
					_hero_mark_stroke1_hit = true
					_hero_mark_need_hit_now = true
				elif stroke_idx == 1 and not _hero_mark_stroke2_hit:
					_hero_mark_stroke2_hit = true
					_hero_mark_need_hit_now = true
		else:
			var k := smoothstep(0.58, 1.0, su)
			hand_tgt = wp1.lerp(_hero_world_pos + Vector3(0.0, 0.84, 0.0) + right * 0.40 + fwd * 0.16, k)
			lunge_z = lerpf(lmax_w, 0.0, k)
			twist = lerpf(0.32, 0.0, k)
			pitch = lerpf(0.16, 0.0, k)
			hand_rot = Vector3(lerpf(0.88, 0.0, k), 0.0, lerpf(-0.22, 0.0, k))
			prog = u_end

		var w := smoothstep(0.0, 0.10, p) * (1.0 - smoothstep(0.86, 1.0, p))
		_hero_arm_ik.target_world = hand_tgt
		_hero_arm_ik.pole_world = _hero_world_pos + Vector3(0.0, 1.18, 0.0) + right * 0.90 + fwd * 0.12
		_hero_arm_ik.shoulder_fwd_rad = 0.34
		_hero_arm_ik.shoulder_lift_rad = 0.16
		_hero_arm_ik.ik_weight = w
		_hero_arm_ik.spine_twist_rad = twist * w
		_hero_arm_ik.spine_pitch_rad = pitch * w
		_hero_arm_ik.steady_hold_mode = false
		_hero_arm_ik.hand_extra_in_root = false
		_hero_arm_ik.use_root_space = false
		_hero_arm_ik.hand_lock_to_rest = false
		_hero_arm_ik.hand_extra_euler = hand_rot
		if _hero_model:
			_hero_model.position.z = lunge_z

		if not _hero_mark_is_torch_chop and _marks_nodes.has(_hero_mark_key):
			(_marks_nodes[_hero_mark_key]["mat"] as ShaderMaterial).set_shader_parameter("progress", clampf(prog, 0.0, 1.0))
		return

	# 2b. 远程弓弩瞄准放箭 / 法师抬手施法动作（彻底告别所有职业都举斧劈砍！）
	if _hero_action_kind != "":
		_hero_action_elapsed += delta
		var p := _hero_action_elapsed / maxf(0.1, _hero_action_dur)
		if p >= 1.0:
			_hero_action_kind = ""
			_hero_arm_ik.hand_extra_in_root = false
			_hero_arm_ik.ik_weight = 0.0
			_hero_arm_ik.spine_twist_rad = 0.0
			_hero_arm_ik.spine_pitch_rad = 0.0
			if _hero_model:
				_hero_model.position.z = 0.0
			return
		if is_instance_valid(_form):
			_hero_arm_ik.ik_weight=0.
			return
		if _hero_action_kind == "ranged":
			var dy := 0.0
			var dx := 0.0
			var r_s := 1.0
			if _hero_arm_ik.has_idle_reference():
				var sh_l := _hero_arm_ik.get_idle_shoulder_local()
				r_s = clampf(_hero_arm_ik.get_idle_reach() / 0.48, 0.78, 1.42)
				dy = sh_l.y - 1.05
				dx = sh_l.x - (-0.30)
			var p_rest := Vector3(-0.36 * r_s + dx, 0.78 + dy, 0.14 * r_s)
			var p_aim := Vector3(-0.14 * r_s + dx * 0.4, 1.18 + dy, 0.56 * r_s)
			var p_recoil := Vector3(-0.18 * r_s + dx * 0.4, 1.24 + dy, 0.42 * r_s)
			var tgt_l := p_aim
			var w := 1.0
			var twist := -0.26
			if p < 0.28:
				var u := smoothstep(0.0, 0.28, p)
				tgt_l = p_rest.lerp(p_aim, u)
				w = smoothstep(0.0, 0.14, p)
				twist = lerpf(0.0, -0.26, u)
			elif p < 0.44:
				var u := smoothstep(0.28, 0.44, p)
				tgt_l = p_aim.lerp(p_recoil, u)
				twist = lerpf(-0.26, -0.10, u)
			else:
				var u := smoothstep(0.44, 1.0, p)
				tgt_l = p_recoil.lerp(p_rest, u)
				w = 1.0 - smoothstep(0.68, 1.0, p)
				twist = lerpf(-0.10, 0.0, u)
			_hero_arm_ik.steady_hold_mode = true
			_hero_arm_ik.hand_extra_in_root = true
			_hero_arm_ik.use_root_space = true
			_hero_arm_ik.target_root_node = _hero_root
			_hero_arm_ik.target_local_in_root = tgt_l
			_hero_arm_ik.pole_local_in_root = Vector3(-0.76 * r_s + dx, 1.04 + dy, 0.18 * r_s)
			_hero_arm_ik.shoulder_fwd_rad = 0.20
			_hero_arm_ik.shoulder_lift_rad = 0.10
			_hero_arm_ik.spine_twist_rad = twist
			_hero_arm_ik.spine_pitch_rad = 0.04
			_hero_arm_ik.hand_lock_to_rest = false
			_hero_arm_ik.hand_extra_euler = Vector3(0.0, 0.0, 0.0)
			_hero_arm_ik.ik_weight = w
			return
		elif _hero_action_kind == "cast":
			if _hero_action_use_ik:
				var dy := 0.0
				var dx := 0.0
				var r_s := 1.0
				if _hero_arm_ik.has_idle_reference():
					var sh_l := _hero_arm_ik.get_idle_shoulder_local()
					r_s = clampf(_hero_arm_ik.get_idle_reach() / 0.48, 0.78, 1.42)
					dy = sh_l.y - 1.05
					dx = sh_l.x - (-0.30)
				var p_rest := Vector3(-0.36 * r_s + dx, 0.78 + dy, 0.12 * r_s)
				var p_raise := Vector3(-0.16 * r_s + dx * 0.4, 1.42 + dy, 0.56 * r_s)
				var tgt_l := p_raise
				var w := 1.0
				if p < 0.30:
					var u := smoothstep(0.0, 0.30, p)
					tgt_l = p_rest.lerp(p_raise, u)
					w = smoothstep(0.0, 0.16, p)
				elif p > 0.62:
					var u := smoothstep(0.62, 1.0, p)
					tgt_l = p_raise.lerp(p_rest, u)
					w = 1.0 - smoothstep(0.70, 1.0, p)
				_hero_arm_ik.steady_hold_mode = true
				_hero_arm_ik.hand_extra_in_root = true
				_hero_arm_ik.use_root_space = true
				_hero_arm_ik.target_root_node = _hero_root
				_hero_arm_ik.target_local_in_root = tgt_l
				_hero_arm_ik.pole_local_in_root = Vector3(-0.78 * r_s + dx, 1.24 + dy, 0.20 * r_s)
				_hero_arm_ik.shoulder_fwd_rad = 0.22
				_hero_arm_ik.shoulder_lift_rad = 0.20
				_hero_arm_ik.spine_twist_rad = 0.10
				_hero_arm_ik.spine_pitch_rad = -0.04
				_hero_arm_ik.hand_lock_to_rest = false
				_hero_arm_ik.hand_extra_euler = Vector3(-0.45, 0.0, 0.0)
				_hero_arm_ik.ik_weight = w
			else:
				_hero_arm_ik.ik_weight = 0.0
			return

	# 3. 第一人称常驻持握防晃（全角色通用）：
	# 切入第一人称后，非攻击/非画标记状态下（站立、行走、奔跑全程统一），将右手与手中武器稳稳锁定在
	# 该角色自身 Idle 基准推算出的右腰外侧位置与朝向（以 _hero_root 为参考系零帧滞后、并清除前臂扭转），
	# 彻底杜绝跑动甩臂、斧刃翻转、起停抽动；切回第三人称自动恢复自然甩臂！
	if is_instance_valid(_form):
		_hero_arm_ik.ik_weight=0.
		return
	if is_first_person():
		_hero_arm_ik.steady_hold_mode = true
		_hero_arm_ik.hand_extra_in_root = false
		_hero_arm_ik.use_root_space = true
		_hero_arm_ik.target_root_node = _hero_root
		_hero_arm_ik.target_local_in_root = _hero_arm_ik.get_steady_hold_local()
		_hero_arm_ik.pole_local_in_root = _hero_arm_ik.get_steady_pole_local()
		_hero_arm_ik.shoulder_fwd_rad = 0.0
		_hero_arm_ik.shoulder_lift_rad = 0.0
		_hero_arm_ik.spine_twist_rad = 0.0
		_hero_arm_ik.spine_pitch_rad = 0.0
		_hero_arm_ik.hand_extra_euler = Vector3.ZERO
		_hero_arm_ik.hand_lock_to_rest = true
		_hero_arm_ik.ik_weight = lerpf(_hero_arm_ik.ik_weight, 1.0, 1.0 - exp(-22.0 * delta))
		if _hero_model and absf(_hero_model.position.z) > 0.001:
			_hero_model.position.z = lerpf(_hero_model.position.z, 0.0, 1.0 - exp(-12.0 * delta))
		return

	_hero_arm_ik.steady_hold_mode = false
	_hero_arm_ik.hand_extra_in_root = false
	_hero_arm_ik.use_root_space = false
	_hero_arm_ik.hand_lock_to_rest = false
	_hero_arm_ik.shoulder_fwd_rad = 0.0
	_hero_arm_ik.shoulder_lift_rad = 0.0
	_hero_arm_ik.ik_weight = lerpf(_hero_arm_ik.ik_weight, 0.0, 1.0 - exp(-14.0 * delta))
	if _hero_model and absf(_hero_model.position.z) > 0.001:
		_hero_model.position.z = lerpf(_hero_model.position.z, 0.0, 1.0 - exp(-12.0 * delta))


func _sample_chalk_stroke_uv(kind: int, u: float) -> Vector2:
	# 返回墙面归一化局部坐标（x: -0.5左..+0.5右, y: -0.5上..+0.5下）
	if kind == 1: # × 叉号：先左上→右下，再右上→左下
		if u < 0.50:
			var t := u / 0.48
			return Vector2(lerpf(-0.34, 0.34, clampf(t, 0.0, 1.0)), lerpf(-0.34, 0.34, clampf(t, 0.0, 1.0)))
		var t2 := (u - 0.54) / 0.46
		return Vector2(lerpf(0.34, -0.34, clampf(t2, 0.0, 1.0)), lerpf(-0.34, 0.34, clampf(t2, 0.0, 1.0)))
	elif kind == 2: # → 右箭头：先横杆左→右，再箭头 V
		if u < 0.50:
			var t := clampf(u / 0.48, 0.0, 1.0)
			return Vector2(lerpf(-0.38, 0.36, t), 0.0)
		var t2 := clampf((u - 0.54) / 0.46, 0.0, 1.0)
		if t2 < 0.5:
			return Vector2(lerpf(0.10, 0.36, t2 * 2.0), lerpf(-0.26, 0.0, t2 * 2.0))
		return Vector2(lerpf(0.36, 0.10, (t2 - 0.5) * 2.0), lerpf(0.0, 0.26, (t2 - 0.5) * 2.0))
	elif kind == 3: # ← 左箭头
		var v := _sample_chalk_stroke_uv(2, u)
		return Vector2(-v.x, v.y)
	elif kind == 4: # ○ 圆圈
		var ang := -PI * 0.5 + u * TAU
		return Vector2(cos(ang) * 0.32, sin(ang) * 0.32)
	# 0 = 擦除：左右来回扫擦
	return Vector2(sin(u * TAU * 2.5) * 0.38, lerpf(-0.20, 0.20, u))


func _finish_wall_mark_action(aborted: bool) -> void:
	var was_torch := _hero_mark_is_torch_chop
	if was_torch and not aborted and not _hero_mark_stroke1_hit:
		_hero_mark_stroke1_hit = true
		_execute_torch_chop_impact(_hero_mark_torch_wk)
	_hero_mark_active = false
	_hero_mark_is_torch_chop = false
	_hero_mark_need_hit_now = false
	if _hero_chalk_node:
		_hero_chalk_node.visible = false
	if _hero_axe_node:
		_hero_axe_node.visible = true
	if _hero_model:
		_hero_model.position.z = 0.0
	if _hero_arm_ik:
		_hero_arm_ik.ik_weight = 0.0
	if not was_torch and _hero_mark_key != "" and _marks_nodes.has(_hero_mark_key):
		var rec: Dictionary = _marks_nodes[_hero_mark_key]
		(rec["mat"] as ShaderMaterial).set_shader_parameter("progress", 1.0)
	if not was_torch and not aborted:
		_save_wall_marks_file()


func _spawn_chalk_dust(pos: Vector3, normal: Vector3) -> void:
	if _vfx_root == null or _active_chalk_dust.size() >= 18:
		return
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.014, 0.014)
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = _tex_blood_stain
	mat.albedo_color = Color(1.0, 1.0, 0.98, 0.78)
	mi.material_override = mat
	mi.position = pos + Vector3(randf_range(-0.03, 0.03), randf_range(-0.02, 0.02), randf_range(-0.03, 0.03))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vfx_root.add_child(mi)
	var vel := normal * randf_range(0.18, 0.45) + Vector3(randf_range(-0.18, 0.18), randf_range(-0.10, 0.12), randf_range(-0.18, 0.18))
	_active_chalk_dust.append({"node": mi, "mat": mat, "vel": vel, "t": 0.0})


func _step_chalk_dust(delta: float) -> void:
	for i in range(_active_chalk_dust.size() - 1, -1, -1):
		var cd := _active_chalk_dust[i]
		cd["t"] = float(cd["t"]) + delta
		var frac := float(cd["t"]) / 0.72
		if frac >= 1.0:
			if is_instance_valid(cd["node"]):
				(cd["node"] as Node3D).queue_free()
			_active_chalk_dust.remove_at(i)
		else:
			var v: Vector3 = cd["vel"]
			v.y -= 0.95 * delta
			v *= exp(-2.2 * delta)
			cd["vel"] = v
			var nd: Node3D = cd["node"]
			nd.position += v * delta
			(cd["mat"] as StandardMaterial3D).albedo_color.a = 0.68 * (1.0 - frac)


func _setup_chalk_mark_resources() -> void:
	# 改为真实战斧劈砍墙面永久刻痕着色器与 128x128 深缝/崩口贴图（1:/ 2:× 3:> 4:<）
	_shader_chalk_mark = load("res://shaders/axe_gash.gdshader") as Shader
	_tex_chalk_marks.clear()
	_tex_chalk_marks.append(null)
	var data:=BiomeKit.axe_channels()
	for kind in [1, 2, 3, 4]:
		_tex_chalk_marks.append(ImageTexture.create_from_image(BiomeKit.axe_mark(kind,data)))


func _build_chalk_mark_texture(kind: int) -> ImageTexture:
	var sz := 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 0.0, 0.0, 0.0))

	# 沿笔画采样 220 个点，带粗糙手绘抖动与石砖粉笔颗粒断续感，R 通道存笔画顺序 [0..1]
	var steps := 220
	for i in range(steps):
		var u := float(i) / float(steps - 1)
		if kind in [1, 2, 3] and u > 0.48 and u < 0.54:
			continue
		var uv := _sample_chalk_stroke_uv(kind, u)
		var jitter_x := sin(u * 47.0 + float(kind) * 3.1) * 0.0028
		var jitter_y := cos(u * 53.0 + float(kind) * 2.3) * 0.0028
		var cx := (uv.x + jitter_x + 0.5) * float(sz)
		var cy := (uv.y + jitter_y + 0.5) * float(sz)
		var rad := 3.1 + sin(u * 29.0) * 0.55
		var x0 := maxi(0, int(floor(cx - rad - 1.0)))
		var x1 := mini(sz - 1, int(ceil(cx + rad + 1.0)))
		var y0 := maxi(0, int(floor(cy - rad - 1.0)))
		var y1 := mini(sz - 1, int(ceil(cy + rad + 1.0)))
		for py in range(y0, y1 + 1):
			for px in range(x0, x1 + 1):
				var d := sqrt((float(px) - cx) * (float(px) - cx) + (float(py) - cy) * (float(py) - cy))
				if d > rad:
					continue
				# 伪随机确定性颗粒（模拟粗糙白粉笔擦过石砖凹凸面）
				var h := sin(float(px * 127 + py * 311 + kind * 73)) * 43758.5453
				var grain: float = h - floorf(h)
				var edge_a := clampf(1.0 - (d / rad) * (d / rad), 0.0, 1.0)
				var a := clampf(edge_a * (0.55 + grain * 0.65), 0.0, 0.94)
				var old := img.get_pixel(px, py)
				if a > old.a:
					# 交叉点保留先画笔画的更小顺序值，防止第一笔中途出现小断口！
					var ord := minf(old.r, u) if old.a > 0.22 else u
					img.set_pixel(px, py, Color(ord, 0.0, 0.0, a))
	return ImageTexture.create_from_image(img)


func _current_floor_mark_key() -> String:
	return "%s|%s|%s" % [current_hero_name, current_branch, current_place]


func _load_wall_marks_file() -> void:
	if _marks_loaded:
		return
	_marks_loaded = true
	if not FileAccess.file_exists(WALL_MARKS_SAVE_PATH):
		return
	var f := FileAccess.open(WALL_MARKS_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) == TYPE_DICTIONARY:
		_marks_all_floors = parsed


func _save_wall_marks_file() -> void:
	var fkey := _current_floor_mark_key()
	var floor_d: Dictionary = {}
	for mk in _marks_nodes.keys():
		var k := int(_marks_nodes[mk]["kind"])
		if k > 0:
			floor_d[mk] = k
	if floor_d.is_empty():
		_marks_all_floors.erase(fkey)
	else:
		_marks_all_floors[fkey] = floor_d
	var f := FileAccess.open(WALL_MARKS_SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_marks_all_floors))
		f.close()


func _clear_wall_mark_nodes() -> void:
	for mk in _marks_nodes.keys():
		var nd = _marks_nodes[mk].get("node", null)
		if nd != null and is_instance_valid(nd):
			(nd as Node3D).queue_free()
	_marks_nodes.clear()


func _ensure_marks_root() -> void:
	if _marks_root == null or not is_instance_valid(_marks_root):
		_marks_root = Node3D.new()
		_marks_root.name = "WallChalkMarks"
		add_child(_marks_root)


func _spawn_wall_mark_mesh(mk: String, wg: Vector2i, fn: Vector2i, kind: int, init_prog: float) -> void:
	_ensure_marks_root()
	if _marks_nodes.has(mk):
		var old_nd = _marks_nodes[mk]["node"]
		if is_instance_valid(old_nd):
			(old_nd as Node3D).queue_free()
		_marks_nodes.erase(mk)
	if kind <= 0 or kind >= _tex_chalk_marks.size():
		return

	var wp := grid_to_world(wg.x, wg.y)
	var half := TILE * 0.5 + 0.008
	var yaw := atan2(float(fn.x), float(fn.y))
	var w_right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var side_shift := 0.46 if (_wall_torches.has(wg) and (_wall_torches[wg]["adj"] as Vector2i) == fn) else 0.0
	var pos := wp + Vector3(float(fn.x) * (half + 0.016), 1.24, float(fn.y) * (half + 0.016)) + w_right * side_shift

	var mi := MeshInstance3D.new()
	mi.name = "AxeGash_" + mk.replace(",", "_")
	var qm := QuadMesh.new()
	qm.size = Vector2(0.86, 0.86)
	mi.mesh = qm
	var smat := ShaderMaterial.new()
	smat.shader = _shader_chalk_mark
	smat.set_shader_parameter("gash_tex", _tex_chalk_marks[kind])
	smat.set_shader_parameter("progress", init_prog)
	var bi := clampi(get_cell_biome(wg), 0, BiomeKit.BIOME_CHIP_TINT.size() - 1)
	smat.set_shader_parameter("chip_tint", BiomeKit.BIOME_CHIP_TINT[bi])
	smat.set_shader_parameter("groove_tint", Color(0.025, 0.020, 0.020))
	mi.material_override = smat
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_marks_root.add_child(mi)
	_marks_nodes[mk] = {"node": mi, "mat": smat, "kind": kind, "grid": wg, "normal": fn}


func _sync_wall_marks_visibility(cutaway_walls: Dictionary) -> void:
	var fkey := _current_floor_mark_key()
	if fkey != _marks_loaded_floor:
		_marks_loaded_floor = fkey
		_clear_wall_mark_nodes()
		var saved = _marks_all_floors.get(fkey, null)
		if typeof(saved) == TYPE_DICTIONARY:
			for mk in saved.keys():
				var parts := str(mk).split(",")
				if parts.size() == 4:
					var wg := Vector2i(int(parts[0]), int(parts[1]))
					var fn := Vector2i(int(parts[2]), int(parts[3]))
					_spawn_wall_mark_mesh(str(mk), wg, fn, int(saved[mk]), 1.0)

	for mk in _marks_nodes.keys():
		var rec: Dictionary = _marks_nodes[mk]
		var wg: Vector2i = rec["grid"]
		var nd: Node3D = rec["node"]
		var vis := int(cells.get(wg, {}).get("hv", 0))
		if is_instance_valid(nd):
			nd.visible = (vis > 0 and not cutaway_walls.has(wg))


func get_marked_wall_grids() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for mk in _marks_nodes.keys():
		var wg: Vector2i = _marks_nodes[mk]["grid"]
		if not out.has(wg):
			out.append(wg)
	return out


func _find_facing_wall_for_mark() -> Dictionary:
	# 1. 第一人称：从眼睛位置沿真实视线方向发射 3D 射线（最远 3.4m），找命中的最近石墙面！
	if is_first_person() and _cam != null:
		var orig := _cam.global_position
		var dir := -_cam.global_transform.basis.z
		dir.y = 0.0
		if dir.length_squared() > 0.001:
			dir = dir.normalized()
			var prev_g := world_to_grid(orig)
			for i in range(1, 24):
				var dist := float(i) * 0.14
				var pt := orig + dir * dist
				var g := world_to_grid(pt)
				if g != prev_g:
					var hf := str(cells.get(g, {}).get("hf", ""))
					if _is_wall_feat(hf) and hf != "wall_grate" and hf != "wall_clear":
						var diff := prev_g - g
						var fn := Vector2i.ZERO
						if abs(diff.x) >= abs(diff.y):
							fn = Vector2i(signi(diff.x), 0)
						else:
							fn = Vector2i(0, signi(diff.y))
						if fn != Vector2i.ZERO:
							return {"grid": g, "normal": fn}
					prev_g = g

	# 2. 第三人称（或一视未直视墙面）：检查主角面朝方向及 4 邻格里最近的实墙面
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var fwd := Vector2(sin(_hero_yaw), cos(_hero_yaw))
	var best_g := Vector2i.ZERO
	var best_fn := Vector2i.ZERO
	var best_sc := -999.0
	for d in dirs:
		var wg := _hero_grid + d
		var hf := str(cells.get(wg, {}).get("hf", ""))
		if _is_wall_feat(hf) and hf != "wall_grate" and hf != "wall_clear":
			var sc := Vector2(float(d.x), float(d.y)).dot(fwd)
			if sc > best_sc:
				best_sc = sc
				best_g = wg
				best_fn = -d
	if best_fn != Vector2i.ZERO:
		return {"grid": best_g, "normal": best_fn}
	return {}


func try_mark_facing_wall() -> String:
	if not _hero_initialized or hero_dead:
		return ""
	if _hero_mark_active:
		_finish_wall_mark_action(false)

	var hit := _find_facing_wall_for_mark()
	if hit.is_empty():
		return "请靠近一面墙再用战斧砍出永久刻痕。"

	var wg: Vector2i = hit["grid"]
	var fn: Vector2i = hit["normal"]
	var mk := "%d,%d,%d,%d" % [wg.x, wg.y, fn.x, fn.y]
	var cur_k := int(_marks_nodes[mk]["kind"]) if _marks_nodes.has(mk) else 0
	# 真实战斧刻痕永不消失！在 1:/ -> 2:× -> 3:> -> 4:< 之间补劈加深，不再擦除！
	var next_k := (cur_k % 4) + 1

	_spawn_wall_mark_mesh(mk, wg, fn, next_k, 0.0)
	_save_wall_marks_file()

	var wp := grid_to_world(wg.x, wg.y)
	var half := TILE * 0.5 + 0.008
	var wall_yaw := atan2(float(fn.x), float(fn.y))
	_hero_mark_is_torch_chop = false
	_hero_mark_stroke1_hit = false
	_hero_mark_stroke2_hit = false
	_hero_mark_key = mk
	_hero_mark_kind = next_k
	_hero_mark_dur = 0.72 if next_k == 1 else 1.12
	var mr_vec := Vector3(cos(wall_yaw), 0.0, -sin(wall_yaw))
	var m_shift := 0.46 if (_wall_torches.has(wg) and (_wall_torches[wg]["adj"] as Vector2i) == fn) else 0.0
	_hero_mark_center = wp + Vector3(float(fn.x) * (half + 0.016), 1.24, float(fn.y) * (half + 0.016)) + mr_vec * m_shift
	_hero_mark_normal = Vector3(float(fn.x), 0.0, float(fn.y))
	_hero_mark_right = mr_vec
	_hero_mark_active = true
	_hero_mark_elapsed = 0.0
	_hero_mark_dust_acc = 0.0

	var face_yaw := atan2(float(-fn.x), float(-fn.y))
	_hero_yaw = face_yaw
	if is_first_person() and not camera_locked:
		_fp_goal_yaw = wrapf(face_yaw + PI, -PI, PI)
		_fp_goal_pitch = clampf(_fp_goal_pitch, -0.18, 0.16)

	# 保持右手紧握战斧劈墙，不再切粉笔！
	if _hero_chalk_node:
		_hero_chalk_node.visible = false
	if _hero_axe_node:
		_hero_axe_node.visible = true
	_play_anim(_hero_anim, ["Sword slash", "Attack", "Swing"], 0.48, 0.08, true)
	if not _aud_swing.is_empty():
		_play_sfx(_aud_swing[randi() % _aud_swing.size()], -6.0, randf_range(0.78, 0.92))

	const NAMES := ["", "已在墙上砍出永久 / 斜劈斧痕。", "已在墙上砍出永久 × 交叉斧痕。", "已在墙上砍出永久 > 指右斧痕。", "已在墙上砍出永久 < 指左斧痕。"]
	return NAMES[next_k]


func _on_axe_wall_or_torch_hit(blade_pt: Variant = null) -> void:
	if _hero_mark_is_torch_chop:
		_execute_torch_chop_impact(_hero_mark_torch_wk)
		return
	var wall_pt := _hero_mark_center + _hero_mark_normal * 0.04
	var pt := wall_pt
	if typeof(blade_pt) == TYPE_VECTOR3:
		var bp := blade_pt as Vector3
		if bp.distance_to(wall_pt) < 1.1:
			pt = bp.lerp(wall_pt, 0.45)
	_hero_hitstop_t = 0.042
	_shake_t = 0.11
	_shake_mag = 0.055
	_spawn_impact_sparks(pt, _hero_mark_normal, 18, Color(1.0, 0.86, 0.46))
	_trigger_impact_flash(pt, Color(1.0, 0.78, 0.36), 3.0)
	for _i in range(7):
		_spawn_chalk_dust(pt, _hero_mark_normal)
	_play_sfx(_aud_block_metal if _aud_block_metal else _aud_hit_chop, -3.5, randf_range(0.76, 0.96))


func _start_hero_nonhit_swing(tg: Vector2i, mode: String, ev: Dictionary) -> void:
	if _hero_atk_active and not _hero_atk_impact_done:
		_finalize_unfinished_hero_attack()
	if _hero_mark_active:
		_finish_wall_mark_action(true)
	var mp := grid_to_world(tg.x, tg.y)
	var tmid := get_live_monster_id_at_grid(tg)
	var tgt_r := 0.42
	if tmid != 0 and _monsters.has(tmid):
		var tmd: Dictionary = _monsters[tmid]
		var cmp: Vector3 = tmd["pos"]
		if Vector2(cmp.x - mp.x, cmp.z - mp.z).length() > 0.58:
			var snap_p := Vector3(mp.x, _get_actor_stair_y(tg, mp), mp.z)
			tmd["pos"] = snap_p
			if is_instance_valid(tmd["root"]):
				(tmd["root"] as Node3D).position = snap_p
		mp = tmd["pos"] as Vector3
		tgt_r = float(tmd["radius"])
	var syaw := atan2(mp.x - _hero_world_pos.x, mp.z - _hero_world_pos.z)
	_hero_yaw = syaw
	_hero_root.rotation.y = syaw
	_hero_atk_dur = _pose.strike_duration(mode=="miss") if is_instance_valid(_pose) else (.43 if mode=="miss" else .46)
	_hero_attack_t = _hero_atk_dur
	_hero_atk_active = true
	if is_instance_valid(_form):_form.on_strike()
	_hero_atk_elapsed = 0.0
	_hero_atk_is_crit = false
	_hero_atk_sweep=false
	_hero_atk_mode = mode
	_hero_atk_swing_sfx_done = false
	_hero_atk_impact_done = false
	_hero_atk_need_impact_now = false
	_hero_atk_target_grid = tg
	_hero_atk_target_world = mp + Vector3(0.0, 0.85, 0.0)
	_hero_atk_target_mid = tmid
	_hero_atk_side_world = _compute_corner_side_offset(_dcss_grid, tg)
	var d_flat := Vector2(mp.x - _hero_world_pos.x, mp.z - _hero_world_pos.z).length()
	_hero_atk_lunge_max = _compute_hero_melee_lunge(d_flat, tgt_r, mode == "miss")
	_hero_atk_impact_ev.clear()
	_hero_atk_kill_ev.clear()
	_hero_atk_block_ev = ev if mode == "block" else {}
	_hero_atk_miss_ev = ev if mode == "miss" else {}
	_clear_axe_blade_trail()
	_set_axe_trail_colors(false, mode)
	if is_first_person() and not camera_locked:
		_fp_goal_yaw = wrapf(syaw + PI, -PI, PI)
	_play_anim(_hero_anim, ["Idle", "idle"], 1.0, 0.08, false)
	if _pending_attack_grid == tg:
		_pending_attack_grid = Vector2i(-9999, -9999)
		_pending_attack_mid = 0


func _finalize_unfinished_hero_attack() -> void:
	var blade := _get_hero_axe_blade_world()
	var bp: Vector3 = blade["center"]
	# The actual off-axis hit(s) in this turn determine the sweep direction.
	if not reduced_motion and _hero_atk_sweep:
		var forward:=Vector3(sin(_hero_yaw),.0,cos(_hero_yaw))
		for extra in _followup_impacts:
			if extra.get("kind")!="hero_hit":continue
			var side:Vector3=extra.get("push_dir",forward)
			var mid2:=int(extra.get("mid",0))
			if forward.dot(side)>.98 or _monsters.get(mid2,{}).get("is_plant",false):continue
			var bisector:=forward.slerp(side,.5) if forward.dot(side)>-.99 else forward.rotated(Vector3.UP,PI*.5)
			_spawn_crescent_slash(_hero_world_pos+Vector3.UP*.789,atan2(bisector.x,bisector.z),Color("ffd581"),Color("f26e26"),1.446,9.,1.372)
			break
	_hero_atk_impact_done = true
	_hero_atk_need_impact_now = false
	if not _hero_atk_impact_ev.is_empty():
		var ev := _hero_atk_impact_ev.duplicate()
		_hero_atk_impact_ev.clear()
		ev["blade_pt"] = bp
		_execute_impact(ev)
	if not _hero_atk_kill_ev.is_empty():
		var kev := _hero_atk_kill_ev.duplicate()
		_hero_atk_kill_ev.clear()
		kev["vfx_pt"] = bp
		kev["contact"] = true
		_execute_impact(kev)
	if not _hero_atk_block_ev.is_empty():
		var bev := _hero_atk_block_ev.duplicate()
		_hero_atk_block_ev.clear()
		bev["mp"] = bp
		_execute_impact(bev)
	if not _hero_atk_miss_ev.is_empty():
		var mev := _hero_atk_miss_ev.duplicate()
		_hero_atk_miss_ev.clear()
		_execute_impact(mev)
	for extra in _followup_impacts:
		_execute_impact(extra)
	_followup_impacts.clear()


func _cache_hero_axe_in_hand_xf() -> void:
	_hero_axe_in_hand_ok = false
	if _hero_axe_node == null or _hero_skel == null or _hero_rhand_idx < 0:
		return
	var xf := Transform3D.IDENTITY
	var cur: Node = _hero_axe_node
	while cur != null and cur != _hero_skel:
		if cur is BoneAttachment3D:
			var ba := cur as BoneAttachment3D
			var bidx := ba.bone_idx
			if bidx < 0 and ba.bone_name != "":
				bidx = _hero_skel.find_bone(ba.bone_name)
			if bidx >= 0:
				_hero_rhand_idx = bidx
			_hero_axe_in_hand_xf = xf
			_hero_axe_in_hand_ok = true
			return
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()


func _get_hero_axe_world_xf() -> Transform3D:
	if _hero_axe_in_hand_ok and _hero_skel != null and is_instance_valid(_hero_skel) and _hero_rhand_idx >= 0:
		return _hero_skel.global_transform * _hero_skel.get_bone_global_pose(_hero_rhand_idx) * _hero_axe_in_hand_xf
	if _hero_axe_node != null and is_instance_valid(_hero_axe_node):
		return _hero_axe_node.global_transform
	return Transform3D.IDENTITY


func _get_hero_axe_blade_world() -> Dictionary:
	# 按当前手持武器的实测局部刃口坐标计算（默认严格对应 loot_axe.glb）
	var xf := _get_hero_axe_world_xf()
	var b_in: Vector3 = _hero_wpn_spec.get("b_in", Vector3(-0.08, 0.44, 0.0))
	var b_out: Vector3 = _hero_wpn_spec.get("b_out", Vector3(-0.258, 0.775, 0.0))
	var b_c: Vector3 = _hero_wpn_spec.get("b_c", Vector3(-0.258, 0.635, 0.0))
	return {
		"inner": xf * b_in,
		"outer": xf * b_out,
		"center": xf * b_c,
	}


func _setup_axe_blade_trail() -> void:
	if _axe_trail_mi != null and is_instance_valid(_axe_trail_mi):
		return
	_axe_trail_mesh = ImmediateMesh.new()
	_axe_trail_mat = ShaderMaterial.new()
	_axe_trail_mat.shader = load("res://shaders/blade_trail.gdshader")
	_axe_trail_mat.set_shader_parameter("streak_tex", _tex_vfx_streak)
	_axe_trail_mi = MeshInstance3D.new()
	_axe_trail_mi.name = "HeroAxeBladeTrail"
	_axe_trail_mi.mesh = _axe_trail_mesh
	_axe_trail_mi.material_override = _axe_trail_mat
	_axe_trail_mi.top_level = true
	_axe_trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_axe_trail_mi.extra_cull_margin = 4.0
	_axe_trail_mi.visible = false
	_vfx_root.add_child(_axe_trail_mi)
	_set_axe_trail_colors(false, "hit")


func _set_axe_trail_colors(crit: bool, mode: String) -> void:
	if _axe_trail_mat == null:
		return
	if mode == "miss":
		_axe_trail_mat.set_shader_parameter("core_col", Color(0.92, 0.96, 1.0))
		_axe_trail_mat.set_shader_parameter("edge_col", Color(0.42, 0.56, 0.78))
		_axe_trail_mat.set_shader_parameter("intensity", 1.8)
	elif mode == "wall" or mode == "block":
		_axe_trail_mat.set_shader_parameter("core_col", Color(1.0, 0.96, 0.86))
		_axe_trail_mat.set_shader_parameter("edge_col", Color(0.92, 0.66, 0.28))
		_axe_trail_mat.set_shader_parameter("intensity", 2.3)
	elif crit:
		_axe_trail_mat.set_shader_parameter("core_col", Color(1.0, 0.96, 0.78))
		_axe_trail_mat.set_shader_parameter("edge_col", Color(1.0, 0.30, 0.03))
		_axe_trail_mat.set_shader_parameter("intensity", 2.9)
	else:
		_axe_trail_mat.set_shader_parameter("core_col", Color(1.0, 0.96, 0.86))
		_axe_trail_mat.set_shader_parameter("edge_col", Color(1.0, 0.46, 0.08))
		_axe_trail_mat.set_shader_parameter("intensity", 2.4)


func _clear_axe_blade_trail() -> void:
	_axe_trail_pts.clear()
	_axe_trail_sample_now = false
	if _axe_trail_mesh != null:
		_axe_trail_mesh.clear_surfaces()
	if _axe_trail_mi != null and is_instance_valid(_axe_trail_mi):
		_axe_trail_mi.visible = false


func _catmull_rom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _rebuild_axe_blade_trail_mesh() -> void:
	if _axe_trail_mesh == null or _axe_trail_mi == null:
		return
	var n := _axe_trail_pts.size()
	if n < 2:
		_axe_trail_mesh.clear_surfaces()
		_axe_trail_mi.visible = false
		return
	var sub := 4
	var dense_in: Array[Vector3] = []
	var dense_out: Array[Vector3] = []
	var dense_a: Array[float] = []
	for i in range(n - 1):
		var i0 := maxi(0, i - 1)
		var i1 := i
		var i2 := i + 1
		var i3 := mini(n - 1, i + 2)
		var a1 := clampf(1.0 - float(_axe_trail_pts[i1]["age"]) / maxf(0.02, float(_axe_trail_pts[i1]["life"])), 0.0, 1.0)
		var a2 := clampf(1.0 - float(_axe_trail_pts[i2]["age"]) / maxf(0.02, float(_axe_trail_pts[i2]["life"])), 0.0, 1.0)
		var steps := sub if i < n - 2 else sub + 1
		for s in range(steps):
			var t := float(s) / float(sub)
			dense_in.append(_catmull_rom(_axe_trail_pts[i0]["in"], _axe_trail_pts[i1]["in"], _axe_trail_pts[i2]["in"], _axe_trail_pts[i3]["in"], t))
			dense_out.append(_catmull_rom(_axe_trail_pts[i0]["out"], _axe_trail_pts[i1]["out"], _axe_trail_pts[i2]["out"], _axe_trail_pts[i3]["out"], t))
			dense_a.append(lerpf(a1, a2, t))
	var m := dense_in.size()
	_axe_trail_mesh.clear_surfaces()
	_axe_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(m):
		var u := float(i) / float(m - 1)
		# 尾端（u=0）自然收尖成锋利月牙刃尖，告别平头矩形切口！
		var w_taper := pow(clampf(u, 0.0, 1.0), 0.55)
		var pt_in := dense_out[i].lerp(dense_in[i], w_taper)
		var col := Color(1.0, 1.0, 1.0, dense_a[i])
		_axe_trail_mesh.surface_set_color(col)
		_axe_trail_mesh.surface_set_uv(Vector2(u, 0.0))
		_axe_trail_mesh.surface_add_vertex(pt_in)
		_axe_trail_mesh.surface_set_color(col)
		_axe_trail_mesh.surface_set_uv(Vector2(u, 1.0))
		_axe_trail_mesh.surface_add_vertex(dense_out[i])
	_axe_trail_mesh.surface_end()
	if _axe_trail_mat != null:
		_axe_trail_mat.set_shader_parameter("scroll_t", _time_s)
	_axe_trail_mi.visible = true


func _on_post_ik_tick(delta: float) -> void:
	# 在 RightArmIKModifier (process_priority=500) 求解完 RightHand 骨骼后立刻执行，零帧滞后！
	delta = minf(delta, 0.05)
	var dt_trail := delta * (0.04 if _hero_hitstop_t > 0.0 else 1.0)
	if not _axe_trail_pts.is_empty():
		for i in range(_axe_trail_pts.size() - 1, -1, -1):
			_axe_trail_pts[i]["age"] = float(_axe_trail_pts[i]["age"]) + dt_trail
			if float(_axe_trail_pts[i]["age"]) >= float(_axe_trail_pts[i]["life"]):
				_axe_trail_pts.remove_at(i)
	if _axe_trail_sample_now and _hero_axe_node != null and _hero_axe_node.visible:
		var blade := _get_hero_axe_blade_world()
		var add_ok := _axe_trail_pts.is_empty()
		if not add_ok:
			var prev_out: Vector3 = _axe_trail_pts[_axe_trail_pts.size() - 1]["out"]
			add_ok = prev_out.distance_to(blade["outer"] as Vector3) >= 0.025
		if add_ok:
			_axe_trail_pts.append({"in": blade["inner"], "out": blade["outer"], "age": 0.0, "life": 0.24})
			while _axe_trail_pts.size() > 24:
				_axe_trail_pts.pop_front()
	_rebuild_axe_blade_trail_mesh()

	if _hero_atk_need_impact_now:
		_finalize_unfinished_hero_attack()
	if _hero_mark_need_hit_now:
		_hero_mark_need_hit_now = false
		_on_axe_wall_or_torch_hit(_get_hero_axe_blade_world()["center"])


# ==============================================================================
#  实物火把交互（拿取/插回/扔地/吹灭/重燃/斧头砍断翻滚落地并慢慢熄灭）
# ==============================================================================

func _create_detached_torch_visual(scl: float, parent: Node3D) -> Dictionary:
	# 仅复制 wall_torch_sconce.glb 里的 torch 木柄与火焰（不含铁壁托架）并居中对齐
	var wrap := Node3D.new()
	wrap.scale = Vector3(scl, scl, scl)
	parent.add_child(wrap)
	var src := _spawn_glb("res://assets/pbr_kit/env/wall_torch_sconce.glb", Vector3(0.0, -2.18, -0.045), 0.0, Vector3.ONE, wrap)
	_style_torch_sconce(src)
	var br := _find_node_by_name(src, "wall-torch-bracket-mesh") as Node3D
	if br:
		br.visible = false
	var flames: Array[Node3D] = []
	for ch in src.find_children("*", "Node3D", true, false):
		var cnm := ch.name.to_lower()
		if cnm.contains("flame") or cnm.contains("ember"):
			flames.append(ch as Node3D)
	var ap := _find_anim_player(src)
	if ap:
		for a in ap.get_animation_list():
			var anim := ap.get_animation(a)
			if anim:
				anim.loop_mode = Animation.LOOP_LINEAR
			ap.play(a)
			break
	var tip := Node3D.new()
	tip.position = Vector3(0.0, 0.36, 0.0)
	wrap.add_child(tip)
	return {"wrap": wrap, "src": src, "flames": flames, "tip": tip, "ap": ap}


func _set_sconce_playing(td: Dictionary, playing: bool) -> void:
	var ap: AnimationPlayer = td.fixture.ap
	if ap and ap.active != playing:
		ap.active = playing


func _apply_wall_torch_visual(td: Dictionary) -> void:
	if not td.has("fixture"):
		return
	var st := str(td.get("state", "lit"))
	var fixture: Dictionary = td["fixture"]
	var tn = fixture.torch_node
	var stub = fixture.stub_node
	var flames: Array = fixture.flame_nodes
	var ap = fixture.ap
	if tn != null and is_instance_valid(tn):
		(tn as Node3D).visible = (st == "lit" or st == "out")
	if stub != null and is_instance_valid(stub):
		(stub as Node3D).visible = (st == "cut")
	var show_f := (st == "lit")
	for fn in flames:
		if is_instance_valid(fn):
			(fn as Node3D).visible = show_f
	if ap != null and is_instance_valid(ap):
		var ap_n := ap as AnimationPlayer
		ap_n.active = show_f
		ap_n.speed_scale = 1.0 if show_f else 0.0


func _sync_hero_torch_visual() -> void:
	_wardrobe.show_equipment()
	if _hero_torch_node and is_instance_valid(_hero_torch_node):
		_hero_torch_node.visible = hero_has_torch
	for fn in _hero_torch_flames:
		if is_instance_valid(fn):
			fn.visible = hero_has_torch and hero_torch_lit
	if _hero_shield_node and is_instance_valid(_hero_shield_node):
		_hero_shield_node.visible = not hero_has_torch
	if _hero_back_shield and is_instance_valid(_hero_back_shield):
		_hero_back_shield.visible = hero_has_torch
	_torch_sort_cd = 0.0


func _load_torch_states_file() -> void:
	if _torch_states_loaded:
		return
	_torch_states_loaded = true
	if not FileAccess.file_exists(TORCH_STATES_SAVE_PATH):
		return
	var f := FileAccess.open(TORCH_STATES_SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) == TYPE_DICTIONARY:
		_torch_states_all_floors = parsed


func _get_saved_torch_state(tkey: String) -> String:
	var fkey := _current_floor_mark_key()
	var fd = _torch_states_all_floors.get(fkey, null)
	if typeof(fd) == TYPE_DICTIONARY and fd.has(tkey):
		return str(fd[tkey])
	return "lit"


func _save_torch_states_file() -> void:
	var fkey := _current_floor_mark_key()
	var fd: Dictionary = {}
	for wk in _wall_torches.keys():
		var td: Dictionary = _wall_torches[wk]
		var st := str(td.get("state", "lit"))
		if st != "lit":
			fd[str(td["tkey"])] = st
	if fd.is_empty():
		_torch_states_all_floors.erase(fkey)
	else:
		_torch_states_all_floors[fkey] = fd
	var f := FileAccess.open(TORCH_STATES_SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_torch_states_all_floors))
		f.close()


func _spawn_smoke_puff(pos: Vector3, sz: float = 0.16, life: float = 1.8) -> void:
	if _vfx_root == null or _active_smoke.size() >= 28:
		return
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(sz, sz)
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = _tex_blood_stain
	mat.albedo_color = Color(0.68, 0.70, 0.74, 0.42)
	mi.material_override = mat
	mi.position = pos + Vector3(randf_range(-0.04, 0.04), randf_range(0.0, 0.04), randf_range(-0.04, 0.04))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vfx_root.add_child(mi)
	var vel := Vector3(randf_range(-0.14, 0.14), randf_range(0.42, 0.78), randf_range(-0.14, 0.14))
	_active_smoke.append({"node": mi, "mat": mat, "vel": vel, "t": 0.0, "life": life})


func _spawn_dropped_torch(pos: Vector3, vel: Vector3, lit: bool, is_cut: bool, burn_sec: float = 22.0) -> void:
	var holder := Node3D.new()
	holder.name = "DroppedTorch_%d" % _dropped_torch_seq
	_dropped_torch_seq += 1
	holder.position = pos
	_torches_root.add_child(holder)
	var built := _create_detached_torch_visual(1.45, holder)
	var flames: Array = built["flames"]
	for fn in flames:
		if is_instance_valid(fn):
			(fn as Node3D).visible = lit
	if not lit:
		_darken_corpse_materials(built["wrap"] as Node, 0.35)
	_dropped_torches.append({
		"id": _dropped_torch_seq - 1,
		"node": holder,
		"wrap": built["wrap"],
		"flames": flames,
		"ap": built["ap"],
		"pos": pos,
		"vel": vel,
		"ang_vel": Vector3(randf_range(5.0, 9.5), randf_range(-4.0, 4.0), randf_range(-6.0, 6.0)),
		"on_ground": false,
		"bounced": false,
		"lit": lit,
		"is_cut": is_cut,
		"burn_t": burn_sec if lit else 0.0,
		"burn_max": burn_sec,
		"smoke_t": 0.0 if lit else 2.2,
		"smoke_acc": 0.0,
		"phase": randf() * 6.28,
		"charred": not lit,
	})
	_torch_sort_cd = 0.0


func _execute_torch_chop_impact(wk: Vector2i) -> void:
	if not _wall_torches.has(wk):
		return
	var td: Dictionary = _wall_torches[wk]
	var st := str(td.get("state", "lit"))
	if st != "lit" and st != "out":
		return
	var was_lit := (st == "lit")
	var fp: Vector3 = td["flame_pos"]
	var adj: Vector2i = td["adj"]
	var nrm := Vector3(float(adj.x), 0.0, float(adj.y))
	td["state"] = "cut"
	td["smoke_t"] = 2.0
	_smoking_torches[wk] = true
	_apply_wall_torch_visual(td)
	_save_torch_states_file()
	_torch_sort_cd = 0.0

	_hero_hitstop_t = 0.055
	_shake_t = 0.14
	_shake_mag = 0.075
	_spawn_impact_sparks(fp - Vector3(0.0, 0.16, 0.0), nrm, 24, Color(1.0, 0.72, 0.24))
	_trigger_impact_flash(fp, Color(1.0, 0.65, 0.18), 4.2)
	for _i in range(6):
		_spawn_chalk_dust(fp - Vector3(0.0, 0.18, 0.0), nrm)
	_play_sfx(_aud_hit_chop if _aud_hit_chop else _aud_block_metal, -2.5, randf_range(0.88, 1.06))

	var launch_v := nrm * randf_range(1.6, 2.6) + Vector3(randf_range(-0.9, 0.9), randf_range(1.4, 2.3), randf_range(-0.9, 0.9))
	_spawn_dropped_torch(fp - Vector3(0.0, 0.12, 0.0), launch_v, was_lit, true, 22.0)


func _step_torches_and_smoke(delta: float) -> void:
	# 1. 仅遍历当前正在冒余烟的墙面火把（平时 0 次迭代，告别每帧遍历 150+ 把火把！）
	if not _smoking_torches.is_empty():
		var done_sm: Array[Vector2i] = []
		for wk_raw in _smoking_torches.keys():
			var wk: Vector2i = wk_raw
			if not _wall_torches.has(wk):
				done_sm.append(wk)
				continue
			var td: Dictionary = _wall_torches[wk]
			var smt := float(td.get("smoke_t", 0.0))
			if smt > 0.0:
				td["smoke_t"] = smt - delta
				td["smoke_acc"] = float(td.get("smoke_acc", 0.0)) + delta
				if float(td["smoke_acc"]) >= 0.14:
					td["smoke_acc"] = 0.0
					_spawn_smoke_puff(td["flame_pos"] as Vector3, 0.14, 1.6)
			else:
				done_sm.append(wk)
		for wk in done_sm:
			_smoking_torches.erase(wk)

	# 2. 掉落/砍断的地面火把物理下落、翻滚弹跳与慢慢熄灭
	for dt in _dropped_torches:
		var nd: Node3D = dt["node"]
		if not is_instance_valid(nd):
			continue
		if not bool(dt["on_ground"]):
			var v: Vector3 = dt["vel"]
			v.y -= 13.5 * delta
			var p: Vector3 = dt["pos"]
			var nx := p.x + v.x * delta
			var nz := p.z + v.z * delta
			var ng := world_to_grid(Vector3(nx, 0.0, nz))
			if _is_tile_blocking_walk(ng.x, ng.y):
				v.x = -v.x * 0.35
				v.z = -v.z * 0.35
			else:
				p.x = nx
				p.z = nz
			p.y += v.y * delta
			var av: Vector3 = dt["ang_vel"]
			nd.rotation += av * delta
			if p.y <= 0.065:
				p.y = 0.065
				if not bool(dt["bounced"]) and absf(v.y) > 2.0:
					dt["bounced"] = true
					v.y = absf(v.y) * 0.28
					v.x *= 0.55
					v.z *= 0.55
					dt["ang_vel"] = av * 0.45
					_play_sfx(_aud_hit_chop if _aud_hit_chop else _aud_ui_click, -8.5, randf_range(0.62, 0.78))
					if bool(dt["lit"]):
						_spawn_impact_sparks(p, Vector3.UP, 10, Color(1.0, 0.72, 0.22))
				else:
					dt["on_ground"] = true
					v = Vector3.ZERO
					nd.rotation = Vector3(PI * 0.5, nd.rotation.y, 0.0)
			dt["pos"] = p
			dt["vel"] = v
			nd.position = p
		if bool(dt["lit"]):
			var bt := float(dt["burn_t"]) - delta
			dt["burn_t"] = bt
			var frac := clampf(bt / maxf(0.1, float(dt["burn_max"])), 0.0, 1.0)
			var flick := 1.0 + (0.28 * sin(_time_s * 18.0 + float(dt["phase"]))) * (1.0 - frac)
			var fsc := clampf((0.18 + 0.82 * sqrt(frac)) * flick, 0.08, 1.15)
			for fn in (dt["flames"] as Array):
				if is_instance_valid(fn):
					(fn as Node3D).scale = Vector3(fsc, fsc, fsc)
			dt["smoke_acc"] = float(dt["smoke_acc"]) + delta
			var sm_int := lerpf(0.16, 0.55, frac)
			if float(dt["smoke_acc"]) >= sm_int:
				dt["smoke_acc"] = 0.0
				_spawn_smoke_puff((dt["pos"] as Vector3) + Vector3(0.0, 0.08, 0.0), lerpf(0.20, 0.10, frac), 1.5)
			if bt <= 0.0:
				dt["lit"] = false
				dt["smoke_t"] = 2.6
				for fn in (dt["flames"] as Array):
					if is_instance_valid(fn):
						(fn as Node3D).visible = false
				if dt["ap"] != null and is_instance_valid(dt["ap"]):
					(dt["ap"] as AnimationPlayer).speed_scale = 0.0
				if not bool(dt["charred"]):
					dt["charred"] = true
					_darken_corpse_materials(dt["wrap"] as Node, 0.34)
				_torch_sort_cd = 0.0
		else:
			var smt2 := float(dt.get("smoke_t", 0.0))
			if smt2 > 0.0:
				dt["smoke_t"] = smt2 - delta
				dt["smoke_acc"] = float(dt["smoke_acc"]) + delta
				if float(dt["smoke_acc"]) >= 0.18:
					dt["smoke_acc"] = 0.0
					_spawn_smoke_puff((dt["pos"] as Vector3) + Vector3(0.0, 0.06, 0.0), 0.16, 1.7)

	# 3. 更新余烟上升消散
	for i in range(_active_smoke.size() - 1, -1, -1):
		var sm: Dictionary = _active_smoke[i]
		sm["t"] = float(sm["t"]) + delta
		var frac := float(sm["t"]) / maxf(0.1, float(sm["life"]))
		if frac >= 1.0:
			if is_instance_valid(sm["node"]):
				(sm["node"] as Node3D).queue_free()
			_active_smoke.remove_at(i)
		else:
			var nd: Node3D = sm["node"]
			nd.position += (sm["vel"] as Vector3) * delta
			var sc := 1.0 + frac * 2.2
			nd.scale = Vector3(sc, sc, sc)
			(sm["mat"] as StandardMaterial3D).albedo_color.a = 0.38 * (1.0 - frac)


func get_nearest_torch_interaction() -> Dictionary:
	var best_wk := Vector2i(-9999, -9999)
	var best_d := TILE * 1.75
	for wk in _wall_torches.keys():
		var td: Dictionary = _wall_torches[wk]
		if not bool(td["active"]):
			continue
		var d := (td["flame_pos"] as Vector3).distance_to(_hero_world_pos + Vector3(0.0, 1.1, 0.0))
		if d < best_d:
			best_d = d
			best_wk = wk

	var best_drop_idx := -1
	var best_drop_d := TILE * 1.45
	for i in range(_dropped_torches.size()):
		var dt: Dictionary = _dropped_torches[i]
		var d := (dt["pos"] as Vector3).distance_to(_hero_world_pos)
		if d < best_drop_d:
			best_drop_d = d
			best_drop_idx = i

	var actions: Array[String] = []
	if best_wk.x > -9000:
		var st := str(_wall_torches[best_wk].get("state", "lit"))
		if st == "lit":
			if not hero_has_torch:
				actions.append("take")
			actions.append("blow")
			actions.append("chop")
		elif st == "out":
			if hero_has_torch and hero_torch_lit:
				actions.append("light")
			if not hero_has_torch:
				actions.append("take")
			actions.append("chop")
		elif st == "taken":
			if hero_has_torch:
				actions.append("place")
		return {"available": not actions.is_empty(), "kind": "wall", "wk": best_wk, "state": st, "actions": actions}

	if best_drop_idx >= 0:
		var dt: Dictionary = _dropped_torches[best_drop_idx]
		var lit := bool(dt["lit"])
		var is_cut := bool(dt["is_cut"])
		if lit:
			actions.append("blow")
		elif hero_has_torch and hero_torch_lit and not is_cut:
			actions.append("light")
		if not hero_has_torch and not is_cut:
			actions.append("take_drop")
		if not actions.is_empty():
			return {"available": true, "kind": "drop", "drop_idx": best_drop_idx, "lit": lit, "actions": actions}

	if hero_has_torch:
		if hero_torch_lit:
			actions.append("blow_held")
		actions.append("drop")
		return {"available": true, "kind": "held", "lit": hero_torch_lit, "actions": actions}

	return {"available": false, "actions": actions}


func interact_torch(action: String) -> String:
	var info := get_nearest_torch_interaction()
	if not bool(info.get("available", false)):
		return "附近没有可交互的火把。"
	var kind := str(info.get("kind", ""))

	if kind == "wall":
		var wk: Vector2i = info["wk"]
		var td: Dictionary = _wall_torches[wk]
		var st := str(td.get("state", "lit"))
		if action == "take" and not hero_has_torch and (st == "lit" or st == "out"):
			hero_has_torch = true
			hero_torch_lit = (st == "lit")
			td["state"] = "taken"
			_apply_wall_torch_visual(td)
			_sync_hero_torch_visual()
			_save_torch_states_file()
			play_ui_click()
			return "已从墙上取下火把（塔盾暂收背后）。" if hero_torch_lit else "已取下熄灭的火把。"
		elif action == "place" and hero_has_torch and st == "taken":
			td["state"] = "lit" if hero_torch_lit else "out"
			hero_has_torch = false
			hero_torch_lit = false
			_apply_wall_torch_visual(td)
			_sync_hero_torch_visual()
			_save_torch_states_file()
			play_ui_click()
			return "已将火把插回墙面铁托架。"
		elif action == "blow" and st == "lit":
			td["state"] = "out"
			td["smoke_t"] = 2.6
			td["smoke_acc"] = 0.0
			_smoking_torches[wk] = true
			_apply_wall_torch_visual(td)
			_save_torch_states_file()
			_torch_sort_cd = 0.0
			if not _aud_swing.is_empty():
				_play_sfx(_aud_swing[0], -5.0, 0.56)
			return "你吹灭了墙上的火把，余烟袅袅升起。"
		elif action == "light" and st == "out" and hero_has_torch and hero_torch_lit:
			td["state"] = "lit"
			_apply_wall_torch_visual(td)
			_save_torch_states_file()
			_torch_sort_cd = 0.0
			_spawn_impact_sparks(td["flame_pos"] as Vector3, Vector3.UP, 12, Color(1.0, 0.78, 0.28))
			_play_sfx(_aud_spell_cast if _aud_spell_cast else _aud_ui_click, -7.0, 1.35)
			return "已重新点燃墙上的火把。"
		elif action == "chop" and (st == "lit" or st == "out"):
			if _hero_mark_active:
				_finish_wall_mark_action(false)
			var adj: Vector2i = td["adj"]
			var nrm := Vector3(float(adj.x), 0.0, float(adj.y))
			var wyaw := atan2(nrm.x, nrm.z)
			_hero_mark_is_torch_chop = true
			_hero_mark_torch_wk = wk
			_hero_mark_stroke1_hit = false
			_hero_mark_stroke2_hit = false
			_hero_mark_kind = 1
			_hero_mark_dur = 0.72
			_hero_mark_center = (td["flame_pos"] as Vector3) - Vector3(0.0, 0.14, 0.0)
			_hero_mark_normal = nrm
			_hero_mark_right = Vector3(cos(wyaw), 0.0, -sin(wyaw))
			_hero_mark_active = true
			_hero_mark_elapsed = 0.0
			var fyaw := atan2(-nrm.x, -nrm.z)
			_hero_yaw = fyaw
			if is_first_person() and not camera_locked:
				_fp_goal_yaw = wrapf(fyaw + PI, -PI, PI)
			if _hero_chalk_node:
				_hero_chalk_node.visible = false
			if _hero_axe_node:
				_hero_axe_node.visible = true
			_play_anim(_hero_anim, ["Sword slash", "Attack", "Swing"], 0.50, 0.08, true)
			return "一斧砍向墙面火把！"

	if kind == "drop":
		var idx := int(info["drop_idx"])
		if idx >= 0 and idx < _dropped_torches.size():
			var dt: Dictionary = _dropped_torches[idx]
			if action == "blow" and bool(dt["lit"]):
				dt["lit"] = false
				dt["burn_t"] = 0.0
				dt["smoke_t"] = 2.4
				for fn in (dt["flames"] as Array):
					if is_instance_valid(fn):
						(fn as Node3D).visible = false
				_torch_sort_cd = 0.0
				if not _aud_swing.is_empty():
					_play_sfx(_aud_swing[0], -5.0, 0.56)
				return "已吹灭地上的火把。"
			elif action == "take_drop" and not hero_has_torch and not bool(dt["is_cut"]):
				hero_has_torch = true
				hero_torch_lit = bool(dt["lit"])
				if is_instance_valid(dt["node"]):
					(dt["node"] as Node3D).queue_free()
				_dropped_torches.remove_at(idx)
				_sync_hero_torch_visual()
				play_ui_click()
				return "已拾起地上的火把。"
			elif action == "light" and hero_has_torch and hero_torch_lit and not bool(dt["is_cut"]):
				dt["lit"] = true
				dt["burn_t"] = 22.0
				dt["burn_max"] = 22.0
				for fn in (dt["flames"] as Array):
					if is_instance_valid(fn):
						(fn as Node3D).visible = true
				_torch_sort_cd = 0.0
				return "已重新点燃地上的火把。"

	if hero_has_torch:
		if action == "blow_held" and hero_torch_lit:
			hero_torch_lit = false
			_sync_hero_torch_visual()
			if _hero_torch_tip and is_instance_valid(_hero_torch_tip):
				for _i in range(4):
					_spawn_smoke_puff(_hero_torch_tip.global_position, 0.14, 1.5)
			if not _aud_swing.is_empty():
				_play_sfx(_aud_swing[0], -5.0, 0.56)
			return "已吹灭手中的火把。"
		elif action == "drop":
			var fwd := Vector3(sin(_hero_yaw), 0.0, cos(_hero_yaw))
			var sp := _hero_world_pos + fwd * 0.45 + Vector3(0.0, 1.05, 0.0)
			var was_lit := hero_torch_lit
			hero_has_torch = false
			hero_torch_lit = false
			_sync_hero_torch_visual()
			_spawn_dropped_torch(sp, fwd * 2.2 + Vector3(0.0, 1.2, 0.0), was_lit, false, 28.0)
			return "已将火把扔到地上，它会慢慢熄灭。" if was_lit else "已将熄灭的火把扔到地上。"

	return ""


# ==============================================================================
#  怪物专属攻击触发 + 死亡倒地动画与地图遗骸 + 目标选择锁定
# ==============================================================================

func _trigger_monster_attack_anim(ag: Vector2i, yaw: float) -> Dictionary:
	var res := {"hit_t": 0.30, "sfx": "beast", "style": "axe_cleave", "tint": Color(1.0, 0.42, 0.24), "mid": 0}
	var ap := grid_to_world(ag.x, ag.y)
	var dcss_hp := grid_to_world(_dcss_grid.x, _dcss_grid.y)
	for mid in _monsters.keys():
		var md: Dictionary = _monsters[mid]
		if md["grid"] == ag and not bool(md["is_plant"]):
			var dur := float(md.get("atk_total", 0.78))
			var mr := float(md["radius"])
			var astyle := str(md.get("atk_style", "axe_cleave"))
			var mpos: Vector3 = md["pos"]
			# 若怪物视觉位置仍滞后在上一格/墙后，先收拢到真实相邻攻击格，避免从墙体背面扑出！
			if Vector2(mpos.x - ap.x, mpos.z - ap.z).length() > 1.35 or (not _has_line_of_sight_world(mpos, _hero_world_pos) and _has_line_of_sight_world(ap, dcss_hp)):
				mpos = Vector3(ap.x, _get_actor_stair_y(ag, ap), ap.z)
				md["pos"] = mpos
				if is_instance_valid(md["root"]):
					(md["root"] as Node3D).position = mpos
			if Vector2(_hero_world_pos.x - dcss_hp.x, _hero_world_pos.z - dcss_hp.z).length() > 0.85 and not _has_line_of_sight_world(mpos, _hero_world_pos):
				var sh := Vector3(dcss_hp.x, _hero_world_pos.y, dcss_hp.z)
				_hero_world_pos.x = sh.x
				_hero_world_pos.z = sh.z
				if _hero_root:
					_hero_root.position = _hero_world_pos
			var live_yaw := atan2(_hero_world_pos.x - mpos.x, _hero_world_pos.z - mpos.z)
			var d_flat := Vector2(_hero_world_pos.x - mpos.x, _hero_world_pos.z - mpos.z).length()
			md["yaw"] = live_yaw
			if is_instance_valid(md["root"]):
				(md["root"] as Node3D).rotation.y = live_yaw
			md["attack_t"] = dur
			md["atk_elapsed"] = 0.0
			md["atk_bolt_sent"] = false
			md["last_atk_t"] = _time_s
			md["atk_side_world"] = _compute_corner_side_offset(ag, _dcss_grid)
			if bool(md.get("atk_has_bolt", false)) and astyle in ["slug_spit", "spell_bolt"] and d_flat > 1.25:
				md["atk_lunge_d"] = clampf(d_flat * 0.25, 0.22, 0.60)
			else:
				var armed_pad := 0.16 if astyle in ["axe_cleave", "heavy_slam", "spear_stab"] else 0.0
				var standoff := HERO_RADIUS + mr * 0.72 + armed_pad
				md["atk_lunge_d"] = clampf(d_flat - standoff, 0.28, 2.35)
			if selected_monster_id == 0 and int(md.get("att", 0)) < 2:
				selected_monster_id = mid
				target_changed.emit(mid)
			var ma: AnimationPlayer = md["anim"]
			var played := false
			if ma:
				played = _play_anim(ma, ["Sword attack", "Sword slash", "Spell cast", "Attack"], 0.72, 0.06, true)
			if not played and ma:
				_play_anim(ma, ["Run", "Fly", "Crawl", "Walk"], 1.55, 0.06, true)
			res["hit_t"] = float(md.get("atk_hit_t", 0.30))
			res["sfx"] = str(md.get("atk_sfx", "beast"))
			res["style"] = astyle
			res["tint"] = md.get("atk_tint", Color(1.0, 0.42, 0.24))
			res["mid"] = mid
			break
	return res


func _trigger_nearest_adj_monster_swing() -> void:
	var best_mid := 0
	var best_score := 1e9
	for mid in _monsters.keys():
		var md: Dictionary = _monsters[mid]
		if bool(md["is_plant"]) or float(md["attack_t"]) > 0.0 or int(md.get("att", 0)) >= 2:
			continue
		var mg: Vector2i = md["grid"]
		if maxi(abs(mg.x - _dcss_grid.x), abs(mg.y - _dcss_grid.y)) > 1:
			continue
		var d := (md["pos"] as Vector3).distance_to(_hero_world_pos)
		var sc := d + (0.0 if _has_line_of_sight_world(md["pos"] as Vector3, _hero_world_pos) else 3.0)
		if sc < best_score:
			best_score = sc
			best_mid = mid
	if best_mid != 0:
		var md: Dictionary = _monsters[best_mid]
		var mp: Vector3 = md["pos"]
		_trigger_monster_attack_anim(md["grid"] as Vector2i, atan2(_hero_world_pos.x - mp.x, _hero_world_pos.z - mp.z))


func _darken_corpse_materials(node: Node, mul: float = 0.62) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is ShaderMaterial:
					var dsh := mat.duplicate() as ShaderMaterial
					dsh.set_shader_parameter("hostile",.0)
					dsh.set_shader_parameter("status_rim",.0)
					dsh.set_shader_parameter("status_tint",.0)
					if _char_vc_shader_opaque != null and dsh.shader == _char_vc_shader_alpha:
						dsh.shader = _char_vc_shader_opaque
					var ac_v = dsh.get_shader_parameter("albedo_color")
					var ac: Color = ac_v as Color if ac_v is Color else Color.WHITE
					dsh.set_shader_parameter("albedo_color", Color(ac.r * mul, ac.g * mul, ac.b * mul, 1.0))
					var rv_v = dsh.get_shader_parameter("roughness_val")
					var rv: float = float(rv_v) if (typeof(rv_v) == TYPE_FLOAT or typeof(rv_v) == TYPE_INT) else 0.55
					dsh.set_shader_parameter("roughness_val", clampf(rv + 0.16, 0.45, 0.98))
					dsh.set_shader_parameter("bounce_lift", 0.0)
					dsh.set_shader_parameter("status_tint", 0.0)
					dsh.set_shader_parameter("status_rim", 0.0)
					mi.set_surface_override_material(s, dsh)
				elif mat is StandardMaterial3D:
					var dm := mat.duplicate() as StandardMaterial3D
					dm.albedo_color = Color(dm.albedo_color.r * mul, dm.albedo_color.g * mul, dm.albedo_color.b * mul, dm.albedo_color.a)
					dm.roughness = clampf(dm.roughness + 0.16, 0.45, 0.98)
					dm.rim_enabled=false
					dm.emission_enabled = false
					mi.set_surface_override_material(s, dm)
	for ch in node.get_children():
		_darken_corpse_materials(ch, mul)


func _turn_monster_into_corpse(mid: int, hit_dir: Vector3) -> void:
	# No corpse material, reparent, or blood pool for a transient fire entity.
	if _monsters.has(mid) and _monsters[mid].get("move_mode","")=="foxfire":
		_dying_monsters.erase(mid)
		_remove_monster_by_id(mid)
		return
	_dying_monsters.erase(mid)
	_missing_monsters.erase(mid)
	if not _monsters.has(mid):
		return
	var md: Dictionary = _monsters[mid]
	if md.has("binding"):_strike_paint.snare.clear(md)
	if selected_monster_id == mid:
		selected_monster_id = 0
		target_changed.emit(0)
	_monsters.erase(mid)

	for k in ["lf_sh", "rf_sh"]:
		var sh = md.get(k, null)
		if sh != null and is_instance_valid(sh):
			(sh as Node3D).queue_free()

	for field in ["top_ring","crown_ring"]:
		var outline=md.get(field)
		if is_instance_valid(outline):outline.hide()
	var root_nd: Node3D = md["root"]
	var model_nd: Node3D = md["model"]
	if not is_instance_valid(root_nd) or not is_instance_valid(model_nd):
		return
	var ap: AnimationPlayer = md["anim"]
	if ap and is_instance_valid(ap):
		ap.stop(false)
	_retire_settled_at(md["grid"])
	_darken_corpse_materials(model_nd, 0.48)
	if root_nd.get_parent() != _corpses_root:
		root_nd.reparent(_corpses_root, true)

	var pos: Vector3 = md["pos"]
	var yaw := float(md["yaw"])
	if hit_dir.length_squared() > 0.01:
		yaw = atan2(-hit_dir.x, -hit_dir.z)
	root_nd.rotation.y = yaw

	var bcol: Color = md.get("corpse_blood", Color(0.38, 0.03, 0.025, 0.82))
	var bsz := float(md.get("corpse_blood_sz", 1.05))
	var pool_d := _make_blood_stain_quad(bsz, bcol, _corpses_root, Vector3(pos.x, 0.011, pos.z))
	(pool_d["node"] as Node3D).scale = Vector3(0.22, 1.0, 0.22)

	var cstyle := str(md.get("corpse_style", "side_fall"))
	var cseed := int(abs(mid * 73 + int(pos.x * 19.0)))
	var side_s := 1.0 if (cseed & 1) == 0 else -1.0
	var scl_b := float(md["scale"])
	var goal_rot := Vector3.ZERO
	var goal_scl := Vector3(scl_b, scl_b, scl_b)
	var goal_y := float(md.get("corpse_y", 0.18))
	var dur := 0.68
	match cstyle:
		"back_fall":
			goal_rot = Vector3(-1.48, 0.0, side_s * 0.14)
		"bat_drop":
			goal_rot = Vector3(1.50, side_s * 0.45, side_s * 2.2)
			dur = 0.56
		"spider_flip":
			goal_rot = Vector3(0.08, 0.0, side_s * 3.06)
			goal_scl = Vector3(scl_b * 0.88, scl_b * 0.92, scl_b * 0.88)
			dur = 0.62
		"snake_collapse":
			goal_rot = Vector3(0.0, 0.0, side_s * 1.42)
			goal_scl = Vector3(scl_b * 1.06, scl_b * 0.46, scl_b * 1.08)
		"slug_flatten":
			goal_rot = Vector3.ZERO
			goal_scl = Vector3(scl_b * 1.24, scl_b * 0.34, scl_b * 1.18)
			dur = 0.78
		"ghost_wisp":
			goal_rot = Vector3(1.42, 0.0, 0.0)
			goal_scl = Vector3(scl_b * 1.12, scl_b * 0.14, scl_b * 1.12)
			dur = 0.88
		"plant_wilt":
			goal_rot = Vector3(0.0, 0.0, side_s * 1.32)
		_:
			goal_rot = Vector3(0.0, 0.0, side_s * 1.48)

	_corpses.append({
		"root": root_nd,
		"model": model_nd,
		"pool": pool_d["node"],
		"start_pos": model_nd.position,
		"start_rot": model_nd.rotation,
		"start_scl": model_nd.scale,
		"body_size":clampf(float(md.get("height",1.12)),.2,2.9),
		"goal_y": goal_y,
		"goal_rot": goal_rot,
		"goal_scl": goal_scl,
		"cstyle": cstyle,
		"t": 0.0,
		"dur": dur,
		"settled": false,
		"pos": pos,
		"yaw": yaw,
		"sym": str(md["sym"]),
		"zh": str(md["zh"]),
		"seed": cseed,
		"grid": md["grid"] as Vector2i,
	})


func _spawn_settled_corpse(pos: Vector3, yaw: float, sym: String, zh: String, cseed: int) -> void:
	if _corpses.size() >= 120:
		return
	var spec := _pick_monster_spec(sym, zh)
	if spec.get("move_mode","")=="foxfire":return
	var prof := BiomeKit.get_combat_and_corpse_profile(sym, zh)
	var root_nd := Node3D.new()
	root_nd.position = pos
	root_nd.rotation.y = yaw
	_corpses_root.add_child(root_nd)
	var scl_b := float(spec["scale"])
	var model_nd := _spawn_glb(str(spec["path"]), Vector3(0.0, float(prof["corpse_y"]), 0.0), 0.0, Vector3(scl_b, scl_b, scl_b), root_nd)
	_apply_char_materials(model_nd, spec["tint"] as Color)
	var ap := _find_anim_player(model_nd)
	if ap:
		ap.stop(false)
	_darken_corpse_materials(model_nd, 0.48)
	root_nd.scale=Vector3(.86,.61,.86)
	var side_s := 1.0 if (cseed & 1) == 0 else -1.0
	var cstyle := str(prof["corpse_style"])
	match cstyle:
		"back_fall": model_nd.rotation = Vector3(-1.48, 0.0, side_s * 0.14)
		"bat_drop": model_nd.rotation = Vector3(1.50, side_s * 0.45, side_s * 2.2)
		"spider_flip":
			model_nd.rotation = Vector3(0.08, 0.0, side_s * 3.06)
			model_nd.scale = Vector3(scl_b * 0.88, scl_b * 0.92, scl_b * 0.88)
		"snake_collapse":
			model_nd.rotation = Vector3(0.0, 0.0, side_s * 1.42)
			model_nd.scale = Vector3(scl_b * 1.06, scl_b * 0.46, scl_b * 1.08)
		"slug_flatten":
			model_nd.scale = Vector3(scl_b * 1.24, scl_b * 0.34, scl_b * 1.18)
		"ghost_wisp":
			model_nd.rotation = Vector3(1.42, 0.0, 0.0)
			model_nd.scale = Vector3(scl_b * 1.12, scl_b * 0.14, scl_b * 1.12)
		"plant_wilt": model_nd.rotation = Vector3(0.0, 0.0, side_s * 1.32)
		_: model_nd.rotation = Vector3(0.0, 0.0, side_s * 1.48)
	var pool_d := _make_blood_stain_quad(float(prof["corpse_blood_sz"]), prof["corpse_blood"] as Color, _corpses_root, Vector3(pos.x, 0.011, pos.z))
	_corpses.append({
		"root": root_nd, "model": model_nd, "pool": pool_d["node"],
		"settled": true, "pos": pos, "yaw": yaw, "sym": sym, "zh": zh, "seed": cseed,
		"grid": world_to_grid(pos),
	})


func _step_corpses(delta: float) -> void:
	for index in range(_corpses.size()-1,-1,-1):
		var cd:Dictionary=_corpses[index]
		if bool(cd["settled"]):
			if cd.has("fade"):
				var left:=maxf(0.,float(cd.fade)-delta*3.8)
				cd.fade=left
				if left<=0.:
					_release_corpse(index)
				else:
					var k:=smoothstep(0.,1.,left)
					cd.root.scale=Vector3(.86,.61*k,.86)
					cd.pool.scale=Vector3(k,1.,k)
			continue
		cd["t"] = float(cd["t"]) + delta
		var dur := maxf(0.15, float(cd["dur"]))
		var u := clampf(float(cd["t"]) / dur, 0.0, 1.0)
		# 重力加速砸地 + 落地 0.82 处轻微反弹
		var ease_g := u * u
		if u > 0.80:
			var bu := (u - 0.80) / 0.20
			ease_g = 1.0 - sin(bu * PI) * 0.06
		var m: Node3D = cd["model"]
		var sp: Vector3 = cd["start_pos"]
		var sr: Vector3 = cd["start_rot"]
		var ss: Vector3 = cd["start_scl"]
		var gy := float(cd["goal_y"])
		var gr: Vector3 = cd["goal_rot"]
		var gs: Vector3 = cd["goal_scl"]
		if is_instance_valid(m):
			m.position = Vector3(lerpf(sp.x, 0.0, ease_g), lerpf(sp.y, gy, ease_g), lerpf(sp.z, 0.0, ease_g))
			m.rotation = sr.lerp(gr, ease_g)
			m.scale = ss.lerp(gs, ease_g)
		var settle:=smoothstep(.65,1.,u)
		cd.root.scale=Vector3.ONE.lerp(Vector3(.86,.61,.86),settle)
		var pool = cd.get("pool", null)
		if pool != null and is_instance_valid(pool):
			var ps := lerpf(0.22, 1.0, smoothstep(0.25, 1.0, u))
			(pool as Node3D).scale = Vector3(ps, 1.0, ps)
		if u >= 1.0:
			cd["settled"] = true
			var item:Dictionary=cells.get(cd.grid,{})
			if int(item.get("hv",0))<1 or not _is_remains(item.get("hi")):
				cd.fade=1.
			var height:=float(cd.get("body_size",1.1))
			if int(item.get("hv",0))==2:
				var scale0:=smoothstep(.4,2.22,height)
				_soundscape.play("cloth_drop" if height<.98 else "fall",lerpf(-21.5,-11.3,scale0),lerpf(1.207,.84,scale0),2)


# The map can contain remains before this turn's melee or missile has landed.
# In that case keep the live rig, which becomes the one animated body on contact.
func _awaiting_fall(g:Vector2i)->bool:
	if not _killed_grids.has(g) or _time_s-float(_killed_grids[g])>1.81:return false
	for id in _monsters:
		if _monsters[id].grid==g and _is_monster_protected_by_hero_attack(id,g):return true
	return false


func _has_corpse_near(wp: Vector3, rad: float) -> bool:
	var r2 := rad * rad
	for cd in _corpses:
		if (cd["pos"] as Vector3).distance_squared_to(wp) <= r2:
			return true
	return false


func _guess_sym_from_corpse_name(nm: String) -> String:
	var low := nm.to_lower()
	if low.contains("bat") or nm.contains("蝙蝠"): return "b"
	if low.contains("rat") or low.contains("quokka") or nm.contains("鼠"): return "r"
	if low.contains("goblin") or low.contains("hobgoblin") or nm.contains("哥布林") or nm.contains("地精"): return "g"
	if low.contains("kobold") or nm.contains("狗头人"): return "K"
	if low.contains("orc") or nm.contains("兽人"): return "o"
	if low.contains("troll") or low.contains("ogre") or nm.contains("巨魔") or nm.contains("食人魔"): return "T"
	if low.contains("hound") or low.contains("jackal") or low.contains("gnoll") or nm.contains("犬") or nm.contains("豺"): return "h"
	if low.contains("snake") or low.contains("adder") or low.contains("cobra") or low.contains("python") or nm.contains("蛇") or nm.contains("蝮"): return "S"
	if low.contains("lizard") or low.contains("iguana") or low.contains("gecko") or nm.contains("蜥") or nm.contains("壁虎"): return "l"
	if low.contains("spider") or low.contains("cockroach") or low.contains("ant") or nm.contains("蛛") or nm.contains("蟑螂"): return "s"
	if low.contains("frog") or low.contains("toad") or nm.contains("蛙"): return "F"
	if low.contains("slug") or low.contains("worm") or low.contains("ooze") or nm.contains("蛞蝓") or nm.contains("蠕虫"): return "m"
	if low.contains("skeleton") or nm.contains("骷髅"): return "z"
	if low.contains("zombie") or nm.contains("僵尸"): return "Z"
	if low.contains("imp") or nm.contains("小魔"): return "5"
	return ""


static func _is_remains(data:Variant)->bool:
	if not data is Dictionary:return false
	if data.has("c"):return int(data.c)==12
	var name0:=str(data.get("n","")).to_lower()
	return "corpse" in name0 or "skeleton" in name0 or "尸体" in name0 or "骸骨" in name0


func _release_corpse(index:int)->void:
	var cd:Dictionary=_corpses[index]
	for key in ["root","pool"]:
		var instance=cd.get(key)
		if is_instance_valid(instance):
			instance.hide()
			instance.queue_free()
	_corpses.remove_at(index)


func _retire_settled_at(key:Vector2i)->void:
	for index in range(_corpses.size()-1,-1,-1):
		if _corpses[index].settled and _corpses[index].grid==key:
			_release_corpse(index)


func _clear_corpse_nodes() -> void:
	for index in range(_corpses.size()-1,-1,-1):
		_release_corpse(index)


func select_monster_at_screen(screen_pos: Vector2) -> int:
	if _cam == null:
		return 0
	var fp_mode := is_first_person()
	var cam_p := _cam.global_position
	var best_mid := 0
	var best_score := 1e9
	# A plaque may have been moved clear of the hero or another name.
	# Prefer the actual drawn hit rectangle to a ray hitting a different cell.
	for id in label_bounds:
		var mark:Dictionary=label_bounds[id]
		if not mark.box.has_point(screen_pos) or not _monsters.has(id):continue
		var seen:Dictionary=_monsters[id]
		if _dying_monsters.has(id) or _missing_monsters.has(id) or int(seen.att)>=2:continue
		if seen.grid!=mark.grid or int(cells.get(seen.grid,{}).get("hv",0))!=2:continue
		var d0:=screen_pos.distance_to(mark.box.get_center())
		if d0<best_score:
			best_score=d0
			best_mid=id
	if best_mid!=0:
		selected_monster_id=best_mid
		target_changed.emit(best_mid)
		play_ui_click()
		return best_mid
	for mid in _monsters.keys():
		var md: Dictionary = _monsters[mid]
		if bool(md["is_plant"]) or _dying_monsters.has(mid) or _missing_monsters.has(mid) or int(md.get("att", 0)) >= 2:
			continue
		var mp: Vector3 = md["pos"]
		var mg_s: Vector2i = md["grid"]
		if int(cells.get(mg_s,{}).get("hv",0))!=2:continue
		var dt_s := maxi(abs(mg_s.x - _dcss_grid.x), abs(mg_s.y - _dcss_grid.y))
		if fp_mode and dt_s > 2 and _is_world_point_wall_occluded(cam_p, mp + Vector3(0.0, float(md["height"]) * 0.58, 0.0)):
			continue
		var mh := float(md["height"])
		var head_w := mp + Vector3(0.0, mh + 0.28, 0.0)
		var body_w := mp + Vector3(0.0, mh * 0.52, 0.0)
		# 1. 头顶名牌宽容点击热区
		if not label_bounds.has(mid) and not _cam.is_position_behind(head_w):
			var sp := _cam.unproject_position(head_w)
			var r := Rect2(sp.x - 62.0, sp.y - 40.0, 124.0, 48.0)
			if r.has_point(screen_pos):
				var sc := sp.distance_to(screen_pos)
				if sc < best_score:
					best_score = sc
					best_mid = mid
					continue
		# 2. 3D 身体包围球射线拾取
		var ro := _cam.project_ray_origin(screen_pos)
		var rd := _cam.project_ray_normal(screen_pos)
		var t := maxf(0.0, (body_w - ro).dot(rd))
		var closest := ro + rd * t
		var hit_r := maxf(float(md["radius"]) * 1.45, mh * 0.58)
		if closest.distance_to(body_w) <= hit_r:
			if t * 10.0 < best_score:
				best_score = t * 10.0
				best_mid = mid
	if best_mid != 0:
		selected_monster_id = best_mid
		target_changed.emit(best_mid)
		play_ui_click()
	return best_mid


func cycle_selected_monster() -> int:
	var cands: Array[Array] = []
	for mid in _monsters.keys():
		var md: Dictionary = _monsters[mid]
		if bool(md["is_plant"]) or _dying_monsters.has(mid) or _missing_monsters.has(mid) or int(md.get("att", 0)) >= 2:
			continue
		var d2 := (md["pos"] as Vector3).distance_squared_to(_hero_world_pos)
		cands.append([d2, mid])
	if cands.is_empty():
		selected_monster_id = 0
		target_changed.emit(0)
		return 0
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var next_mid := int(cands[0][1])
	for i in range(cands.size()):
		if int(cands[i][1]) == selected_monster_id:
			next_mid = int(cands[(i + 1) % cands.size()][1])
			break
	selected_monster_id = next_mid
	target_changed.emit(next_mid)
	play_ui_click()
	return next_mid


func clear_selected_monster() -> void:
	if selected_monster_id != 0:
		selected_monster_id = 0
		target_changed.emit(0)


func get_selected_monster_info() -> Dictionary:
	if selected_monster_id == 0 or not _monsters.has(selected_monster_id) or _dying_monsters.has(selected_monster_id) or _missing_monsters.has(selected_monster_id):
		if selected_monster_id != 0:
			selected_monster_id = 0
		return {}
	var md: Dictionary = _monsters[selected_monster_id]
	var mg: Vector2i = md["grid"]
	if int(cells.get(mg,{}).get("hv",0))!=2:
		selected_monster_id=0
		return {}
	var dt := maxi(abs(mg.x - _dcss_grid.x), abs(mg.y - _dcss_grid.y))
	return {
		"id": selected_monster_id,
		"zh": str(md["zh"]),
		"grid": mg,
		"dist_tiles": dt,
		"dmg": int(md["dmg"]),
		"att": int(md.get("att", 0)),
		"sleep": bool(md.get("sleep", false)),
		"threat": int(md.get("threat", 1)),
		"uniq": bool(md.get("uniq", false)),
		"cast": bool(md.get("cast", false)),
		"rng": bool(md.get("rng", false)),
		"spd": int(md.get("spd", 10)),
		"ac": int(md.get("ac", 0)),
		"ev": int(md.get("ev", 10)),
		"wl": int(md.get("wl", 0)),
		"mhp": str(md.get("mhp", "")),
		"wpn": str(md.get("wpn", "")),
		"unus": bool(md.get("unus", false)),
		"gear": str(md.get("gear", "")),
		"st": md.get("st", []) as Array,
	}


func _step_target_ring(delta: float) -> void:
	if _target_ring == null or not is_instance_valid(_target_ring):
		return
	if _encounter.choosing or selected_monster_id == 0 or not _monsters.has(selected_monster_id) or _dying_monsters.has(selected_monster_id) or _missing_monsters.has(selected_monster_id):
		_target_ring.visible = false
		return
	var md: Dictionary = _monsters[selected_monster_id]
	var mp: Vector3 = md["pos"]
	var m_nd: Node3D = md.get("model", null)
	var r_nd: Node3D = md.get("root", null)
	if m_nd and r_nd and is_instance_valid(m_nd) and is_instance_valid(r_nd):
		var gw := r_nd.global_transform * Vector3(m_nd.position.x, 0.0, m_nd.position.z)
		mp.x = gw.x
		mp.z = gw.z
	var mr := clampf(float(md["radius"]) * 2.1, 0.85, 1.45)
	var pulse := 1.0 + 0.08 * sin(_time_s * 6.5)
	_target_ring.visible = true
	_target_ring.position = Vector3(mp.x, mp.y + 0.028, mp.z)
	_target_ring.scale = Vector3(mr * pulse, 0.08, mr * pulse)
	_target_ring.rotation.y = fmod(_target_ring.rotation.y + delta * .62, TAU)


# ==============================================================================
#  v19 核心玩法 100% 视觉对齐：云雾 / 陷阱 / 符文门 / 27神明祭坛 / 威胁度 / 战术网格
# ==============================================================================

func _make_unshaded_ring_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


static func _dcss_ansi_color(idx: int) -> Color:
	match idx & 15:
		0: return Color(0.28, 0.28, 0.32)
		1: return Color(0.22, 0.42, 0.88)
		2: return Color(0.22, 0.78, 0.36)
		3: return Color(0.20, 0.76, 0.82)
		4: return Color(0.86, 0.24, 0.22)
		5: return Color(0.78, 0.28, 0.82)
		6: return Color(0.74, 0.50, 0.22)
		7: return Color(0.80, 0.82, 0.86)
		8: return Color(0.46, 0.48, 0.54)
		9: return Color(0.46, 0.68, 1.0)
		10: return Color(0.46, 0.98, 0.52)
		11: return Color(0.48, 0.96, 1.0)
		12: return Color(1.0, 0.42, 0.38)
		13: return Color(1.0, 0.50, 0.96)
		14: return Color(1.0, 0.90, 0.34)
		_: return Color(0.96, 0.96, 0.98)


static func _god_theme_color(hs: String) -> Color:
	if hs == "altar_ecumenical":
		return Color(0.86, 0.92, 1.0)
	if not hs.begins_with("altar_"):
		return Color(0.94, 0.80, 0.42)
	var gid := int(hs.substr(6))
	match gid:
		1: return Color(0.94, 0.96, 1.0)
		2: return Color(1.0, 0.92, 0.46)
		3: return Color(0.38, 0.64, 0.36)
		4: return Color(0.58, 0.22, 0.26)
		5: return Color(1.0, 0.34, 0.92)
		6: return Color(0.42, 0.54, 1.0)
		7: return Color(0.42, 0.78, 0.94)
		8: return Color(0.98, 0.22, 0.16)
		9: return Color(0.30, 0.62, 1.0)
		10: return Color(0.96, 0.14, 0.14)
		11: return Color(0.82, 0.44, 0.98)
		12: return Color(0.98, 0.96, 0.86)
		13: return Color(0.68, 0.20, 0.96)
		14: return Color(0.96, 0.56, 0.20)
		15: return Color(0.36, 0.96, 0.56)
		16: return Color(0.42, 0.88, 0.28)
		17: return Color(0.76, 0.66, 0.48)
		18: return Color(0.56, 0.42, 0.98)
		19: return Color(0.32, 0.36, 0.62)
		20: return Color(1.0, 0.84, 0.16)
		21: return Color(0.42, 0.94, 1.0)
		22: return Color(0.78, 0.48, 0.34)
		23: return Color(0.98, 0.46, 0.26)
		24: return Color(0.98, 0.38, 0.58)
		25: return Color(0.52, 0.92, 0.78)
		26: return Color(0.96, 0.36, 0.24)
		27: return Color(1.0, 0.52, 0.12)
		_: return Color(0.94, 0.80, 0.42)


static func _shop_theme_color(hs: String) -> Color:
	match hs:
		"shop_weapon": return Color(1.0, 0.46, 0.24)
		"shop_armour": return Color(0.48, 0.72, 0.94)
		"shop_potion": return Color(0.32, 0.94, 0.64)
		"shop_scroll": return Color(0.98, 0.92, 0.66)
		"shop_book": return Color(0.46, 0.58, 1.0)
		"shop_jewellery": return Color(0.98, 0.48, 0.86)
		"shop_gadget": return Color(0.78, 0.42, 1.0)
		"shop_antique": return Color(1.0, 0.82, 0.22)
		"shop_food": return Color(0.46, 0.88, 0.36)
		_: return Color(1.0, 0.76, 0.28)


static func _cloud_theme_color(k: String) -> Color:
	match k:
		"fire": return Color(1.0, 0.38, 0.10)
		"cold": return Color(0.46, 0.84, 1.0)
		"poison": return Color(0.28, 0.94, 0.30)
		"mephitic": return Color(0.66, 0.88, 0.22)
		"miasma": return Color(0.56, 0.18, 0.62)
		"acid": return Color(0.84, 1.0, 0.16)
		"steam": return Color(0.86, 0.90, 0.96)
		"storm": return Color(0.44, 0.76, 1.0)
		"holy": return Color(1.0, 0.94, 0.58)
		"chaos": return Color(1.0, 0.30, 0.84)
		"mutagenic": return Color(0.94, 0.32, 0.98)
		"petrify": return Color(0.72, 0.68, 0.60)
		"spectral": return Color(0.42, 0.92, 0.84)
		"tloc": return Color(0.66, 0.42, 1.0)
		"rain": return Color(0.46, 0.72, 0.98)
		"ink": return Color(0.16, 0.16, 0.22)
		"mist": return Color(0.78, 0.84, 0.90)
		_: return Color(0.56, 0.58, 0.62)


func _add_runed_door_seal(leaf_parent: Node3D, holder: Node3D) -> void:
	var smat := _make_unshaded_ring_mat(Color(1.0, 0.76, 0.24, 0.92))
	var pmat := _make_unshaded_ring_mat(Color(0.78, 0.34, 1.0, 0.96))
	var ox := 0.66 if leaf_parent != holder else 0.0
	for side_s in [-1.0, 1.0]:
		var fs := float(side_s)
		_add_stair_box(leaf_parent, Vector3(0.26, 0.26, 0.020), Vector3(ox, 1.02, fs * 0.10), smat, Vector3(0.0, 0.0, 45.0))
		_add_stair_box(leaf_parent, Vector3(0.15, 0.15, 0.022), Vector3(ox, 1.02, fs * 0.118), pmat, Vector3(0.0, 0.0, 45.0))
	_add_stair_box(holder, Vector3(1.18, 0.022, 0.12), Vector3(0.0, 0.018, 0.0), _make_unshaded_ring_mat(Color(1.0, 0.68, 0.18, 0.82)))


func _build_trap_prop(holder: Node3D, hs: String) -> void:
	match hs:
		"trap_web":
			var wmat := _make_unshaded_ring_mat(Color(0.90, 0.92, 0.94, 0.76))
			for i in range(4):
				_add_stair_box(holder, Vector3(1.32, 0.012, 0.028), Vector3(0.0, 0.020, 0.0), wmat, Vector3(0.0, float(i) * 45.0, 0.0))
			_add_floor_threshold_ring(holder, Color(0.88, 0.90, 0.94, 0.68), Vector3(0.0, 0.022, 0.0), 0.30, 0.33)
			_add_floor_threshold_ring(holder, Color(0.88, 0.90, 0.94, 0.56), Vector3(0.0, 0.022, 0.0), 0.54, 0.57)
		"trap_net":
			var nmat := _make_unshaded_ring_mat(Color(0.84, 0.68, 0.34, 0.86))
			for off in [-0.34, 0.0, 0.34]:
				var foff := float(off)
				_add_stair_box(holder, Vector3(1.12, 0.016, 0.036), Vector3(0.0, 0.020, foff), nmat)
				_add_stair_box(holder, Vector3(0.036, 0.016, 1.12), Vector3(foff, 0.020, 0.0), nmat)
		"trap_tele", "trap_disp":
			var tc := Color(0.32, 0.86, 1.0) if hs == "trap_tele" else Color(0.74, 0.44, 1.0)
			_add_floor_threshold_ring(holder, tc, Vector3(0.0, 0.022, 0.0), 0.48, 0.58)
			_add_floor_threshold_ring(holder, Color(1.0, 1.0, 1.0, 0.72), Vector3(0.0, 0.024, 0.0), 0.22, 0.27)
			var tm := _make_unshaded_ring_mat(Color(tc.r, tc.g, tc.b, 0.82))
			_add_stair_box(holder, Vector3(0.96, 0.014, 0.05), Vector3(0.0, 0.022, 0.0), tm, Vector3(0.0, 45.0, 0.0))
			_add_stair_box(holder, Vector3(0.96, 0.014, 0.05), Vector3(0.0, 0.022, 0.0), tm, Vector3(0.0, -45.0, 0.0))
		"trap_shaft":
			var cm := CylinderMesh.new()
			cm.top_radius = 0.52
			cm.bottom_radius = 0.48
			cm.height = 0.03
			cm.radial_segments = 16
			var cmi := MeshInstance3D.new()
			cmi.mesh = cm
			cmi.position = Vector3(0.0, 0.016, 0.0)
			var dmat := StandardMaterial3D.new()
			dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dmat.albedo_color = Color(0.02, 0.015, 0.02, 1.0)
			cmi.material_override = dmat
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(cmi)
			_add_floor_threshold_ring(holder, Color(0.96, 0.60, 0.18), Vector3(0.0, 0.024, 0.0), 0.52, 0.62)
		"trap_alarm":
			_add_floor_threshold_ring(holder, Color(1.0, 0.18, 0.16), Vector3(0.0, 0.024, 0.0), 0.48, 0.60)
			_add_floor_threshold_ring(holder, Color(1.0, 0.78, 0.24), Vector3(0.0, 0.026, 0.0), 0.20, 0.28)
			_add_halo_orb(holder, Vector3(0.0, 0.34, 0.0), 0.48, Color(1.0, 0.22, 0.18), 1.35)
		"trap_zot":
			_add_floor_threshold_ring(holder, Color(0.92, 0.16, 0.88), Vector3(0.0, 0.024, 0.0), 0.50, 0.60)
			var zm := _make_unshaded_ring_mat(Color(1.0, 0.22, 0.60, 0.92))
			var zframe := Node3D.new()
			zframe.rotation_degrees = Vector3(0.0, 45.0, 0.0)
			holder.add_child(zframe)
			_add_stair_box(zframe, Vector3(0.68, 0.018, 0.062), Vector3(0.0, 0.022, -0.31), zm)
			_add_stair_box(zframe, Vector3(0.68, 0.018, 0.062), Vector3(0.0, 0.022, 0.31), zm)
			_add_stair_box(zframe, Vector3(0.062, 0.018, 0.68), Vector3(-0.31, 0.022, 0.0), zm)
			_add_stair_box(zframe, Vector3(0.062, 0.018, 0.68), Vector3(0.31, 0.022, 0.0), zm)
			_add_stair_box(zframe, Vector3(0.20, 0.032, 0.20), Vector3(0.0, 0.026, 0.0), _make_unshaded_ring_mat(Color(1.0, 0.42, 0.92, 0.96)))
			_add_halo_orb(holder, Vector3(0.0, 0.42, 0.0), 0.56, Color(0.98, 0.22, 0.92), 1.40)
		"trap_shadow":
			_add_floor_threshold_ring(holder, Color(0.42, 0.28, 0.78), Vector3(0.0, 0.022, 0.0), 0.42, 0.54)
			_add_halo_orb(holder, Vector3(0.0, 0.22, 0.0), 0.42, Color(0.36, 0.22, 0.68), 1.05)
		"trap_disp_off":
			_add_floor_threshold_ring(holder, Color(0.48, 0.50, 0.54, 0.52), Vector3(0.0, 0.018, 0.0), 0.40, 0.46)
		_:
			var trp := _spawn_glb("res://assets/pbr_kit/env/drain_grate.glb", Vector3(0.0, 0.015, 0.0), 0.0, Vector3(0.82, 0.82, 0.82), holder)
			_apply_env_materials(trp, null)
			if hs != "trap_plate":
				_add_floor_threshold_ring(holder, Color(0.94, 0.36, 0.22, 0.78), Vector3(0.0, 0.022, 0.0), 0.46, 0.54)
			else:
				_add_floor_threshold_ring(holder, Color(0.82, 0.78, 0.58, 0.72), Vector3(0.0, 0.022, 0.0), 0.38, 0.44)


func _get_cloud_mat(k: String, dmg: bool) -> StandardMaterial3D:
	var ck := "%s_%d" % [k, 1 if dmg else 0]
	if _mat_cloud_cache.has(ck):
		return _mat_cloud_cache[ck] as StandardMaterial3D
	var col := _cloud_theme_color(k)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if dmg and k in ["fire", "holy", "storm", "acid", "chaos", "mutagenic", "tloc"]:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(col.r, col.g, col.b, 0.58)
	else:
		mat.albedo_color = Color(col.r, col.g, col.b, 0.58 if dmg else 0.44)
	var tex: Texture2D = null
	if _mat_smoke_shared and _mat_smoke_shared.albedo_texture:
		tex = _mat_smoke_shared.albedo_texture
	elif _tex_vfx_orb:
		tex = _tex_vfx_orb
	if tex:
		mat.albedo_texture = tex
	_mat_cloud_cache[ck] = mat
	return mat


func _sync_cloud_prop(key: Vector2i, hc: Variant, vis: int) -> void:
	if typeof(hc) != TYPE_DICTIONARY or vis < 2:
		if _cloud_nodes.has(key):
			var old_c: Node3D = _cloud_nodes[key]["node"]
			if is_instance_valid(old_c):
				old_c.queue_free()
			_cloud_nodes.erase(key)
		return
	var hcd: Dictionary = hc as Dictionary
	var k := str(hcd.get("k", "smoke"))
	var dmg := bool(hcd.get("dmg", false))
	var zh := str(hcd.get("zh", "云雾"))
	var sig := "%s_%d_%s" % [k, 1 if dmg else 0, zh]
	if _cloud_nodes.has(key) and str(_cloud_nodes[key]["sig"]) == sig:
		return
	if _cloud_nodes.has(key):
		var old_c2: Node3D = _cloud_nodes[key]["node"]
		if is_instance_valid(old_c2):
			old_c2.queue_free()
		_cloud_nodes.erase(key)
	var holder := Node3D.new()
	holder.position = grid_to_world(key.x, key.y)
	_vfx_root.add_child(holder)
	var cmat := _get_cloud_mat(k, dmg)
	var col_base := _cloud_theme_color(k)
	var foot := MeshInstance3D.new()
	foot.mesh = _mesh_cloud_quad
	foot.material_override = _make_unshaded_ring_mat(Color(col_base.r, col_base.g, col_base.b, 0.18 if dmg else 0.10))
	foot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	foot.position = Vector3(0.0, 0.022, 0.0)
	foot.scale = Vector3(1.04, 1.04, 1.04)
	foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(foot)
	var puffs: Array[Node3D] = []
	var puff_offs: Array[Vector2] = [Vector2(-0.18, -0.14), Vector2(0.18, -0.06), Vector2(-0.04, 0.18)]
	for i in range(3):
		var mi := MeshInstance3D.new()
		mi.mesh = _mesh_cloud_quad
		mi.material_override = cmat
		mi.rotation_degrees = Vector3(-90.0, float(i) * 58.0, 0.0)
		var po: Vector2 = puff_offs[i]
		mi.position = Vector3(po.x, 0.14 + float(i) * 0.28, po.y)
		var sc := 1.75 - float(i) * 0.14
		mi.scale = Vector3(sc, sc, sc)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)
		puffs.append(mi)
	if dmg:
		var col := col_base
		for ang in [28.0, 118.0]:
			var vmi := MeshInstance3D.new()
			vmi.mesh = _mesh_cloud_quad
			vmi.material_override = cmat
			vmi.position = Vector3(0.0, 0.62, 0.0)
			vmi.rotation_degrees = Vector3(0.0, float(ang), 0.0)
			vmi.scale = Vector3(1.45, 1.05, 1.45)
			vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(vmi)
			puffs.append(vmi)
		var bmat: StandardMaterial3D
		if _mat_cloud_border_cache.has(k):
			bmat = _mat_cloud_border_cache[k] as StandardMaterial3D
		else:
			bmat = _make_unshaded_ring_mat(Color(col.r, col.g, col.b, 0.86))
			_mat_cloud_border_cache[k] = bmat
		_add_stair_box(holder, Vector3(1.66, 0.014, 0.055), Vector3(0.0, 0.028, -0.80), bmat)
		_add_stair_box(holder, Vector3(1.66, 0.014, 0.055), Vector3(0.0, 0.028, 0.80), bmat)
		_add_stair_box(holder, Vector3(0.055, 0.014, 1.56), Vector3(-0.80, 0.028, 0.0), bmat)
		_add_stair_box(holder, Vector3(0.055, 0.014, 1.56), Vector3(0.80, 0.028, 0.0), bmat)
	_cloud_nodes[key] = {
		"node": holder, "sig": sig, "k": k, "dmg": dmg, "zh": zh,
		"puffs": puffs, "phase": float(abs(key.x * 29 + key.y * 53) % 628) * 0.01,
	}


func _step_clouds(delta: float) -> void:
	if _cloud_nodes.is_empty():
		return
	for raw_k in _cloud_nodes.keys():
		var cd: Dictionary = _cloud_nodes[raw_k]
		var ph: float = float(cd["phase"]) + _time_s
		var puffs: Array = cd["puffs"] as Array
		for i in range(puffs.size()):
			var pn := puffs[i] as Node3D
			if not is_instance_valid(pn):
				continue
			if i < 3:
				pn.rotation.y += delta * (0.42 if (i & 1) == 0 else -0.34)
				pn.position.y = 0.14 + float(i) * 0.28 + 0.05 * sin(ph * 1.9 + float(i) * 1.7)
			else:
				pn.rotation.y += delta * (0.55 if i == 3 else -0.48)


func _sync_monster_tactical_fields(md: Dictionary, hm: Dictionary) -> void:
	md["threat"] = int(hm.get("threat", md.get("threat", 1)))
	md["uniq"] = bool(hm.get("uniq", md.get("uniq", false)))
	md["cast"] = bool(hm.get("cast", false))
	md["rng"] = bool(hm.get("rng", false))
	md["spd"] = int(hm.get("spd", 10))
	md["ac"] = int(hm.get("ac", 0))
	md["ev"] = int(hm.get("ev", 10))
	md["wl"] = int(hm.get("wl", 0))
	md["mhp"] = str(hm.get("mhp", ""))
	md["wpn"] = str(hm.get("wpn", ""))
	md["unus"] = bool(hm.get("unus", false))
	md["gear"] = str(hm.get("gear", ""))
	var st_arr: Array[String] = []
	var raw_st = hm.get("st", null)
	if typeof(raw_st) == TYPE_ARRAY:
		for s in (raw_st as Array):
			st_arr.append(str(s))
	md["st"] = st_arr
	if "net" in st_arr or md.has("binding"):_strike_paint.snare.sync(md)
	var new_sig := "%d:%d:"%[int(md.get("att",0)),int(bool(md.get("sleep",false)))]+",".join(st_arr)
	if new_sig != str(md.get("status_sig", "")) and not bool(md.get("is_plant", false)):
		md["status_sig"] = new_sig
		_apply_monster_status_tint(md)


func _pick_monster_ring_mat(md: Dictionary) -> StandardMaterial3D:
	var att := int(md.get("att", 0))
	if att >= 3:
		return _mat_top_ring_friendly
	if att >= 1:
		return _mat_top_ring_neutral if _mat_top_ring_neutral else _mat_top_ring_sleep
	if bool(md.get("sleep", false)):
		return _mat_top_ring_sleep
	var thr := int(md.get("threat", 1))
	match thr:
		0: return _mat_top_ring_trivial if _mat_top_ring_trivial else _mat_top_ring_hostile
		1: return _mat_top_ring_easy if _mat_top_ring_easy else _mat_top_ring_hostile
		2: return _mat_top_ring_tough if _mat_top_ring_tough else _mat_top_ring_hostile
		_: return _mat_top_ring_nasty if _mat_top_ring_nasty else _mat_top_ring_hostile


func _apply_monster_status_tint(md: Dictionary) -> void:
	var model_nd: Node = md.get("model", null)
	if model_nd == null or not is_instance_valid(model_nd):
		return
	var st: Array = md.get("st", []) as Array
	var tint: Color = md.get("base_tint", Color.WHITE) as Color
	var st_col := Color.BLACK
	var st_tint := 0.0
	var st_rim := 0.0
	var is_invis := ("invis" in st)
	if "berserk" in st:
		st_col = Color(1.0, 0.16, 0.12); st_tint = 0.22; st_rim = 0.56
	elif "mirror" in st:
		st_col = Color(0.92, 0.42, 1.0); st_tint = 0.20; st_rim = 0.46
	elif "haste" in st or "might" in st:
		st_col = Color(1.0, 0.80, 0.24); st_tint = 0.16; st_rim = 0.38
	elif "pois3" in st or "pois2" in st or "pois" in st:
		st_col = Color(0.24, 0.92, 0.28)
		st_tint = 0.24 if "pois3" in st else 0.16
		st_rim = 0.52 if "pois3" in st else 0.40
	elif "burn" in st:
		st_col = Color(1.0, 0.44, 0.10); st_tint = 0.20; st_rim = 0.45
	elif "conf" in st or "vex" in st:
		st_col = Color(0.96, 0.32, 0.88); st_tint = 0.16; st_rim = 0.36
	elif "para" in st or "petr" in st:
		st_col = Color(0.70, 0.74, 0.80); st_tint = 0.14; st_rim = 0.32
	elif "slow" in st:
		st_col = Color(0.32, 0.68, 1.0); st_tint = 0.14; st_rim = 0.34
	elif "corr" in st:
		st_col = Color(0.78, 0.96, 0.20); st_tint = 0.15; st_rim = 0.36
	elif "stab" in st:
		st_col = Color(0.28, 0.86, 0.76); st_tint = 0.10; st_rim = 0.24
	var hostile:=int(md.get("att",0))==0 and not is_invis and not bool(md.get("sleep",false))
	_apply_status_emit_recursive(model_nd, tint, st_col, st_tint, st_rim, is_invis, hostile)


func _apply_status_emit_recursive(node: Node, base_tint: Color, st_col: Color, st_tint: float, st_rim: float, is_invis: bool, hostile:bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_surface_override_material(s)
				if mat is ShaderMaterial:
					var shm := mat as ShaderMaterial
					if _char_vc_shader_opaque != null and _char_vc_shader_alpha != null:
						var want_sh: Shader = _char_vc_shader_alpha if is_invis else _char_vc_shader_opaque
						if shm.shader != want_sh:
							shm.shader = want_sh
					shm.set_shader_parameter("hostile",1. if hostile else .0)
					shm.set_shader_parameter("status_color", st_col)
					shm.set_shader_parameter("status_tint", st_tint)
					shm.set_shader_parameter("status_rim", st_rim)
				elif mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					sm.rim_enabled=hostile
					sm.rim=.374
					sm.rim_tint=.33
					if st_tint > 0.001:
						sm.emission_enabled = true
						sm.emission = st_col * (st_tint * 0.85)
					elif sm.albedo_texture != null:
						sm.emission_enabled = true
						sm.emission = Color(1.0, 0.78, 0.56) * base_tint * (0.12 if _is_mobile_perf else 0.08)
					else:
						sm.emission_enabled = false
					if is_invis:
						sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						sm.albedo_color.a = 0.40
					elif sm.albedo_color.a < 0.99:
						sm.albedo_color.a = 1.0
						sm.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	for ch in node.get_children():
		_apply_status_emit_recursive(ch, base_tint, st_col, st_tint, st_rim, is_invis, hostile)


func is_tile_hazardous(g: Vector2i) -> bool:
	if _cloud_nodes.has(g) and bool(_cloud_nodes[g].get("dmg", false)):
		return true
	var c: Dictionary = cells.get(g, {})
	var hf := str(c.get("hf", ""))
	if hf == "trap":
		var hs := str(c.get("hs", ""))
		return hs != "trap_disp_off" and hs != "trap_plate"
	if hf == "lava" and not hero_can_fly:
		return true
	if hf == "water_deep" and not (hero_can_swim or hero_can_fly):
		return true
	return false


func set_tactical_grid_mode(mode: int) -> void:
	tactical_grid_mode = mode % 3
	_tactical_grid_last_sig = ""


func _grid_add_square(im: ImmediateMesh, gx: int, gy: int, half_sz: float, y: float, col: Color) -> void:
	var cx := float(gx) * TILE
	var cz := float(gy) * TILE
	var p0 := Vector3(cx - half_sz, y, cz - half_sz)
	var p1 := Vector3(cx + half_sz, y, cz - half_sz)
	var p2 := Vector3(cx + half_sz, y, cz + half_sz)
	var p3 := Vector3(cx - half_sz, y, cz + half_sz)
	im.surface_set_color(col)
	im.surface_add_vertex(p0); im.surface_add_vertex(p1)
	im.surface_add_vertex(p1); im.surface_add_vertex(p2)
	im.surface_add_vertex(p2); im.surface_add_vertex(p3)
	im.surface_add_vertex(p3); im.surface_add_vertex(p0)


func _update_tactical_grid() -> void:
	if _tactical_grid_mi == null or _tactical_grid_mesh == null or not _hero_initialized:
		return
	var in_combat := _has_hostile_within_tiles(_dcss_grid, 7)
	var want_show := (tactical_grid_mode == 1) or (tactical_grid_mode == 0 and (is_top_down() or in_combat))
	if not want_show and preview_tile.x == -9999:
		if _tactical_grid_mi.visible:
			_tactical_grid_mi.visible = false
		return
	var next_g := preview_tile
	var rad := 6 if is_top_down() else 4
	var sig := "%d_%d_%d_%d_%d_%d" % [_dcss_grid.x, _dcss_grid.y, next_g.x, next_g.y, rad, _cloud_nodes.size()]
	_tactical_grid_mi.visible = true
	if sig == _tactical_grid_last_sig:
		return
	_tactical_grid_last_sig = sig
	_tactical_grid_mesh.clear_surfaces()
	_tactical_grid_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var half := TILE * 0.495
	for dy in range(-rad, rad + 1):
		for dx in range(-rad, rad + 1):
			var g := _dcss_grid + Vector2i(dx, dy)
			var c: Dictionary = cells.get(g, {})
			var hv := int(c.get("hv", 0))
			if hv < 1 or _is_wall_feat(str(c.get("hf", ""))):
				continue
			var d := sqrt(float(dx * dx + dy * dy))
			var fade := clampf(1.0 - d / float(rad + 1), 0.0, 1.0)
			if is_tile_hazardous(g):
				_grid_add_square(_tactical_grid_mesh, g.x, g.y, half * 0.94, 0.025, Color(1.0, 0.24, 0.18, 0.48 * fade + 0.12))
			elif hv >= 2:
				_grid_add_square(_tactical_grid_mesh, g.x, g.y, half, 0.016, Color(0.92, 0.84, 0.62, 0.18 * fade))
			else:
				_grid_add_square(_tactical_grid_mesh, g.x, g.y, half, 0.016, Color(0.54, 0.68, 0.88, 0.12 * fade))
	_grid_add_square(_tactical_grid_mesh, _dcss_grid.x, _dcss_grid.y, half * 0.96, 0.024, Color(1.0, 0.86, 0.34, 0.56))
	if next_g.x > -9000:
		var haz := is_tile_hazardous(next_g)
		_grid_add_square(_tactical_grid_mesh, next_g.x, next_g.y, half * 0.90, 0.030, Color(1.0, 0.20, 0.16, 0.88) if haz else Color(0.52, 0.94, 1.0, 0.52))
	_tactical_grid_mesh.surface_end()


func get_projected_landmarks(find_target:Variant=null) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _cam == null or not _hero_initialized:
		return out
	var fp_mode := is_first_person()
	var cam_pos := _cam.global_position
	var max_r := 7 if is_top_down() else 5
	for dy in range(-max_r, max_r + 1):
		for dx in range(-max_r, max_r + 1):
			var g := _dcss_grid + Vector2i(dx, dy)
			var c: Dictionary = cells.get(g, {})
			var hv := int(c.get("hv", 0))
			if hv < 1:
				continue
			var dt := maxi(abs(dx), abs(dy))
			var lbl := ""
			var col := Color(0.96, 0.88, 0.68)
			var danger := false
			var y_off := 0.95
			if hv >= 2 and _cloud_nodes.has(g) and bool(_cloud_nodes[g].get("dmg", false)) and dt <= 4:
				lbl = str(_cloud_nodes[g].get("zh", "危险云雾"))
				col = _cloud_theme_color(str(_cloud_nodes[g].get("k", "fire")))
				danger = true
				y_off = 0.68
			else:
				var hl := str(c.get("hl", ""))
				var hf := str(c.get("hf", ""))
				var hs := str(c.get("hs", ""))
				if current_branch == "D" and hf == "escape_up":
					if hv < 2:
						continue
					lbl = "地牢出口"
					col = Color("ffdf92")
					y_off = .33 if is_top_down() else 1.60
				elif hl != "":
					lbl = hl
					if hf == "trap":
						danger = hs != "trap_disp_off" and hs != "trap_plate"
						col = Color(1.0, 0.42, 0.36) if danger else Color(0.72, 0.76, 0.82)
						y_off = 0.42
					elif hf == "altar":
						col = _god_theme_color(hs)
						y_off = 1.28
					elif hf == "shop":
						col = _shop_theme_color(hs)
						y_off = 1.28
					elif hs == "door_runed" or hs == "door_sealed":
						col = Color(1.0, 0.76, 0.28)
						danger = true
						y_off = 1.56
					elif hf == "branch_down" or hf == "branch_up" or hf == "temple" or hf == "portal_down" or hf == "abyss":
						col = Color(0.56, 0.92, 1.0)
						y_off = 1.08
					else:
						y_off = 0.90
				elif hv >= 2 and typeof(c.get("hi", null)) == TYPE_DICTIONARY and dt <= 4:
					var hi: Dictionary = c["hi"] as Dictionary
					var cls := int(hi.get("c", -1))
					if cls == 10:
						lbl = "★ 佐特宝珠"
						col = Color(0.94, 0.56, 1.0)
						y_off = 0.82
					elif cls == 15:
						lbl = "★ 符文"
						col = Color(1.0, 0.86, 0.28)
						y_off = 0.76
					elif bool(hi.get("id",false)) and bool(hi.get("art", false)):
						lbl = "★ 神器"
						col = Color(1.0, 0.86, 0.28)
						y_off = 0.58
					elif find_target!=null and dt>0 and dt<=3 and cls in [0,1,2,6,9] and hf!="trap" and not _cloud_nodes.has(g):
						# Reuse the landmark pass. Never label the unseen contents of a pile.
						var rank:=dx*dx+dy*dy+(24 if cls==1 else 0)
						if rank<int(find_target.get("rank",99)) and get_live_monster_id_at_grid(g)==0:
							var here:=grid_to_world(g.x,g.y)+Vector3.UP*.18
							if not _cam.is_position_behind(here):
								var pin:=_cam.unproject_position(here)
								if get_viewport().get_visible_rect().grow(-48.).has_point(pin):
									find_target.grid=g
									find_target.rank=rank
									find_target.pin=pin
									find_target.item=hi
			if lbl == "" or (dt == 0 and not danger):
				continue
			var wp := grid_to_world(g.x, g.y) + Vector3(0.0, y_off, 0.0)
			if _cam.is_position_behind(wp):
				continue
			if fp_mode and dt > 1 and _is_world_point_wall_occluded(cam_pos, wp):
				continue
			out.append({"grid": g, "screen": _cam.unproject_position(wp), "label": lbl, "col": col, "danger": danger, "dist": dt})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["dist"]) < int(b["dist"]))
	if out.size() > 12:
		out.resize(12)
	return out


func count_awake_hostiles() -> Dictionary:
	var total := 0
	var top_thr := -1
	var top_name := ""
	var top_uniq := false
	var top_id := 0
	for raw_mid in _monsters.keys():
		var mid := int(raw_mid)
		if _dying_monsters.has(mid) or _missing_monsters.has(mid):
			continue
		var md: Dictionary = _monsters[mid]
		if bool(md["is_plant"]) or int(md.get("att", 0)) >= 1 or bool(md.get("sleep", false)):
			continue
		total += 1
		var thr := int(md.get("threat", 1))
		var uq := bool(md.get("uniq", false))
		var score := thr * 10 + (8 if uq else 0)
		var best_score := top_thr * 10 + (8 if top_uniq else 0)
		if score > best_score:
			top_thr = thr
			top_uniq = uq
			top_name = str(md["zh"])
			top_id = mid
	return {"total": total, "top_threat": top_thr, "top_name": top_name, "top_uniq": top_uniq, "top_id": top_id}
