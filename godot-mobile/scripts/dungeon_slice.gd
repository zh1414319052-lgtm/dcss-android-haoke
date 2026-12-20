extends Node3D
## Haoke Dungeon Crawl Stone Soup — Godot 4.7.2 True-3D Playable Vertical Slice
## Authentic PBR uneven 3D stone slab floor, real-time torch Shadow Maps,
## Skeleton3D continuous walking/attacking, hinged oak door, 3D ancient trees,
## and full Free 3D Orbit / Tilt / Zoom Camera (Mobile Touch + PC Mouse/Keyboard).

const TILE := 1.80
const CAM_PRESET_ISO := 0
const CAM_PRESET_TOPDOWN := 1
const CAM_PRESET_CLOSEUP := 2
const CAM_PRESET_REF := 3

const FONT_REGULAR_PATH := "res://assets/fonts/NotoSerifSC-SemiBold.ttf"
const FONT_BOLD_PATH := "res://assets/fonts/NotoSerifSC-Bold.ttf"

# Shared PBR textures applied cleanly across 3D slabs & gothic walls
var _mat_floor_pbr: StandardMaterial3D
var _mat_wall_pbr: StandardMaterial3D
var _mat_tree_pbr: StandardMaterial3D
var _mat_water_shader: ShaderMaterial

# Core scene actors
var _cam: Camera3D
var _world_env: WorldEnvironment
var _hero_root: Node3D
var _hero_anim: AnimationPlayer
var _hero_lantern: OmniLight3D
var _orc_root: Node3D
var _orc_anim: AnimationPlayer
var _viper_root: Node3D
var _door_pivot: Node3D
var _door_open := false
var _door_angle := 0.0
var _slash_mesh: MeshInstance3D
var _slash_mat: ShaderMaterial
var _slash_t := -1.0
var _move_marker: MeshInstance3D
var _move_marker_t := 0.0

# Flickering dynamic lights
var _torch_lights: Array[Dictionary] = []
var _fountain_light: OmniLight3D
var _time_s := 0.0

# Hero continuous 3D locomotion + simple walkable bounds
var _hero_pos := Vector3(-0.22, 0.0, 2.50)
var _hero_yaw := 0.25
var _hero_vel := Vector3.ZERO
var _click_target := Vector3.INF
var _cur_anim := ""
var _attack_timer := 0.0

# Walkable rectangular zones (Corridor, Main Chamber, NW Alcove, East Tree Courtyard!)
var _walk_zones: Array[Rect2] = [
	Rect2(-1.45, -0.35, 2.90, 5.20),   # Zone 1: South Hero Corridor (x in -1.45..1.45, z in -0.35..4.85)
	Rect2(-1.85, -4.95, 6.20, 4.95),   # Zone 2: Main Sapphire Fountain Chamber (x in -1.85..4.35, z in -4.95..0.0)
	Rect2(-5.70, -4.95, 4.10, 3.35),   # Zone 3: NW Prison Alcove (x in -5.70..-1.60, z in -4.95..-1.60)
	Rect2(4.15, -5.60, 7.60, 7.80),    # Zone 4: East Ancient Gnarled Tree Courtyard!
]
var _obstacles: Array[Vector3] = []  # (x, z, radius)

# Free 3D Orbit / Tilt / Zoom Camera State
var _cam_preset := CAM_PRESET_ISO
var _cam_yaw_deg := 33.7
var _cam_pitch_deg := 51.0
var _cam_dist := 10.6
var _goal_yaw_deg := 33.7
var _goal_pitch_deg := 51.0
var _goal_dist := 10.6
var _cam_focus := Vector3(-0.22, 0.55, 2.50)
var _cam_free_orbit := false

# Multi-touch / Mouse Input State
var _rmb_dragging := false
var _joy_touch_idx := -1
var _joy_vec := Vector2.ZERO
var _cam_touches: Dictionary = {}
var _prev_pinch_dist := 0.0
var _hud_size_tier := 1  # 0=小, 1=中, 2=大
var _joy_base: Control
var _joy_knob: Control
var _joy_center := Vector2.ZERO
var _joy_radius := 68.0
var _hud_layer: CanvasLayer
var _status_lbl: Label
var _preset_btns: Array[Button] = []

# CLI automated capture mode (-- --capture-slice <out_dir>)
var _cli_capture_dir := ""
var _cli_frame := 0


func _ready() -> void:
	_parse_cli_args()
	_build_shared_materials()
	_setup_environment_and_sun()
	_build_true_3d_dungeon()
	_spawn_characters_and_vfx()
	_setup_camera()
	_build_mobile_hud()
	_apply_cam_preset(CAM_PRESET_ISO, true)
	if _cli_capture_dir != "":
		_hud_layer.visible = false
		_apply_cam_preset(CAM_PRESET_REF, true)


func _parse_cli_args() -> void:
	if not OS.is_debug_build() or OS.has_feature("mobile"):return
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--capture-slice" and i + 1 < args.size():
			_cli_capture_dir = args[i + 1]


func _build_shared_materials() -> void:
	var fl_alb := load("res://assets/pbr_kit/textures/floor_pbr_albedo.png") as Texture2D
	var fl_nrm := load("res://assets/pbr_kit/textures/floor_pbr_normal.png") as Texture2D
	var fl_orm := load("res://assets/pbr_kit/textures/floor_pbr_orm.png") as Texture2D

	_mat_floor_pbr = StandardMaterial3D.new()
	_mat_floor_pbr.albedo_texture = fl_alb
	_mat_floor_pbr.albedo_color = Color(0.68, 0.66, 0.63)
	_mat_floor_pbr.normal_enabled = true
	_mat_floor_pbr.normal_texture = fl_nrm
	_mat_floor_pbr.normal_scale = 1.30
	_mat_floor_pbr.ao_enabled = true
	_mat_floor_pbr.ao_texture = fl_orm
	_mat_floor_pbr.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	_mat_floor_pbr.ao_light_affect = 0.68
	_mat_floor_pbr.roughness_texture = fl_orm
	_mat_floor_pbr.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_mat_floor_pbr.roughness = 0.98
	_mat_floor_pbr.metallic_texture = fl_orm
	_mat_floor_pbr.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	_mat_floor_pbr.metallic = 0.12
	_mat_floor_pbr.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_mat_floor_pbr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var wl_alb := load("res://assets/pbr_kit/textures/wall_pbr_albedo.png") as Texture2D
	var wl_nrm := load("res://assets/pbr_kit/textures/wall_pbr_normal.png") as Texture2D
	var wl_orm := load("res://assets/pbr_kit/textures/wall_pbr_orm.png") as Texture2D

	_mat_wall_pbr = StandardMaterial3D.new()
	_mat_wall_pbr.albedo_texture = wl_alb
	_mat_wall_pbr.albedo_color = Color(0.68, 0.66, 0.62)
	_mat_wall_pbr.normal_enabled = true
	_mat_wall_pbr.normal_texture = wl_nrm
	_mat_wall_pbr.normal_scale = 1.35
	_mat_wall_pbr.ao_enabled = true
	_mat_wall_pbr.ao_texture = wl_orm
	_mat_wall_pbr.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	_mat_wall_pbr.ao_light_affect = 0.70
	_mat_wall_pbr.roughness_texture = wl_orm
	_mat_wall_pbr.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	_mat_wall_pbr.roughness = 0.96
	_mat_wall_pbr.metallic = 0.04
	_mat_wall_pbr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var tr_alb := load("res://assets/pbr_kit/textures/tree_gnarled_albedo.png") as Texture2D
	_mat_tree_pbr = StandardMaterial3D.new()
	_mat_tree_pbr.albedo_texture = tr_alb
	_mat_tree_pbr.albedo_color = Color(0.92, 0.94, 0.88)
	_mat_tree_pbr.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_mat_tree_pbr.alpha_scissor_threshold = 0.42
	_mat_tree_pbr.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_tree_pbr.roughness = 0.82
	_mat_tree_pbr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_mat_water_shader = ShaderMaterial.new()
	_mat_water_shader.shader = load("res://shaders/sapphire_water.gdshader")


func _setup_environment_and_sun() -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)

	# Real dark-dungeon IBL Sky cubemap (for brushed steel armor, weapons & damp stone reflections!)
	# while keeping outside dungeon background pitch black (Luma=0) via BG_COLOR!
	var sky := Sky.new()
	var psky := ProceduralSkyMaterial.new()
	psky.sky_top_color = Color(0.24, 0.27, 0.34)
	psky.sky_horizon_color = Color(0.32, 0.28, 0.22)
	psky.ground_bottom_color = Color(0.08, 0.08, 0.09)
	psky.ground_horizon_color = Color(0.18, 0.17, 0.15)
	psky.sky_energy_multiplier = 0.78
	sky.sky_material = psky
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.54, 0.51, 0.47)
	env.ambient_light_energy = 0.515
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Filmic tone curve calibrated strictly to Blender V3.1 Cycles AgX (zero P95 glare, zero lifted black!)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.665
	env.tonemap_white = 2.8
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.50
	env.adjustment_contrast = 1.00
	env.glow_enabled = true
	env.glow_intensity = 0.14
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.35
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.0, 0.0, 0.0)
	env.fog_density = 0.008
	_world_env.environment = env
	add_child(_world_env)

	# Subtle cool dungeon moonlight casting soft architectural & tree shadows
	var sun := DirectionalLight3D.new()
	sun.name = "CoolMoonFill"
	sun.light_color = Color(0.84, 0.86, 0.90)
	sun.light_energy = 0.23
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 36.0
	sun.shadow_bias = 0.028
	sun.shadow_normal_bias = 1.1
	sun.shadow_blur = 2.2
	sun.rotation_degrees = Vector3(-52.0, -34.0, 0.0)
	add_child(sun)


func _spawn_glb(path: String, pos: Vector3, rot_y_deg: float = 0.0, scl: Vector3 = Vector3.ONE, parent: Node3D = self) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		push_warning("Missing GLB: " + path)
		return Node3D.new()
	var inst := scene.instantiate() as Node3D
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg
	inst.scale = scl
	parent.add_child(inst)
	return inst


func _apply_mesh_shadows_and_aniso(node: Node, override_stone_mat: Material = null, is_tree: bool = false, is_char: bool = false) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mesh := mi.mesh
		if mesh:
			for s in range(mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				var mname := mat.resource_name.to_lower() if mat else ""
				if override_stone_mat != null and (mname.contains("floor") or mname.contains("wall") or mname.contains("trim") or mname.contains("recess") or mname.contains("fountainstone")):
					mi.set_surface_override_material(s, override_stone_mat)
				elif mname.contains("sapphirewater"):
					mi.set_surface_override_material(s, _mat_water_shader)
				elif is_tree:
					mi.set_surface_override_material(s, _mat_tree_pbr)
				elif mat is BaseMaterial3D:
					var bm2 := mat.duplicate() as BaseMaterial3D
					bm2.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					if (mesh.surface_get_format(s) & Mesh.ARRAY_FORMAT_COLOR) != 0 and bm2.albedo_texture == null:
						bm2.vertex_color_use_as_albedo = true
					if is_char:
						# Keep brushed medieval steel bright and readable (avoid dark black metallic in GL Compat!)
						bm2.metallic = minf(bm2.metallic, 0.36)
						bm2.roughness = clampf(bm2.roughness, 0.34, 0.62)
						bm2.rim_enabled = true
						bm2.rim = 0.24
						bm2.rim_tint = 0.35
					if mname.contains("oak") or mname.contains("wood"):
						bm2.cull_mode = BaseMaterial3D.CULL_DISABLED
						bm2.albedo_color = bm2.albedo_color * Color(0.74, 0.68, 0.62)
					elif mname.contains("viper") or mname.contains("scale"):
						bm2.albedo_color = bm2.albedo_color * Color(0.52, 0.62, 0.52)
						bm2.roughness = maxf(bm2.roughness, 0.56)
					elif mname.contains("torchflame") or mname.contains("torchspark"):
						bm2.emission_energy_multiplier = minf(bm2.emission_energy_multiplier, 2.8)
					mi.set_surface_override_material(s, bm2)
	for ch in node.get_children():
		_apply_mesh_shadows_and_aniso(ch, override_stone_mat, is_tree, is_char)


func _add_wall_torch_light(world_pos: Vector3, energy: float = 1.62, range_m: float = 8.6, tint: Color = Color(1.0, 0.78, 0.56)) -> void:
	var omni := OmniLight3D.new()
	omni.light_color = tint
	omni.light_energy = energy * 0.42
	omni.omni_range = range_m
	omni.omni_attenuation = 1.22
	omni.shadow_enabled = true
	omni.shadow_bias = 0.055
	omni.shadow_normal_bias = 0.9
	omni.shadow_blur = 2.4
	omni.position = world_pos
	add_child(omni)
	_torch_lights.append({"light": omni, "base": energy, "phase": _torch_lights.size() * 1.9 + 0.4})

	# Real 3D GPU rising torch ember sparks!
	var gp := GPUParticles3D.new()
	gp.position = world_pos + Vector3(0.0, 0.12, 0.0)
	gp.amount = 14
	gp.lifetime = 1.35
	gp.randomness = 0.45
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 24.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.78
	pm.gravity = Vector3(0.0, 0.15, 0.0)
	pm.scale_min = 0.018
	pm.scale_max = 0.036
	pm.color = Color(1.0, 0.65, 0.18, 0.92)
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	var emat := StandardMaterial3D.new()
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	emat.albedo_color = Color(1.0, 0.78, 0.32, 0.95)
	qm.material = emat
	gp.draw_pass_1 = qm
	add_child(gp)


func _build_true_3d_dungeon() -> void:
	var env_root := Node3D.new()
	env_root.name = "DungeonEnvironment"
	add_child(env_root)

	# 1. TRUE 3D SCULPTED UNEVEN FLAGSTONE FLOOR (2x2 tile = 3.60m modules!)
	# Covers Corridor + Main Chamber + NW Alcove + East Ancient Tree Courtyard!
	var floor_centers: Array[Vector2] = [
		Vector2(0.0, 3.6), Vector2(0.0, 0.0), Vector2(0.0, -3.6),
		Vector2(-3.6, -3.6), Vector2(3.6, -3.6), Vector2(3.6, 0.0),
		Vector2(7.2, -3.6), Vector2(7.2, 0.0), Vector2(10.8, -3.6), Vector2(10.8, 0.0),
	]
	for fc in floor_centers:
		var fl := _spawn_glb("res://assets/pbr_kit/env/floor_3d_slab_2x2.glb", Vector3(fc.x, 0.0, fc.y), 0.0, Vector3.ONE, env_root)
		_apply_mesh_shadows_and_aniso(fl, _mat_floor_pbr)

	# Pitch-black outer void apron underneath far outside dungeon walls (0.0m leaks prevented)
	var void_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(70.0, 70.0)
	var vmat := StandardMaterial3D.new()
	vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vmat.albedo_color = Color(0.0, 0.0, 0.0)
	pm.material = vmat
	void_mesh.mesh = pm
	void_mesh.position = Vector3(2.0, -0.09, -1.0)
	env_root.add_child(void_mesh)

	# 2. MODULAR 3D GOTHIC ARCHED WALLS (EXACT 1:1 BLENDER V3.1 LAYOUT + EAST TREE COURTYARD!)
	# Reminder: wall_gothic_*.glb sits along tile North side (local z=+0.68) facing South (+Z) at rot_y=0!
	# Let's place walls cleanly along every corridor & room edge:
	var place_wall := func(glb_name: String, gx: float, gz: float, rot_y: float):
		var w := _spawn_glb("res://assets/pbr_kit/env/" + glb_name, Vector3(gx, 0.0, gz), rot_y, Vector3.ONE, env_root)
		_apply_mesh_shadows_and_aniso(w, _mat_wall_pbr)

	# --- Zone 1: South Hero Corridor (West full arched walls facing East +X -> rot_y = +90; East low cutaway -> rot_y = -90) ---
	place_wall.call("wall_gothic_torch.glb", -2.38, 3.60, 90.0)
	_add_wall_torch_light(Vector3(-1.12, 1.92, 3.00), 3.8, 8.2, Color(1.0, 0.66, 0.36))
	place_wall.call("wall_gothic_blind.glb", -2.38, 1.80, 90.0)
	place_wall.call("wall_gothic_low_cut.glb", 2.38, 3.60, -90.0)
	place_wall.call("wall_gothic_low_cut.glb", 2.38, 1.80, -90.0)

	# Divider between Corridor & Main Chamber: Pure Hollow Open Gothic Archway + Hinged Swinging Oak Door!
	place_wall.call("wall_open_archway.glb", 0.0, -0.20, 0.0)
	_door_pivot = Node3D.new()
	_door_pivot.name = "HingedOakDoorPivot"
	_door_pivot.position = Vector3(-0.66, 0.0, -0.20)  # Flush inside the hollow gothic archway jamb!
	env_root.add_child(_door_pivot)
	var dleaf := _spawn_glb("res://assets/pbr_kit/env/door_oak_leaf.glb", Vector3.ZERO, 0.0, Vector3.ONE, _door_pivot)
	_apply_mesh_shadows_and_aniso(dleaf)

	# --- Zone 2: Main Gothic Fountain Chamber (North full 3-bay walls facing South +Z -> rot_y = 0) ---
	place_wall.call("wall_gothic_torch.glb", -1.20, -5.88, 0.0)
	_add_wall_torch_light(Vector3(-1.80, 1.92, -4.62), 1.30, 7.6, Color(0.96, 0.88, 0.80))
	place_wall.call("wall_gothic_grate.glb", 0.60, -5.88, 0.0)
	place_wall.call("wall_gothic_torch.glb", 2.40, -5.88, 0.0)
	_add_wall_torch_light(Vector3(1.80, 1.92, -4.62), 1.22, 7.4, Color(0.96, 0.88, 0.80))
	place_wall.call("wall_gothic_blind.glb", 4.20, -5.88, 0.0)

	# South foreground low cutaway curb along Chamber -> 0% obstruction!
	place_wall.call("wall_gothic_low_cut.glb", 2.20, 0.72, 180.0)
	place_wall.call("wall_gothic_low_cut.glb", 4.00, 0.72, 180.0)

	# West divider between Chamber & NW Prison Alcove (open gothic archway + torch wall)
	place_wall.call("wall_gothic_torch.glb", -2.80, -1.20, 90.0)
	_add_wall_torch_light(Vector3(-1.55, 1.92, -1.80), 1.95, 8.0, Color(1.0, 0.68, 0.38))
	place_wall.call("wall_open_archway.glb", -2.80, -3.00, 90.0)
	place_wall.call("wall_gothic_blind.glb", -2.80, -4.80, 90.0)

	# --- Zone 3: NW Prison Alcove (North walls + Portcullis + Sunken Drain Grate) ---
	place_wall.call("wall_gothic_torch.glb", -3.90, -5.88, 0.0)
	_add_wall_torch_light(Vector3(-4.45, 1.92, -4.62), 2.9, 7.8, Color(0.95, 0.89, 0.82))
	place_wall.call("wall_gothic_blind.glb", -5.70, -5.88, 0.0)
	place_wall.call("wall_gothic_low_cut.glb", -4.20, -0.78, 180.0)
	var port := _spawn_glb("res://assets/pbr_kit/env/portcullis_grate.glb", Vector3(-5.95, 0.0, -3.10), 90.0, Vector3.ONE, env_root)
	_apply_mesh_shadows_and_aniso(port)
	var drain := _spawn_glb("res://assets/pbr_kit/env/drain_grate.glb", Vector3(-4.15, 0.01, -3.10), 0.0, Vector3.ONE, env_root)
	_apply_mesh_shadows_and_aniso(drain)

	# --- Zone 4: Connected East Ancient Gnarled Tree Courtyard! ---
	# Open gothic archway leading from Main Chamber directly into the Ancient Tree Courtyard!
	place_wall.call("wall_open_archway.glb", 4.45, -2.50, -90.0)
	place_wall.call("wall_gothic_torch.glb", 6.50, -5.88, 0.0)
	_add_wall_torch_light(Vector3(5.90, 1.92, -4.62), 2.6, 7.8)
	place_wall.call("wall_gothic_blind.glb", 8.30, -5.88, 0.0)
	place_wall.call("wall_gothic_torch.glb", 10.10, -5.88, 0.0)
	_add_wall_torch_light(Vector3(9.50, 1.92, -4.62), 2.5, 7.6)

	# 3. HERO PROPS: HOLLOW SAPPHIRE FOUNTAIN, GOLD HOARD, STAIRS, POTION, BONES & 6 ANCIENT 3D TREES!
	var fnt := _spawn_glb("res://assets/pbr_kit/env/fountain_sapphire.glb", Vector3(2.85, 0.0, -2.75), 0.0, Vector3(0.96, 0.96, 0.96), env_root)
	_apply_mesh_shadows_and_aniso(fnt, _mat_wall_pbr)
	_obstacles.append(Vector3(2.85, -2.75, 1.05))

	_fountain_light = OmniLight3D.new()
	_fountain_light.light_color = Color(0.58, 0.78, 0.96)
	_fountain_light.light_energy = 0.68
	_fountain_light.omni_range = 6.2
	_fountain_light.omni_attenuation = 1.25
	_fountain_light.shadow_enabled = true
	_fountain_light.shadow_bias = 0.06
	_fountain_light.shadow_blur = 2.4
	_fountain_light.position = Vector3(2.85, 1.15, -2.75)
	add_child(_fountain_light)

	var hoard := _spawn_glb("res://assets/pbr_kit/env/gold_hoard.glb", Vector3(2.75, 0.01, -0.75), 18.0, Vector3.ONE, env_root)
	_apply_mesh_shadows_and_aniso(hoard)

	var bones1 := _spawn_glb("res://assets/pbr_kit/env/bones_rubble.glb", Vector3(-0.95, 0.01, 1.65), 35.0, Vector3(0.85, 0.85, 0.85), env_root)
	_apply_mesh_shadows_and_aniso(bones1)
	var bones2 := _spawn_glb("res://assets/pbr_kit/env/bones_rubble.glb", Vector3(-3.65, 0.01, -3.70), 120.0, Vector3(0.80, 0.80, 0.80), env_root)
	_apply_mesh_shadows_and_aniso(bones2)

	var stairs := _spawn_glb("res://assets/pbr_kit/env/stairs_stone.glb", Vector3(7.65, 0.0, -1.65), 0.0, Vector3(0.90, 0.90, 0.90), env_root)
	_apply_mesh_shadows_and_aniso(stairs, _mat_wall_pbr)

	var pot := _spawn_glb("res://assets/pbr_kit/env/potion_emerald.glb", Vector3(6.05, 0.02, -2.25), 25.0, Vector3(0.55, 0.55, 0.55), env_root)
	_apply_mesh_shadows_and_aniso(pot)

	# 6 Real 3D Ancient Gnarled Dungeon Trees casting REAL dappled shadows across the courtyard floor!
	var tree_spots: Array[Array] = [
		[Vector3(6.2, 0.0, -4.1), 15.0, 0.96],
		[Vector3(8.5, 0.0, -4.3), 125.0, 1.04],
		[Vector3(10.6, 0.0, -3.2), 210.0, 0.92],
		[Vector3(10.2, 0.0, -0.4), 60.0, 1.00],
		[Vector3(6.4, 0.0, 0.8), 285.0, 0.95],
		[Vector3(8.7, 0.0, 1.2), 165.0, 1.02],
	]
	for ts in tree_spots:
		var tpos: Vector3 = ts[0]
		var trot: float = ts[1]
		var tsc: float = ts[2]
		var tr := _spawn_glb("res://assets/pbr_kit/env/tree_gnarled_3d.glb", tpos, trot, Vector3(tsc, tsc, tsc), env_root)
		_apply_mesh_shadows_and_aniso(tr, null, true)
		_obstacles.append(Vector3(tpos.x, tpos.z, 0.52))


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var found := _find_anim_player(ch)
		if found != null:
			return found
	return null


func _pick_anim_name(ap: AnimationPlayer, keywords: Array[String]) -> String:
	if ap == null:
		return ""
	var all_names := ap.get_animation_list()
	for kw in keywords:
		for nm in all_names:
			if nm.to_lower().contains(kw):
				return nm
	return all_names[0] if all_names.size() > 0 else ""


func _spawn_characters_and_vfx() -> void:
	# 1. Playable Hero: Rigged 3D Dwarf Knight (full Skeleton3D + Idle/Walk/Slash!)
	_hero_root = Node3D.new()
	_hero_root.name = "HeroDwarfKnight"
	_hero_root.position = _hero_pos
	_hero_root.rotation.y = _hero_yaw
	add_child(_hero_root)

	var h_model := _spawn_glb("res://assets/pbr_kit/chars/hero_dwarf_knight.glb", Vector3.ZERO, 0.0, Vector3.ONE, _hero_root)
	_apply_mesh_shadows_and_aniso(h_model, null, false, true)
	_hero_anim = _find_anim_player(h_model)
	_play_hero_anim("idle")

	# Real Shadow-Casting Hero Warm Lantern carried at chest height -> casts moving shadows everywhere!
	_hero_lantern = OmniLight3D.new()
	_hero_lantern.light_color = Color(1.0, 0.82, 0.62)
	_hero_lantern.light_energy = 0.48
	_hero_lantern.omni_range = 6.0
	_hero_lantern.omni_attenuation = 1.32
	_hero_lantern.shadow_enabled = true
	_hero_lantern.shadow_bias = 0.06
	_hero_lantern.shadow_blur = 2.4
	_hero_lantern.position = Vector3(0.0, 1.45, 0.25)
	_hero_root.add_child(_hero_lantern)

	# 3D Additive Glowing Melee Slash Arc Mesh attached to hero!
	_slash_mesh = MeshInstance3D.new()
	var sm := PlaneMesh.new()
	sm.size = Vector2(2.1, 0.85)
	_slash_mat = ShaderMaterial.new()
	_slash_mat.shader = load("res://shaders/slash_arc.gdshader")
	sm.material = _slash_mat
	_slash_mesh.mesh = sm
	_slash_mesh.position = Vector3(0.0, 0.92, 0.95)
	_slash_mesh.rotation_degrees = Vector3(12.0, 0.0, -14.0)
	_slash_mesh.visible = false
	_hero_root.add_child(_slash_mesh)

	# Subtle Ground Click-Destination Ring (ONLY shown briefly when tapping floor — ZERO permanent cartoon circle!)
	_move_marker = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.34
	rm.outer_radius = 0.42
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.96, 0.78, 0.32, 0.72)
	rm.material = rmat
	_move_marker.mesh = rm
	_move_marker.scale = Vector3(1.0, 0.25, 1.0)
	_move_marker.visible = false
	add_child(_move_marker)

	# 2. Rigged 3D Orc Brute standing guard in Main Chamber (matches Blender V3.1!)
	_orc_root = _spawn_glb("res://assets/pbr_kit/chars/mon_orc_brute.glb", Vector3(0.15, 0.0, -2.25), -25.0, Vector3.ONE, self)
	_apply_mesh_shadows_and_aniso(_orc_root, null, false, true)
	_orc_anim = _find_anim_player(_orc_root)
	if _orc_anim:
		var oidle := _pick_anim_name(_orc_anim, ["idle"])
		if oidle != "":
			var a := _orc_anim.get_animation(oidle)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR
			_orc_anim.play(oidle)
	_obstacles.append(Vector3(0.15, -2.25, 0.55))

	# 3. Sculpted Coiled Emerald Viper guarding the Gold Hoard (matches Blender V3.1!)
	_viper_root = _spawn_glb("res://assets/pbr_kit/chars/mon_emerald_viper.glb", Vector3(1.65, 0.0, -1.35), 25.0, Vector3.ONE, self)
	_apply_mesh_shadows_and_aniso(_viper_root)
	_obstacles.append(Vector3(1.65, -1.35, 0.62))


func _play_hero_anim(kind: String) -> void:
	if _hero_anim == null or _cur_anim == kind:
		return
	var target := ""
	if kind == "walk":
		target = _pick_anim_name(_hero_anim, ["walk", "run"])
	elif kind == "attack":
		target = _pick_anim_name(_hero_anim, ["slash", "sword", "attack"])
	else:
		target = _pick_anim_name(_hero_anim, ["idle"])
	if target == "":
		return
	var anim := _hero_anim.get_animation(target)
	if anim:
		anim.loop_mode = Animation.LOOP_NONE if kind == "attack" else Animation.LOOP_LINEAR
	_hero_anim.play(target, 0.16, 1.35 if kind == "walk" else 1.15)
	_cur_anim = kind


func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 41.1
	_cam.near = 0.25
	_cam.far = 95.0
	add_child(_cam)
	_cam.make_current()


func _apply_cam_preset(preset: int, instant: bool = false) -> void:
	_cam_preset = preset
	_cam_free_orbit = false
	match preset:
		CAM_PRESET_ISO:
			_goal_yaw_deg = 33.7
			_goal_pitch_deg = 51.0
			_goal_dist = 12.2
		CAM_PRESET_TOPDOWN:
			_goal_yaw_deg = 0.0
			_goal_pitch_deg = 84.0
			_goal_dist = 13.8
		CAM_PRESET_CLOSEUP:
			_goal_yaw_deg = 38.0
			_goal_pitch_deg = 31.0
			_goal_dist = 5.4
		CAM_PRESET_REF:
			# Exact 1:1 Blender V3.1 style_a_blender_topdown_preview.png camera (calibrated framing for 16:9 & 18:9 phones)
			_goal_yaw_deg = 33.7
			_goal_pitch_deg = 51.1
			_goal_dist = 15.8
			_cam_focus = Vector3(0.62, 0.45, -0.14)
	if instant:
		_cam_yaw_deg = _goal_yaw_deg
		_cam_pitch_deg = _goal_pitch_deg
		_cam_dist = _goal_dist
		if preset != CAM_PRESET_REF:
			_cam_focus = _hero_pos + Vector3(0.0, 0.55, 0.0)
		_update_camera_transform(1.0)
	_refresh_preset_styles()


func _update_camera_transform(alpha: float) -> void:
	_cam_yaw_deg = lerpf(_cam_yaw_deg, _goal_yaw_deg, alpha)
	_cam_pitch_deg = lerpf(_cam_pitch_deg, _goal_pitch_deg, alpha)
	_cam_dist = lerpf(_cam_dist, _goal_dist, alpha)
	if _cam_preset != CAM_PRESET_REF:
		var target_focus := _hero_pos + Vector3(0.0, 0.55, 0.0)
		_cam_focus = _cam_focus.lerp(target_focus, alpha)
	var pitch := deg_to_rad(_cam_pitch_deg)
	var yaw := deg_to_rad(_cam_yaw_deg)
	var horiz := cos(pitch) * _cam_dist
	var offset := Vector3(sin(yaw) * horiz, sin(pitch) * _cam_dist, cos(yaw) * horiz)
	_cam.position = _cam_focus + offset
	_cam.look_at(_cam_focus, Vector3.UP)


func _is_walkable(p: Vector3) -> bool:
	var pt := Vector2(p.x, p.z)
	var in_any := false
	for r in _walk_zones:
		if r.has_point(pt):
			in_any = true
			break
	if not in_any:
		return false
	for obs in _obstacles:
		if Vector2(p.x - obs.x, p.z - obs.y).length() < obs.z + 0.34:
			return false
	return true


func _trigger_attack() -> void:
	if _attack_timer > 0.05:
		return
	_attack_timer = 0.52
	_slash_t = 0.0
	_slash_mesh.visible = true
	_play_hero_anim("attack")


func _toggle_door() -> void:
	_door_open = not _door_open


func _teleport_to_courtyard() -> void:
	_hero_pos = Vector3(7.4, 0.0, -2.8)
	_hero_root.position = _hero_pos
	_click_target = Vector3.INF
	_apply_cam_preset(CAM_PRESET_ISO, false)
	if _status_lbl:
		_status_lbl.text = "古树庭院 · 真3D古树投影与凹凸石板"


func _process(delta: float) -> void:
	_time_s += delta

	# Automated headless/windowed vertical-slice screenshot sequence for compare_scene_fidelity.py!
	if _cli_capture_dir != "":
		_run_cli_capture()

	# 1. Flicker all dynamic shadow-casting wall torches & sapphire fountain!
	for tl in _torch_lights:
		var omni: OmniLight3D = tl["light"]
		var base_e: float = tl["base"]
		var ph: float = tl["phase"]
		var fl := 1.0 + 0.075 * sin(_time_s * 8.6 + ph) + 0.045 * cos(_time_s * 17.2 + ph * 1.4)
		omni.light_energy = base_e * fl
	if _fountain_light:
		_fountain_light.light_energy = 0.78 * (1.0 + 0.05 * sin(_time_s * 3.1))
	if _hero_lantern:
		_hero_lantern.light_energy = 0.48 * (1.0 + 0.04 * sin(_time_s * 6.2))
	if _viper_root:
		_viper_root.scale.y = 1.0 + 0.03 * sin(_time_s * 2.8)

	# 2. Smooth 3D hinged oak door swing (swings cleanly inward +98 deg into chamber!)
	var dist_door := Vector2(_hero_pos.x - 0.0, _hero_pos.z - (-0.20)).length()
	var want_open := _door_open or (dist_door < 1.95)
	var goal_ang := 98.0 if want_open else 0.0
	_door_angle = lerpf(_door_angle, goal_ang, 1.0 - exp(-7.5 * delta))
	if _door_pivot:
		_door_pivot.rotation_degrees.y = _door_angle

	# 3. Melee 3D Slash Arc VFX
	if _slash_t >= 0.0:
		_slash_t += delta * 2.8
		if _slash_t >= 1.0:
			_slash_t = -1.0
			_slash_mesh.visible = false
		else:
			_slash_mat.set_shader_parameter("progress", _slash_t)

	# 4. Continuous 60 FPS Hero 3D Movement (Keyboard WASD/Arrows + Mobile Joystick + Click-to-Walk!)
	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		inp.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		inp.y += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		inp.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		inp.x += 1.0
	if _joy_vec.length() > 0.10:
		inp = _joy_vec

	var move_world := Vector3.ZERO
	if inp.length() > 0.08:
		_click_target = Vector3.INF
		var cam_fwd := -_cam.global_transform.basis.z
		cam_fwd.y = 0.0
		cam_fwd = cam_fwd.normalized() if cam_fwd.length() > 0.01 else Vector3(0, 0, -1)
		var cam_right := _cam.global_transform.basis.x
		cam_right.y = 0.0
		cam_right = cam_right.normalized() if cam_right.length() > 0.01 else Vector3(1, 0, 0)
		move_world = (cam_right * inp.x - cam_fwd * inp.y).normalized() * minf(1.0, inp.length())
	elif _click_target != Vector3.INF:
		var to_t := _click_target - _hero_pos
		to_t.y = 0.0
		if to_t.length() > 0.14:
			move_world = to_t.normalized()
		else:
			_click_target = Vector3.INF

	if _attack_timer > 0.0:
		_attack_timer = maxf(0.0, _attack_timer - delta)
		move_world *= 0.25

	var max_speed := 3.6
	var goal_vel := move_world * max_speed
	_hero_vel = _hero_vel.lerp(goal_vel, 1.0 - exp(-12.0 * delta))

	if _hero_vel.length() > 0.08:
		var cand := _hero_pos + _hero_vel * delta
		if _is_walkable(cand):
			_hero_pos = cand
		else:
			var cx := Vector3(cand.x, 0.0, _hero_pos.z)
			var cz := Vector3(_hero_pos.x, 0.0, cand.z)
			if _is_walkable(cx):
				_hero_pos = cx
			elif _is_walkable(cz):
				_hero_pos = cz
		var target_yaw := atan2(_hero_vel.x, _hero_vel.z)
		_hero_yaw = lerp_angle(_hero_yaw, target_yaw, 1.0 - exp(-14.0 * delta))
		if _attack_timer <= 0.0:
			_play_hero_anim("walk")
	else:
		if _attack_timer <= 0.0:
			_play_hero_anim("idle")

	_hero_root.position = _hero_pos
	_hero_root.rotation.y = _hero_yaw

	# Fade click-destination ring cleanly
	if _move_marker_t > 0.0:
		_move_marker_t = maxf(0.0, _move_marker_t - delta * 1.4)
		_move_marker.visible = _move_marker_t > 0.02
		var sc := 0.85 + (1.0 - _move_marker_t) * 0.45
		_move_marker.scale = Vector3(sc, 0.25, sc)

	# 5. Smooth Camera Follow & Orbit/Zoom Interpolation
	_update_camera_transform(1.0 - exp(-10.0 * delta))


func _run_cli_capture() -> void:
	_cli_frame += 1
	var dir := _cli_capture_dir
	if _cli_frame == 12:
		get_viewport().get_texture().get_image().save_png(dir.path_join("godot_ref_cam.png"))
		# Move to completely unobstructed heroic position inside Main Chamber!
		_hero_pos = Vector3(1.15, 0.0, -2.55)
		_hero_yaw = -0.85
		_hero_root.position = _hero_pos
		_hero_root.rotation.y = _hero_yaw
		_door_open = true
		_door_angle = 98.0
		_door_pivot.rotation_degrees.y = 98.0
		_play_hero_anim("walk")
		_apply_cam_preset(CAM_PRESET_ISO, true)
	elif _cli_frame == 24:
		get_viewport().get_texture().get_image().save_png(dir.path_join("godot_gameplay_iso.png"))
		# Low-angle 31 deg close-up proving real 3D uneven stone slabs, normal maps & directional shadows!
		_apply_cam_preset(CAM_PRESET_CLOSEUP, true)
	elif _cli_frame == 36:
		get_viewport().get_texture().get_image().save_png(dir.path_join("godot_gameplay_closeup.png"))
		# Ancient Tree Courtyard shot proving real 3D trees casting dappled shadows on uneven 3D stone!
		_hero_pos = Vector3(6.85, 0.0, -2.75)
		_hero_yaw = -0.55
		_hero_root.position = _hero_pos
		_hero_root.rotation.y = _hero_yaw
		_apply_cam_preset(CAM_PRESET_ISO, true)
	elif _cli_frame == 48:
		get_viewport().get_texture().get_image().save_png(dir.path_join("godot_gameplay_courtyard.png"))
		# Straight vertical top-down view
		_apply_cam_preset(CAM_PRESET_TOPDOWN, true)
	elif _cli_frame == 60:
		get_viewport().get_texture().get_image().save_png(dir.path_join("godot_gameplay_topdown.png"))
		get_tree().quit(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_SPACE:
			_trigger_attack()
		elif event.keycode == KEY_E:
			_toggle_door()
		elif event.keycode == KEY_F6:
			_apply_cam_preset((_cam_preset + 1) % 4)
		elif event.keycode == KEY_T or event.keycode == KEY_5:
			_teleport_to_courtyard()
		elif event.keycode == KEY_1:
			_hero_pos = Vector3(1.15, 0.0, -2.55)
			_hero_yaw = -0.85
			_hero_root.position = _hero_pos
			_hero_root.rotation.y = _hero_yaw
			_door_open = true
			if _status_lbl:
				_status_lbl.text = "地牢爬行石汤 · 手机端真3D（左摇杆行走 · 滑屏自由旋转）"
			_apply_cam_preset(CAM_PRESET_ISO, true)
		elif event.keycode == KEY_2:
			_apply_cam_preset(CAM_PRESET_TOPDOWN, true)
		elif event.keycode == KEY_3:
			_apply_cam_preset(CAM_PRESET_CLOSEUP, true)
		elif event.keycode == KEY_4:
			_hero_pos = Vector3(-0.22, 0.0, 2.50)
			_hero_yaw = 0.25
			_hero_root.position = _hero_pos
			_hero_root.rotation.y = _hero_yaw
			_door_open = false
			_apply_cam_preset(CAM_PRESET_REF, true)
		elif event.keycode == KEY_H:
			_hud_layer.visible = not _hud_layer.visible

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_dragging = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_goal_dist = clampf(_goal_dist - 0.9, 4.2, 21.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_goal_dist = clampf(_goal_dist + 0.9, 4.2, 21.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_raycast_click_move(mb.position)

	elif event is InputEventMouseMotion and _rmb_dragging:
		var mm := event as InputEventMouseMotion
		_cam_free_orbit = true
		if _cam_preset == CAM_PRESET_REF:
			_cam_preset = CAM_PRESET_ISO
		_goal_yaw_deg -= mm.relative.x * 0.35
		_goal_pitch_deg = clampf(_goal_pitch_deg + mm.relative.y * 0.28, 22.0, 86.0)

	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _joy_touch_idx == -1 and _is_inside_joy_zone(st.position):
				_joy_touch_idx = st.index
				_update_joy_knob(st.position)
			else:
				_cam_touches[st.index] = st.position
				if _cam_touches.size() == 2:
					var pts := _cam_touches.values()
					_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			if st.index == _joy_touch_idx:
				_joy_touch_idx = -1
				_joy_vec = Vector2.ZERO
				_reset_joy_knob()
			else:
				if _cam_touches.has(st.index):
					_cam_touches.erase(st.index)
				_prev_pinch_dist = 0.0

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_touch_idx:
			_update_joy_knob(sd.position)
		elif _cam_touches.has(sd.index):
			_cam_touches[sd.index] = sd.position
			if _cam_touches.size() == 1:
				# Single right-side drag orbits & tilts 3D camera freely!
				if _cam_preset == CAM_PRESET_REF:
					_cam_preset = CAM_PRESET_ISO
				_goal_yaw_deg -= sd.relative.x * 0.28
				_goal_pitch_deg = clampf(_goal_pitch_deg + sd.relative.y * 0.22, 22.0, 86.0)
			elif _cam_touches.size() == 2:
				var pts := _cam_touches.values()
				var d := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				if _prev_pinch_dist > 10.0:
					_goal_dist = clampf(_goal_dist - (d - _prev_pinch_dist) * 0.025, 4.2, 21.0)
				_prev_pinch_dist = d


func _raycast_click_move(screen_pos: Vector2) -> void:
	if _cam == null:
		return
	var orig := _cam.project_ray_origin(screen_pos)
	var dir := _cam.project_ray_normal(screen_pos)
	if absf(dir.y) < 0.001:
		return
	var t := -orig.y / dir.y
	if t <= 0.0 or t > 60.0:
		return
	var hit := orig + dir * t
	hit.y = 0.0
	if _is_walkable(hit):
		_click_target = hit
		_move_marker.position = Vector3(hit.x, 0.03, hit.z)
		_move_marker_t = 1.0
		_move_marker.visible = true


# =====================================================================
# RESPONSIVE DARK-GOLD MOBILE + DESKTOP HUD (COMMERCIAL-SAFE NOTO SERIF SC)
# =====================================================================
func _make_pill_style(active: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.76, 0.56, 0.20, 0.90) if active else Color(0.06, 0.08, 0.13, 0.80)
	sb.border_color = Color(0.96, 0.82, 0.48, 0.95) if active else Color(0.62, 0.52, 0.34, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _refresh_preset_styles() -> void:
	for i in range(_preset_btns.size()):
		var act := (i == _cam_preset)
		_preset_btns[i].add_theme_stylebox_override("normal", _make_pill_style(act))
		_preset_btns[i].add_theme_stylebox_override("hover", _make_pill_style(act))
		_preset_btns[i].add_theme_stylebox_override("pressed", _make_pill_style(true))
		_preset_btns[i].add_theme_color_override("font_color", Color(0.08, 0.06, 0.03) if act else Color(0.95, 0.91, 0.82))


func _build_mobile_hud() -> void:
	_hud_layer = CanvasLayer.new()
	add_child(_hud_layer)

	var font_reg := load(FONT_REGULAR_PATH) as Font
	var font_bold := load(FONT_BOLD_PATH) as Font

	# Top compact status + camera mode pills (safe area margin top=54px for notches)
	var top_vbox := VBoxContainer.new()
	top_vbox.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_vbox.offset_left = 24
	top_vbox.offset_right = -24
	top_vbox.offset_top = 56
	top_vbox.add_theme_constant_override("separation", 10)
	_hud_layer.add_child(top_vbox)

	var title_bar := PanelContainer.new()
	title_bar.add_theme_stylebox_override("panel", _make_pill_style(false))
	top_vbox.add_child(title_bar)

	_status_lbl = Label.new()
	_status_lbl.text = "地牢爬行石汤 · 手机端真3D（左摇杆行走 · 滑屏自由旋转）"
	_status_lbl.add_theme_font_override("font", font_bold)
	_status_lbl.add_theme_font_size_override("font_size", 24)
	_status_lbl.add_theme_color_override("font_color", Color(0.96, 0.86, 0.62))
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_bar.add_child(_status_lbl)

	var pill_row := HFlowContainer.new()
	pill_row.alignment = FlowContainer.ALIGNMENT_CENTER
	pill_row.add_theme_constant_override("h_separation", 10)
	pill_row.add_theme_constant_override("v_separation", 8)
	top_vbox.add_child(pill_row)

	var preset_names := ["3D暗黑斜俯", "3D垂直顶视", "3D近景特写", "1:1对标机位"]
	for i in range(preset_names.size()):
		var b := Button.new()
		b.text = preset_names[i]
		b.add_theme_font_override("font", font_reg)
		b.add_theme_font_size_override("font_size", 24)
		var idx := i
		b.pressed.connect(func(): _apply_cam_preset(idx))
		pill_row.add_child(b)
		_preset_btns.append(b)

	var btn_tree := Button.new()
	btn_tree.text = "古树庭院"
	btn_tree.add_theme_font_override("font", font_reg)
	btn_tree.add_theme_font_size_override("font_size", 24)
	btn_tree.add_theme_stylebox_override("normal", _make_pill_style(false))
	btn_tree.add_theme_color_override("font_color", Color(0.72, 0.96, 0.72))
	btn_tree.pressed.connect(_teleport_to_courtyard)
	pill_row.add_child(btn_tree)

	var btn_sz := Button.new()
	btn_sz.text = "键:中"
	btn_sz.add_theme_font_override("font", font_reg)
	btn_sz.add_theme_font_size_override("font_size", 24)
	btn_sz.add_theme_stylebox_override("normal", _make_pill_style(false))
	btn_sz.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80))
	btn_sz.pressed.connect(func():
		_hud_size_tier = (_hud_size_tier + 1) % 3
		btn_sz.text = ["键:小", "键:中", "键:大"][_hud_size_tier]
		_apply_joy_size()
	)
	pill_row.add_child(btn_sz)

	# Bottom-Left Translucent Dark-Gold Virtual Joystick (customizable size!)
	_joy_base = Panel.new()
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_base.add_child(_joy_knob)
	_apply_joy_size()

	# Bottom-Right Action Buttons (Attack / Door / Zoom +- for 1-hand comfort!)
	var act_box := VBoxContainer.new()
	act_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	act_box.offset_left = -250
	act_box.offset_right = -28
	act_box.offset_top = -310
	act_box.offset_bottom = -56
	act_box.add_theme_constant_override("separation", 14)
	_hud_layer.add_child(act_box)

	var btn_atk := Button.new()
	btn_atk.text = "挥砍攻击"
	btn_atk.custom_minimum_size = Vector2(210, 74)
	btn_atk.add_theme_font_override("font", font_bold)
	btn_atk.add_theme_font_size_override("font_size", 28)
	btn_atk.add_theme_stylebox_override("normal", _make_pill_style(true))
	btn_atk.add_theme_color_override("font_color", Color(0.08, 0.06, 0.03))
	btn_atk.pressed.connect(_trigger_attack)
	act_box.add_child(btn_atk)

	var btn_door := Button.new()
	btn_door.text = "推开木门"
	btn_door.custom_minimum_size = Vector2(210, 66)
	btn_door.add_theme_font_override("font", font_reg)
	btn_door.add_theme_font_size_override("font_size", 26)
	btn_door.add_theme_stylebox_override("normal", _make_pill_style(false))
	btn_door.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80))
	btn_door.pressed.connect(_toggle_door)
	act_box.add_child(btn_door)

	var zrow := HBoxContainer.new()
	zrow.add_theme_constant_override("separation", 12)
	act_box.add_child(zrow)
	for pair in [["拉近 +", -1.6], ["拉远 -", 1.6]]:
		var zb := Button.new()
		zb.text = pair[0]
		zb.custom_minimum_size = Vector2(98, 56)
		zb.add_theme_font_override("font", font_reg)
		zb.add_theme_font_size_override("font_size", 22)
		zb.add_theme_stylebox_override("normal", _make_pill_style(false))
		zb.add_theme_color_override("font_color", Color(0.92, 0.88, 0.80))
		var dz: float = pair[1]
		zb.pressed.connect(func(): _goal_dist = clampf(_goal_dist + dz, 4.2, 21.0))
		zrow.add_child(zb)

	_refresh_preset_styles()


func _apply_joy_size() -> void:
	var diams: Array[float] = [168.0, 212.0, 260.0]
	var diam: float = diams[_hud_size_tier]
	_joy_radius = diam * 0.36
	_joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_joy_base.offset_left = 36
	_joy_base.offset_top = -(diam + 62)
	_joy_base.offset_right = 36 + diam
	_joy_base.offset_bottom = -62

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.13, 0.56)
	sb.border_color = Color(0.84, 0.68, 0.36, 0.72)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(diam * 0.5))
	_joy_base.add_theme_stylebox_override("panel", sb)

	var kd: float = diam * 0.38
	var ksb := StyleBoxFlat.new()
	ksb.bg_color = Color(0.86, 0.66, 0.28, 0.88)
	ksb.border_color = Color(1.0, 0.90, 0.62, 0.95)
	ksb.set_border_width_all(2)
	ksb.set_corner_radius_all(int(kd * 0.5))
	_joy_knob.add_theme_stylebox_override("panel", ksb)
	_joy_knob.size = Vector2(kd, kd)
	_reset_joy_knob()


func _reset_joy_knob() -> void:
	var half_b := _joy_base.size * 0.5
	if half_b.x < 10.0:
		var diams: Array[float] = [168.0, 212.0, 260.0]
		var diam: float = diams[_hud_size_tier]
		half_b = Vector2(diam * 0.5, diam * 0.5)
	_joy_knob.position = half_b - _joy_knob.size * 0.5


func _is_inside_joy_zone(pos: Vector2) -> bool:
	var rect := _joy_base.get_global_rect().grow(36.0)
	return rect.has_point(pos)


func _update_joy_knob(pos: Vector2) -> void:
	var rect := _joy_base.get_global_rect()
	var center := rect.position + rect.size * 0.5
	var d := pos - center
	if d.length() > _joy_radius:
		d = d.normalized() * _joy_radius
	_joy_vec = d / maxf(1.0, _joy_radius)
	_joy_knob.position = rect.size * 0.5 + d - _joy_knob.size * 0.5
