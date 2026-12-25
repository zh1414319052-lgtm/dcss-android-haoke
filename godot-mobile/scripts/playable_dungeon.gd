extends Node3D

## 《地牢爬行石汤 0.34.1》真 3D 横屏手机端主控制器（Godot 4.7.2）
## 商业字体合规声明：全界面使用 Noto Serif SC（SIL OFL 1.1，可免费商用）

const FONT_SEMI := "res://assets/fonts/NotoSerifSC-SemiBold.ttf"
const FONT_BOLD := "res://assets/fonts/NotoSerifSC-Bold.ttf"

const COL_BG_DARK := Color(0.055, 0.068, 0.105, 0.88)
const COL_BG_CARD := Color(0.085, 0.102, 0.155, 0.94)
const COL_GOLD := Color(0.84, 0.67, 0.32, 1.0)
const COL_GOLD_DIM := Color(0.68, 0.54, 0.28, 0.85)
const COL_TEXT := Color(0.95, 0.92, 0.84, 1.0)
const COL_MUTED := Color(0.72, 0.70, 0.65, 1.0)

const Origins = preload("res://scripts/ember_origins.gd")
const Lobby = preload("res://scripts/ember_lobby.gd")
const HERO_DISPLAY_NAMES = Origins.NAMES

const SPELL_ZH_FALLBACK := {
	"Foxfire": "狐火",
	"Scorch": "灼烧",
	"Searing Ray": "灼热射线",
	"Flame Wave": "烈焰波",
	"Inner Flame": "内焰",
	"Shock": "电击",
	"Airstrike": "气刃",
	"Static Discharge": "静电释放",
	"Swiftness": "迅捷",
	"Magic Dart": "魔弹",
	"Sandblast": "沙暴",
	"Sting": "毒刺",
	"Mercury Vapours": "汞雾",
	"Freeze": "冰冻",
	"Frozen Ramparts": "冰霜壁垒",
	"Slow": "迟缓",
	"Jinxbite": "厄咬",
	"Necrotise": "腐坏",
	"Soul Splinter": "碎魂",
	"Grave Claw": "墓爪",
	"Kiss of Death": "死吻",
	"Kinetic Grapnel": "飞爪",
	"Momentum Strike": "势能斩",
	"Summon Small Mammal": "唤小兽",
	"Call Imp": "唤小鬼",
	"Blink": "闪现",
	"Construct Spike Launcher": "棘刺炮",
	"Launch": "发射",
	"Fugue of the Fallen": "亡魂赋格",
}

# 快捷开局 6 大经典职业预设（自动驱动真实 DCSS 建角流程，零硬编码快捷键）
const QUICK_ROLES = Origins.ROLES

var _client: DcssClient
var _world: Dungeon3DWorld

var _font_semi: FontFile
var _font_bold: FontFile

# 玩家状态快照
const INITIAL_PLAYER := {
	"name": "", "species": "", "title": "", "god": "",
	"hp": 0, "hp_max": 1, "mp": 0, "mp_max": 1,
	"ac": 0, "ev": 0, "sh": 0, "str": null, "int": null, "dex": null, "xl": 1, "progress": -1, "gold": 0,
	"place": "地牢", "depth": 1, "turn": 0,
	"statuses": [], "inv": {}, "quiver_item": -1, "quiver_available": 0, "weapon_index": -1, "offhand_index": -1, "branch_code": "D",
	"piety_rank": 0, "penance": 0, "poison_survival": -1, "adjusted_noise": 0, "lives": 0, "haoke_res": [],
	"haoke_species_en": "", "haoke_weapon": "", "haoke_weapon_cls": -1,
	"haoke_weapon_ranged": 0, "haoke_weapon_reach": 1, "haoke_shield": "", "haoke_outfit": {},
	"haoke_runes": 0, "haoke_orb": 0, "haoke_dead": 0, "haoke_swim": 0, "haoke_fly": 0, "haoke_spells": [],
}
var _p_state: Dictionary = INITIAL_PLAYER.duplicate(true)
# View preferences are per live character, never part of a DCSS save.
var _view_by_hero: Dictionary = {}
var _in_game := false
var _in_startup_menu := false
var _in_chargen := false
var _chargen_wait_t := 0.0
var _is_dead := false
var _returning_to_lobby := false
var _saw_exit_reason := false
var _awaiting_startup_after_exit := false
var _return_pulse_cd := 0.0
var _return_pulse_step := 0
var _last_quick_role: Dictionary = {}
var _pending_restart_role: Dictionary = {}
var _pending_restart_custom := false
var _last_death_reason := ""
var _last_death_body := ""
var _last_death_exit := ""
var _last_death_score := 0
var _last_death_won := false
var _input_mode := 0
const TurnControls := preload("res://scripts/turn_controls.gd")
var _turns: TurnControls
var _log_lines: Array[String] = []
var _log_expanded := false
var _minimap_visible := true

# 快速开局驱动状态机
var _quick_role: Dictionary = {}
var _quick_stage := "" # "", "wait_species", "wait_job", "wait_weapon"
const SAVES_PER_PAGE := 6
var _save_names: Array[Dictionary] = []
var _save_page := 0

# 当前通用菜单/弹窗状态
var _active_menu: Dictionary = {}
var _active_menu_items: Array = []
var _active_ui_stack: Array[Dictionary] = []
var _in_crt_menu := false
var _crt_menu_rt: RichTextLabel = null

# UI 节点引用
var _hud_canvas: CanvasLayer
var _world_overlay: Control
var _title_overlay: Control
var _title_status_lbl: Label
var _continue_btn: Button
var _saves_row: VBoxContainer
var _saves_hbox: GridContainer
var _play_hud: Control
var _lbl_hero_hdr: Label
var _lbl_hero_stats: Label
var _lbl_fury: Label
var _hp_bar: ProgressBar
var _hp_poison_bar: ColorRect = null
var _hp_lbl: Label
var _mp_bar: ProgressBar
var _mp_lbl: Label
var _lbl_hero_meta: Label = null
var _target_info_panel: PanelContainer = null
var _target_portrait: Control
var _target_species:=-1
var _target_info_lbl: RichTextLabel = null
var _btn_target_inspect: Button = null
var _danger_banner: PanelContainer = null
var _danger_lbl: Label = null
var _danger_banner_t := 0.0
var _warned_danger_ids: Dictionary = {}
var _warned_surround_t := -99.0
var _btn_grid_toggle: Button = null
var _rmb_down_pos := Vector2.ZERO
var _rmb_dragged := false
var _btn_cam: Button
var _btn_fp: Button = null
var _btn_cam_lock: Button
var _btn_sys_menu: Button
var _sys_menu_panel: PanelContainer
var _scenic := preload("res://scripts/vault_view.gd").new()
var _btn_map_chip: Button
var _btn_context: Button
var _btn_fight: Button
var _btn_more: Button
var _more_bar: Control
var _hurt_overlay: ColorRect
var _hurt_alpha := 0.0
var _minimap_panel: PanelContainer
const FloorAtlas=preload("res://scripts/atlas_sheet.gd")
const MapKey=preload("res://scripts/atlas_key.gd")
var _atlas:FloorAtlas
var _minimap_canvas:FloorAtlas.Chart
var _map_footer:Control
var _minimap_dirty := false
var _minimap_cd := 0.0
var _log_quiet:=false
var _log_fresh:=0
var _log_panel: PanelContainer
var _log_rt: RichTextLabel
var _target_bar: PanelContainer
var _prompt_bar: PanelContainer
var _prompt_lbl: Label

var _menu_overlay: Control
var _menu_title_lbl: Label
var _menu_more_lbl: Label
var _menu_alert_lbl: Label
var _menu_action_bar: HBoxContainer
var _menu_vbox: VBoxContainer
var _menu_shell: PanelContainer
var _menu_backdrop:TextureRect
var _chosen_ancestry:=""
var _inventory_card: Control
const PromptModal = preload("res://scripts/ember_prompt_modal.gd")
var _prompt_modal: PromptModal
const Grimoire=preload("res://scripts/ember_grimoire.gd")
var _grimoire:=Grimoire.new(self)
const Training=preload("res://scripts/ember_training.gd")
var _training:=Training.new(self)
const Pack = preload("res://scripts/ember_pack.gd")
const Gear = preload("res://scripts/ember_gear.gd")
const Choices = preload("res://scripts/ember_choices.gd")
var _pack: Pack
const Risk=preload("res://scripts/ember_risk.gd")
var _risk:Risk
const Rise=preload("res://scripts/ember_rise.gd")
var _rise:Rise
const Journal = preload("res://scripts/ember_journal.gd")
const EmberText = preload("res://scripts/ember_text.gd")
var _words:=EmberText.new()
const Trail = preload("res://scripts/ember_trail.gd")
var _journal:=Journal.new()
const MobileCheckpoint = preload("res://scripts/mobile_checkpoint.gd")
var _checkpoint := MobileCheckpoint.new()
const Route=preload("res://scripts/ember_route.gd")
var _route:=Route.new()
var _queued_challenge:Dictionary={}
var _challenge_memory:Dictionary={}
var _challenge_code:=""
var _route_issue:=false
var _trail:Trail
var _new_expedition:=false
var _lessons:Control
const MenuArt = preload("res://scripts/vault_menus.gd")

const Echo=preload("res://scripts/ember_echo.gd")
var _death_overlay:Echo
const Codex=preload("res://scripts/ember_codex.gd")
var _codex:Codex
var _awaiting_report:=0.
var _posted_result:=false

# 触控摇杆与 3D 镜头手势（按下瞬间缓存几何，零滑动重排 + 底角吸附大热区）
var _last_hud_grid := Vector2i(-999, -999)

var _cam_touches: Dictionary = {} # touch_idx -> {start: Vector2, last: Vector2, time: float, dragged: bool}
var _pinch_prev_dist := 0.0
var _rmb_dragging := false
var _lmb_down_pos := Vector2.ZERO
var _lmb_down_time := 0.0

# 自动化联调截图参数 (--auto-playtest=<dir>)
var _auto_dir := ""
var _auto_t := 0.0
var _auto_stage := 0


# Build the exact glyph sizes and outlines used when several combat results
# arrive at once. This canvas has no parent and never enters the scene.
func _precache_readouts()->void:
	var sheet:=RenderingServer.canvas_item_create()
	VaultHud.warm_titles(sheet)
	for sample in [[23,"击杀格挡未破防命中闪避 ×0123456789"],[33,"暴击 −0123456789击杀"]]:
		var px:int=sample[0]
		var line:String=sample[1]
		_font_bold.draw_string_outline(sheet,Vector2.ZERO,line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6)
		_font_bold.draw_string(sheet,Vector2.ZERO,line,HORIZONTAL_ALIGNMENT_LEFT,-1,px)
	var base:="0123456789−(眠) [法远快慢]蝙蝠老鼠巨狗头人豺狼哥布林兽蛇地精"
	# The log and target strip use separate glyph atlases. Fill their most
	# frequent Chinese glyphs while the title is being laid out.
	var status:="生命甲闪距格手持极弱普通过较强危友方中立战高低速施法远程◆·~意○+"
	_font_semi.draw_string(sheet,Vector2.ZERO,base+status,HORIZONTAL_ALIGNMENT_LEFT,-1,18)
	_font_semi.draw_string(sheet,Vector2.ZERO,base,HORIZONTAL_ALIGNMENT_LEFT,-1,21)
	_font_bold.draw_string(sheet,Vector2.ZERO,base,HORIZONTAL_ALIGNMENT_LEFT,-1,18)
	var words:="你它他她攻击中了没有未能造成伤害挥斩用力杀死去这开大门地牢里见发现一条把只遭遇走离在这里上下来到手持着正和已预备道石子掷出射箭火焰卷轴药水金币弓剑短刀木棒咬撕抓叫吱响亮喊声挡盾牌闪避险些差点擦身而过附近的植物开始枯萎但轻重受格魔法术生命治疗。！？，×+"
	_font_semi.draw_string(sheet,Vector2.ZERO,base+words,HORIZONTAL_ALIGNMENT_LEFT,-1,19)
	RenderingServer.free_rid(sheet)

func _ready() -> void:
	_font_semi = load(FONT_SEMI) as FontFile
	_font_bold = load(FONT_BOLD) as FontFile

	# Automation belongs to the desktop harness. Never consume playtest
	# arguments in a distributed build or in the Android save namespace.
	if OS.is_debug_build() and not OS.has_feature("mobile"):
		for a in OS.get_cmdline_user_args()+OS.get_cmdline_args():
			if a.begins_with("--auto-playtest="):
				_auto_dir = a.substr("--auto-playtest=".length())

	_world = Dungeon3DWorld.new()
	_world.name = "Dungeon3DWorld"
	_world.hero_hurt.connect(_on_hero_hurt)
	_world.target_changed.connect(_on_target_changed)
	_world.game_over_fx.connect(_on_game_over_fx)
	get_tree().quit_on_go_back = false
	add_child(_world)

	_build_landscape_ui()
	if _world._is_mobile_perf:_precache_readouts()

	_client = DcssClient.new()
	_client.name = "DcssClient"
	add_child(_client)
	_client.core_ready.connect(_on_core_ready)
	_client.unpack_progress.connect(_on_unpack_progress)
	_client.connected_to_core.connect(_on_connected_to_core)
	_client.core_disconnected.connect(_on_core_disconnected)
	_client.exit_reason_received.connect(_on_exit_reason_received)
	_client.checkpoint_committed.connect(func(id:String, turn:int): _checkpoint.received(self, id, turn))
	_client.map_updated.connect(_on_map_updated)
	_client.player_updated.connect(_on_player_updated)
	_client.messages_received.connect(_on_messages_received)
	_client.vfx_event.connect(_on_vfx_event)
	_client.target_cursor_changed.connect(_turns.set_cursor)
	_client.ui_pushed.connect(_on_ui_pushed)
	_client.ui_state_changed.connect(_on_ui_state_changed)
	_client.ui_popped.connect(_on_ui_popped)
	_client.menu_opened.connect(_on_menu_opened)
	_client.menu_updated.connect(_on_menu_updated)
	_client.menu_closed.connect(_on_menu_closed)
	_client.input_mode_changed.connect(_on_input_mode_changed)
	_client.prompt_text_received.connect(_on_prompt_text)
	_client.line_input_started.connect(func(msg: Dictionary):
		if is_instance_valid(_prompt_modal): _prompt_modal.on_line_input_started(msg))
	_client.line_input_closed.connect(func():
		if is_instance_valid(_prompt_modal): _prompt_modal.on_line_input_closed())
	_client.crt_lines_updated.connect(_on_crt_lines_updated)
	_client.core_error.connect(_on_core_error)

	_client.start_core()


# ==============================================================================
#  1. 横屏暗金 UI 构建（1600×900 逻辑画布，自动适配 16:9 / 18:9 / 20:9 横屏手机）
# ==============================================================================

func _make_box(bg: Color, border: Color, bw: int = 2, radius: int = 10, pad_h: int = 12, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _style_btn(btn: Button, primary: bool = false, font_sz: int = 20) -> void:
	var bg_n := Color(0.76, 0.56, 0.20, 0.96) if primary else Color(0.09, 0.11, 0.17, 0.92)
	var bg_h := Color(0.88, 0.68, 0.28, 1.0) if primary else Color(0.15, 0.18, 0.27, 0.96)
	var bg_p := Color(0.62, 0.44, 0.14, 1.0) if primary else Color(0.22, 0.26, 0.36, 1.0)
	var bd := Color(1.0, 0.86, 0.48, 1.0) if primary else COL_GOLD_DIM
	var tc := Color(0.08, 0.06, 0.03, 1.0) if primary else COL_TEXT

	btn.add_theme_stylebox_override("normal", _make_box(bg_n, bd, 2, 10, 14, 8))
	btn.add_theme_stylebox_override("hover", _make_box(bg_h, COL_GOLD, 2, 10, 14, 8))
	btn.add_theme_stylebox_override("pressed", _make_box(bg_p, COL_GOLD, 2, 10, 14, 8))
	btn.add_theme_color_override("font_color", tc)
	btn.add_theme_color_override("font_hover_color", tc)
	btn.add_theme_color_override("font_pressed_color", tc)
	btn.add_theme_font_override("font", _font_bold if primary else _font_semi)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.focus_mode = Control.FOCUS_NONE


func _style_hud_chip(btn: Button, active: bool = false, font_sz: int = 16, danger: bool = false) -> void:
	if btn.has_meta("ornament"):
		btn.get_meta("ornament").set_lit(active)
		return
	# 克制的半透明暗金胶囊/菜单项（把最亮的亮金色独占留给右下角唯一主攻圆钮）
	var bg_n := Color(0.06, 0.075, 0.12, 0.78)
	var bg_h := Color(0.12, 0.145, 0.22, 0.90)
	var bg_p := Color(0.18, 0.21, 0.30, 0.96)
	var bd := Color(0.58, 0.46, 0.24, 0.72)
	var tc := COL_TEXT
	if danger:
		bg_n = Color(0.20, 0.07, 0.07, 0.90)
		bg_h = Color(0.30, 0.10, 0.10, 0.96)
		bg_p = Color(0.38, 0.12, 0.12, 1.0)
		bd = Color(0.76, 0.34, 0.30, 0.88)
		tc = Color(1.0, 0.84, 0.80, 1.0)
	elif active:
		bg_n = Color(0.26, 0.19, 0.08, 0.92)
		bg_h = Color(0.34, 0.25, 0.10, 0.96)
		bg_p = Color(0.42, 0.31, 0.12, 1.0)
		bd = COL_GOLD
		tc = Color(1.0, 0.92, 0.70, 1.0)
	btn.add_theme_stylebox_override("normal", _make_box(bg_n, bd, 1 if not active else 2, 10, 10, 5))
	btn.add_theme_stylebox_override("hover", _make_box(bg_h, bd, 2, 10, 10, 5))
	btn.add_theme_stylebox_override("pressed", _make_box(bg_p, bd, 2, 10, 10, 5))
	btn.add_theme_color_override("font_color", tc)
	btn.add_theme_color_override("font_hover_color", tc)
	btn.add_theme_color_override("font_pressed_color", tc)
	btn.add_theme_font_override("font", _font_bold if active else _font_semi)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.focus_mode = Control.FOCUS_NONE


const VaultHud := preload("res://scripts/vault_hud.gd")
var _status_crest: Control

func _dress(widget: Control, symbol: String, lit: bool = false) -> Control:
	var art := VaultHud.new()
	art.attach(widget, symbol, lit)
	return art

func _action_crest(button: Button, symbol: String, center: Vector2, diameter: int) -> void:
	var d := Vector2(diameter, diameter)
	button.custom_minimum_size = d
	button.size = d
	button.position = center - d * 0.5
	_dress(button, symbol)


func _close_hud_popups() -> void:
	if is_instance_valid(_atlas) and _atlas.visible:_atlas.dismiss()
	if is_instance_valid(_risk) and _risk.visible:_risk.dismiss()
	if _more_bar: _more_bar.hide()
	if _sys_menu_panel: _sys_menu_panel.hide()
	if _turns: _turns.close_aux()


func _set_minimap_visible(vis: bool) -> void:
	_minimap_visible = vis
	if _minimap_panel:
		_minimap_panel.visible = vis
		if vis:_minimap_dirty=true
	if _btn_map_chip:
		_btn_map_chip.visible = not vis


func _on_status_card_input(event: InputEvent) -> void:
	if OS.get_name() in ["Android", "iOS"] and event is InputEventMouseButton:
		return
	var pressed := false
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		pressed = true
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		pressed = true
	if pressed and _in_game and not _is_dead and not _menu_overlay.visible:
		_close_hud_popups()
		_world.play_ui_click()
		_turns.command("%")


func _on_minimap_gui_input(event: InputEvent) -> void:
	var touch:bool=event is InputEventScreenTouch and event.pressed and not event.canceled
	var click:bool=event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.device!=InputEvent.DEVICE_ID_EMULATION
	if touch or click:
		_minimap_panel.accept_event()
		_atlas.present()


func _build_landscape_ui() -> void:
	_hud_canvas = CanvasLayer.new()
	_hud_canvas.layer = 10
	add_child(_hud_canvas)

	var vignette := ColorRect.new()
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/vault_glass.gdshader")
	vignette.material = glass
	_hud_canvas.add_child(vignette)

	# 1. 3D 世界投影绘制层（怪物头顶中文名牌/血条 + 伤害飘字）
	_world_overlay = Control.new()
	_world_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_overlay.draw.connect(_draw_world_overlay)
	_hud_canvas.add_child(_world_overlay)

	# 2. 实机游玩横屏 HUD（初始隐藏，进入 D:1 后显示）
	_play_hud = Control.new()
	_play_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_play_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_hud.visible = false
	_hud_canvas.add_child(_play_hud)
	_build_play_hud()
	_hud_canvas.add_child(_scenic)
	_scenic.attach(self)
	_atlas=FloorAtlas.new()
	_hud_canvas.add_child(_atlas)
	_atlas.install(self)

	# 3. 通用暗金全中文弹窗菜单层（背包/技能/法术/检视/全种族选择）
	_build_menu_overlay()
	_risk=Risk.new()
	_hud_canvas.add_child(_risk)
	_risk.install(self)
	_rise=Rise.new()
	_hud_canvas.add_child(_rise)
	_rise.install(self)

	# 4. 横屏开局大厅（快速 6 职业一键进图 + 继续存档）
	_build_title_overlay()

	# 5. 死亡 / 凯旋 / 结束结算层（最高层级，提供「再来一局」与「返回角色大厅」）
	_build_death_overlay()


const Gallery = preload("res://scripts/vault_gallery.gd")

func _build_title_overlay() -> void:
	if is_instance_valid(_title_overlay):
		_title_overlay.reparent(_hud_canvas,false)
		_title_overlay.attach_game(self)
		return
	_title_overlay = Lobby.new()
	_hud_canvas.add_child(_title_overlay)
	_title_overlay.setup(self)


func _build_play_hud() -> void:
	# --- A. 左上角：紧凑暗金角色状态卡片（点击卡片直达 % 角色属性） ---
	var top_left := PanelContainer.new()
	top_left.position = Vector2(20, 16)
	top_left.custom_minimum_size = Vector2(536, 116)
	top_left.mouse_filter = Control.MOUSE_FILTER_STOP
	_status_crest = _dress(top_left, "status")
	top_left.gui_input.connect(_on_status_card_input)
	_play_hud.add_child(top_left)

	var tlv := VBoxContainer.new()
	tlv.mouse_filter = Control.MOUSE_FILTER_PASS
	tlv.add_theme_constant_override("separation", 5)
	top_left.add_child(tlv)

	var hdr_row := HBoxContainer.new()
	hdr_row.mouse_filter = Control.MOUSE_FILTER_PASS
	hdr_row.add_theme_constant_override("separation", 8)
	tlv.add_child(hdr_row)

	_lbl_hero_hdr = Label.new()
	_lbl_hero_hdr.text = "高山矮人 持盾者  |  地牢 · 第1层"
	_lbl_hero_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lbl_hero_hdr.add_theme_font_override("font", _font_bold)
	_lbl_hero_hdr.add_theme_font_size_override("font_size", 20)
	_lbl_hero_hdr.add_theme_color_override("font_color", Color("ffe3a3"))
	_lbl_hero_hdr.clip_text = true
	_lbl_hero_hdr.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hdr_row.add_child(_lbl_hero_hdr)

	var hint_attr := Label.new()
	hint_attr.text = "属性 ›"
	hint_attr.add_theme_font_override("font", _font_semi)
	hint_attr.add_theme_font_size_override("font_size", 16)
	hint_attr.add_theme_color_override("font_color", Color("dfbf80"))
	hdr_row.add_child(hint_attr)

	# HP + MP 并排进度条
	var bars := HBoxContainer.new()
	bars.mouse_filter = Control.MOUSE_FILTER_PASS
	bars.add_theme_constant_override("separation", 10)
	tlv.add_child(bars)

	var hp_wrap := Control.new()
	hp_wrap.custom_minimum_size = Vector2(229, 31)
	hp_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_child(hp_wrap)
	_hp_bar = ProgressBar.new()
	_hp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_bar.show_percentage = false
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dress(_hp_bar, "life")
	hp_wrap.add_child(_hp_bar)
	# 中毒致死血量预览条（忠实还原 DCSS 原版 poison_survival：绿色区间为即将被毒扣掉的生命值！）
	_hp_poison_bar = ColorRect.new()
	_hp_poison_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_poison_bar.color = Color(0.24, 0.86, 0.30, 0.86)
	_hp_poison_bar.anchor_top = 0.08
	_hp_poison_bar.anchor_bottom = 0.92
	_hp_poison_bar.visible = false
	hp_wrap.add_child(_hp_poison_bar)
	_hp_lbl = Label.new()
	_hp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_lbl.text = "生命 19 / 19"
	_hp_lbl.add_theme_font_override("font", _font_bold)
	_hp_lbl.add_theme_font_size_override("font_size", 17)
	_hp_lbl.offset_left = 13
	_hp_lbl.add_theme_color_override("font_shadow_color", Color("081121"))
	_hp_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_hp_lbl.add_theme_color_override("font_color", Color.WHITE)
	hp_wrap.add_child(_hp_lbl)

	var mp_wrap := Control.new()
	mp_wrap.custom_minimum_size = Vector2(158, 31)
	mp_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_child(mp_wrap)
	_mp_bar = ProgressBar.new()
	_mp_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mp_bar.show_percentage = false
	_mp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dress(_mp_bar, "mana")
	mp_wrap.add_child(_mp_bar)
	_mp_lbl = Label.new()
	_mp_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mp_lbl.text = "魔力 1 / 1"
	_mp_lbl.add_theme_font_override("font", _font_bold)
	_mp_lbl.add_theme_font_size_override("font_size", 17)
	_mp_lbl.offset_left = 13
	_mp_lbl.add_theme_color_override("font_shadow_color", Color("081121"))
	_mp_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_mp_lbl.add_theme_color_override("font_color", Color.WHITE)
	mp_wrap.add_child(_mp_lbl)

	_lbl_hero_stats = Label.new()
	_lbl_hero_stats.text = "护甲 6   闪避 8   格挡 4   等级 1   金币 0"
	_lbl_hero_stats.add_theme_font_override("font", _font_semi)
	_lbl_hero_stats.add_theme_font_size_override("font_size", 18)
	_lbl_hero_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_hero_stats.add_theme_color_override("font_color", COL_TEXT)
	tlv.add_child(_lbl_hero_stats)
	_lbl_fury=Label.new()
	_lbl_fury.add_theme_font_override("font",_font_semi)
	_lbl_fury.add_theme_font_size_override("font_size",18)
	_lbl_fury.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_lbl_fury.hide()
	tlv.add_child(_lbl_fury)

	# 信仰星级 / 余命 / 非零抗性紧凑行（默认无内容时自动隐藏，不增加前期卡片高度）
	_lbl_hero_meta = Label.new()
	_lbl_hero_meta.text = ""
	_lbl_hero_meta.add_theme_font_override("font", _font_semi)
	_lbl_hero_meta.add_theme_font_size_override("font_size", 16)
	_lbl_hero_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_hero_meta.add_theme_color_override("font_color", Color(0.88, 0.84, 0.72))
	_lbl_hero_meta.visible = false
	tlv.add_child(_lbl_hero_meta)

	# --- B. 镜头与菜单，轻触小地图展开楼层图 ---
	var top_right := VBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -277
	top_right.offset_right = -18
	top_right.offset_top = 16
	top_right.offset_bottom = 296
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right.add_theme_constant_override("separation", 8)
	_play_hud.add_child(top_right)

	var tr_btns := HBoxContainer.new()
	tr_btns.alignment = BoxContainer.ALIGNMENT_END
	tr_btns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_btns.add_theme_constant_override("separation", 8)
	top_right.add_child(tr_btns)

	_btn_fp = null

	_btn_cam = Button.new()
	_btn_cam.text = "斜俯"
	_btn_cam.custom_minimum_size = Vector2(86, 48)
	_dress(_btn_cam, "camera")
	_btn_cam.pressed.connect(_on_cycle_camera)
	tr_btns.add_child(_btn_cam)

	_btn_cam_lock = Button.new()
	_btn_cam_lock.text = "锁视角"
	_btn_cam_lock.custom_minimum_size = Vector2(102, 48)
	_dress(_btn_cam_lock, "unlock")
	_btn_cam_lock.pressed.connect(_on_toggle_cam_lock)
	tr_btns.add_child(_btn_cam_lock)

	_btn_sys_menu = Button.new()
	_btn_sys_menu.text = "≡"
	_btn_sys_menu.custom_minimum_size = Vector2(52, 48)
	_dress(_btn_sys_menu, "menu")
	_btn_sys_menu.pressed.connect(func():
		var next_v := not _sys_menu_panel.visible
		_close_hud_popups()
		_sys_menu_panel.visible = next_v
	)
	tr_btns.add_child(_btn_sys_menu)

	_minimap_panel = PanelContainer.new()
	_minimap_panel.custom_minimum_size = Vector2(256, 212)
	_minimap_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_minimap_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_dress(_minimap_panel, "atlas")
	_minimap_panel.gui_input.connect(_on_minimap_gui_input)
	top_right.add_child(_minimap_panel)

	var mm_wrap := Control.new()
	mm_wrap.custom_minimum_size = Vector2(186, 118)
	mm_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_panel.add_child(mm_wrap)

	_minimap_canvas=FloorAtlas.Chart.new()
	mm_wrap.add_child(_minimap_canvas)
	_minimap_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minimap_canvas.offset_bottom=-35.
	_minimap_canvas.install(self,false)
	_map_footer=Control.new()
	mm_wrap.add_child(_map_footer)
	_map_footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_map_footer.offset_top=-35.
	_map_footer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_map_footer.draw.connect(_draw_minimap_footer)

	_btn_map_chip = Button.new()
	_btn_map_chip.text = MapKey.say("地图","Map")
	_btn_map_chip.custom_minimum_size = Vector2(100, 54)
	_btn_map_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	_style_hud_chip(_btn_map_chip, false, 15)
	_btn_map_chip.visible = false
	_btn_map_chip.pressed.connect(func():
		_world.play_ui_click()
		_set_minimap_visible(true)
	)
	top_right.add_child(_btn_map_chip)

	# --- C. 顶部居中：瞄准提示条 / 确认提示条 / 选中目标快速情报条 / 高危切视提醒（按需弹出） ---
	_target_info_panel = PanelContainer.new()
	_target_info_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_target_info_panel.offset_left = 572
	_target_info_panel.offset_right = -292
	_target_info_panel.offset_top = 16
	_target_info_panel.offset_bottom = 76
	MenuArt.trim(_target_info_panel, 14., 9.)
	_target_info_panel.visible = false
	_play_hud.add_child(_target_info_panel)

	var tihb := HBoxContainer.new()
	tihb.add_theme_constant_override("separation", 10)
	_target_info_panel.add_child(tihb)
	_target_portrait=Control.new()
	_target_portrait.custom_minimum_size=Vector2(40.,40.)
	_target_portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_target_portrait.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	_target_portrait.draw.connect(_draw_target_portrait)
	tihb.add_child(_target_portrait)

	_target_info_lbl = RichTextLabel.new()
	_target_info_lbl.bbcode_enabled = true
	_target_info_lbl.fit_content = true
	_target_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_target_info_lbl.scroll_active = false
	_target_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_target_info_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_target_info_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_target_info_lbl.add_theme_font_override("normal_font", _font_semi)
	_target_info_lbl.add_theme_font_override("bold_font", _font_bold)
	_target_info_lbl.add_theme_font_size_override("normal_font_size", 18)
	_target_info_lbl.add_theme_font_size_override("bold_font_size", 18)
	_target_info_lbl.add_theme_color_override("default_color", COL_TEXT)
	tihb.add_child(_target_info_lbl)

	_btn_target_inspect = Button.new()
	_btn_target_inspect.text = "详情 ›"
	_btn_target_inspect.custom_minimum_size = Vector2(105, 42)
	Gallery.keyface(_btn_target_inspect, Color("f0c681"))
	_btn_target_inspect.pressed.connect(_on_inspect_selected_monster)
	tihb.add_child(_btn_target_inspect)

	_danger_banner = PanelContainer.new()
	_danger_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_danger_banner.offset_left = 572
	_danger_banner.offset_right = -292
	_danger_banner.offset_top = 84
	_danger_banner.offset_bottom = 144
	_danger_banner.add_theme_stylebox_override("panel", _make_box(Color(0.32, 0.05, 0.05, 0.94), Color(1.0, 0.34, 0.24), 2, 10, 14, 6))
	_danger_banner.visible = false
	_play_hud.add_child(_danger_banner)

	var dhb := HBoxContainer.new()
	dhb.alignment = BoxContainer.ALIGNMENT_CENTER
	dhb.add_theme_constant_override("separation", 12)
	_danger_banner.add_child(dhb)
	_danger_lbl = Label.new()
	_danger_lbl.text = "发现高危目标！"
	_danger_lbl.add_theme_font_override("font", _font_bold)
	_danger_lbl.add_theme_font_size_override("font_size", 19)
	_danger_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_danger_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_danger_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_danger_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.72))
	dhb.add_child(_danger_lbl)
	var b_ov := Button.new()
	b_ov.text = "切俯视"
	b_ov.custom_minimum_size = Vector2(114, 42)
	Gallery.keyface(b_ov, Color("ffbd72"), true, "camera")
	b_ov.pressed.connect(func():
		_danger_banner.visible = false
		_danger_banner_t = 0.0
		if _world:
			_world.play_ui_click()
			_world.set_cam_preset(0)
			_sync_cam_buttons()
	)
	dhb.add_child(b_ov)

	_log_panel = PanelContainer.new()
	_log_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_log_panel.offset_left = 274
	_log_panel.offset_right = -390
	_log_panel.offset_top = -108
	_log_panel.offset_bottom = -16
	_dress(_log_panel, "log")
	_play_hud.add_child(_log_panel)

	_log_rt = RichTextLabel.new()
	_log_rt.bbcode_enabled = true
	_log_rt.scroll_following = true
	_log_rt.scroll_active = false
	_log_rt.fit_content = false
	_log_rt.add_theme_font_override("normal_font", _font_semi)
	_log_rt.add_theme_font_size_override("normal_font_size", 19)
	_log_rt.add_theme_color_override("font_shadow_color", Color("070a0f"))
	_log_rt.add_theme_color_override("default_color", COL_TEXT)
	_log_rt.gui_input.connect(_on_log_gui_input)
	_log_rt.resized.connect(_fit_message_panel, CONNECT_DEFERRED)
	_log_panel.add_child(_log_rt)

	_turns = TurnControls.new()
	add_child(_turns)
	_turns.attach(self)

	# 右上角 ≡ 系统下拉菜单（总览/属性/技能/宗教/网格/查看/帮助/存档退出，完全覆盖小地图防露出边框）
	_sys_menu_panel = PanelContainer.new()
	_sys_menu_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_sys_menu_panel.offset_left = -256
	_sys_menu_panel.offset_right = -18
	_sys_menu_panel.offset_top = 72
	_sys_menu_panel.offset_bottom = 611
	MenuArt.trim(_sys_menu_panel)
	_sys_menu_panel.visible = false
	_play_hud.add_child(_sys_menu_panel)

	var sys_vb := VBoxContainer.new()
	sys_vb.add_theme_constant_override("separation", 6)
	_sys_menu_panel.add_child(sys_vb)
	var replay:Button
	for spair in [["地牢总览", "CTRL_O", false], ["角色属性", "%", false], ["技能训练", "m", false], ["宗教信仰", "^", false], ["战术网格：自动", "GRID", false], ["查看格子", "x", false], ["游戏帮助", "?", false], ["新手教程", "LESSONS", false], ["隐藏界面", "VIEW", false], ["画面·声音·操作", "LOOK", false], ["存档退出", "CTRL_S", true]]:
		var sb := Button.new()
		sb.text = spair[0]
		sb.custom_minimum_size = Vector2(211, 46)
		var icons := ["compass","shield","sword","star","reticle","quill","scroll","compass","camera","crystal","down"]
		MenuArt.decorate_row(sb,icons[sys_vb.get_child_count()],Color("f58465") if spair[2] else MenuArt.Dawn)
		var sk: String = spair[1]
		if sk == "LESSONS":replay=sb
		if sk == "GRID":
			_btn_grid_toggle = sb
		sb.pressed.connect(func():
			if sk == "GRID":
				if _world:
					_world.play_ui_click()
					_world.set_tactical_grid_mode((_world.tactical_grid_mode + 1) % 3)
					var gnames := ["战术网格：自动", "战术网格：常开", "战术网格：关闭"]
					sb.text = gnames[_world.tactical_grid_mode % 3]
				return
			_sys_menu_panel.visible = false
			if _is_dead or not _in_game:
				return
			if sk == "LESSONS":
				_lessons.again()
			elif sk == "VIEW":
				_scenic.enter()
			elif sk == "LOOK":
				_turns.settings.present()
			else:
				_turns.command(sk)
		)
		sys_vb.add_child(sb)

	# 主角受击瞬间暗红闪光（忽略鼠标/触摸，不阻挡任何操作）
	_hurt_overlay = ColorRect.new()
	_hurt_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_overlay.color = Color(0.72, 0.04, 0.04, 0.0)
	_play_hud.add_child(_hurt_overlay)
	_turns.install_preferences()
	_trail=Trail.new()
	_play_hud.add_child(_trail)
	_trail.install(self)
	_lessons=preload("res://scripts/first_floor.gd").new()
	_play_hud.add_child(_lessons)
	_lessons.mount(self,replay)


func _build_menu_overlay() -> void:
	_menu_overlay = Control.new()
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.visible = false
	_hud_canvas.add_child(_menu_overlay)
	_menu_overlay.visibility_changed.connect(func():
		if is_instance_valid(_prompt_modal):
			_prompt_modal.on_menu_visibility_changed(_menu_overlay.visible)
		if _turns != null and _in_game and not _is_dead and not _returning_to_lobby:
			_turns.refresh_prompt_visibility())
	_menu_backdrop=TextureRect.new()
	_menu_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu_backdrop.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_menu_backdrop.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_menu_backdrop.texture=load(Gallery.Backdrop)
	_menu_backdrop.hide()
	_menu_overlay.add_child(_menu_backdrop)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.015, 0.025, 0.72)
	_menu_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.add_child(center)

	var panel := PanelContainer.new()
	_menu_shell = panel
	panel.custom_minimum_size = Vector2(1120, 740)
	MenuArt.trim(panel,33,24,true)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation",14)
	hdr.custom_minimum_size.y=60
	vb.add_child(hdr)
	hdr.add_child(MenuArt.badge("compass",50.))

	_menu_title_lbl = Label.new()
	_menu_title_lbl.text = "背包与装备"
	_menu_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_title_lbl.add_theme_font_override("font", _font_bold)
	_menu_title_lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_menu_title_lbl.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	_menu_title_lbl.add_theme_font_size_override("font_size", 28)
	_menu_title_lbl.add_theme_color_override("font_color", COL_GOLD)
	hdr.add_child(_menu_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "关闭返回"
	close_btn.custom_minimum_size = Vector2(150, 48)
	close_btn.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	Gallery.keyface(close_btn,Gallery.GOLD)
	close_btn.pressed.connect(_cancel_dialog)
	hdr.add_child(close_btn)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation",23)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	vb.add_child(body)
	_inventory_card=Control.new()
	_inventory_card.custom_minimum_size=Vector2(260.,355.)
	_inventory_card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_inventory_card.draw.connect(MenuArt.portrait.bind(_inventory_card,self))
	_inventory_card.visible=false
	body.add_child(_inventory_card)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)

	_menu_vbox = VBoxContainer.new()
	_menu_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_menu_vbox)

	_menu_alert_lbl = Label.new()
	_menu_alert_lbl.visible = false
	_menu_alert_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_alert_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu_alert_lbl.add_theme_font_override("font", _font_bold)
	_menu_alert_lbl.add_theme_font_size_override("font_size", 21)
	_menu_alert_lbl.add_theme_color_override("font_color", Color("ff9e85"))
	vb.add_child(_menu_alert_lbl)

	_menu_action_bar = HBoxContainer.new()
	_menu_action_bar.visible = false
	_menu_action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_action_bar.add_theme_constant_override("separation", 20)
	vb.add_child(_menu_action_bar)

	_menu_more_lbl = Label.new()
	_menu_more_lbl.text = "点击任意项立即执行或查看详情"
	_menu_more_lbl.add_theme_font_override("font", _font_semi)
	_menu_more_lbl.add_theme_font_size_override("font_size", 17)
	_menu_more_lbl.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_menu_more_lbl.add_theme_color_override("font_color", COL_MUTED)
	vb.add_child(_menu_more_lbl)

	_pack=Pack.new()
	_menu_overlay.add_child(_pack)
	_pack.install(self)

	_prompt_modal = PromptModal.new()
	_hud_canvas.add_child(_prompt_modal)
	_prompt_modal.install(self)


func _build_death_overlay() -> void:
	_death_overlay=Echo.new()
	_hud_canvas.add_child(_death_overlay)
	_death_overlay.install(self)
	_codex=Codex.new()
	_hud_canvas.add_child(_codex)
	_codex.install(self)


func _open_codex(uid:="",entry_id:=-1)->void:
	if _returning_to_lobby or _codex.visible or _journal.book.is_empty():return
	if not _death_overlay.visible and not (_title_overlay.visible and _startup_available()):return
	_world.play_ui_click()
	_codex.present(uid,entry_id)


func _open_records()->void:
	if not _startup_available() or _journal.pages.is_empty():return
	_world.play_ui_click()
	_death_overlay.open_saved()


func _on_unpack_progress(done: int, total: int) -> void:
	_title_overlay.loading(done, total)
	_title_status_lbl.text = "首次进入，正在准备地牢  %d%%   ·   %d / %d" % [clampi(floori(100.0 * done / maxi(1, total)), 0, 100), done, total]


func _on_core_ready(_port: int) -> void:
	_title_overlay.loading(1, 1)
	_title_status_lbl.text = "正在打开地牢之门…"


func _on_connected_to_core() -> void:
	_refresh_saves_from_disk()
	if _in_startup_menu:
		_title_overlay.ready_to_play()
	elif _title_overlay.preparing:
		_title_overlay.stage(MapKey.say("正在准备角色大厅", "Preparing lobby"))
	else:
		_title_overlay.loading(1, 1)
		_title_status_lbl.text = MapKey.say("正在准备角色大厅…", "Preparing lobby…")


func _on_core_error(reason: String) -> void:
	_title_overlay.fail_load()
	_title_status_lbl.text = "游戏载入失败  " + reason
	_title_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.38, 0.34))


func _startup_available() -> bool:
	return _in_startup_menu and not _in_game and not _is_dead and not _returning_to_lobby and _client.is_core_connected()


func _start_quick_role(role:Dictionary,challenge:Dictionary={}) -> void:
	if not _startup_available():return
	if not challenge.is_empty() and (not Route.valid(challenge.get("code")) or not Journal.memory_ok(challenge.get("memory"))):return
	var fresh:=Origins.vacancy(str(role["name"]),_save_names,_client.save_dir)
	if fresh.is_empty():
		_on_core_error("无法确认存档目录，已停止创建角色。")
		return
	_in_startup_menu=false
	_in_chargen=true
	_chargen_wait_t=0.0
	_last_quick_role=role.duplicate(true)
	_quick_role=role
	_quick_stage="wait_species"
	_new_expedition=true
	_title_overlay.loading(1,1)
	_title_status_lbl.text="正在创建「%s」…" % str(role["title"])
	_world.play_ui_click()
	_challenge_memory={}
	_challenge_code=""
	if not challenge.is_empty():
		_challenge_memory=challenge.memory
		_challenge_code=challenge.code
		_title_status_lbl.text="正在重返这座地牢…"
		if not _route.begin(fresh,challenge.code,_client):_route_failed()
	else:_submit_name(fresh)


func _route_failed()->void:
	_route.reset()
	_in_chargen=false
	_chargen_wait_t=0.0
	_quick_role={}
	_quick_stage=""
	_last_quick_role={}
	_challenge_memory={}
	_challenge_code=""
	_new_expedition=false
	if not _active_ui_stack.is_empty() and _active_ui_stack.back().get("type","") in ["seed-selection","newgame-choice"]:
		_route_issue=true
		_client.send_key(27)
	else:
		_in_startup_menu=true
		_title_overlay.ready_to_play()
		_title_overlay.route_notice()


func _submit_name(id:String)->void:
	_challenge_memory={}
	_challenge_code=""
	_client.send_key(21)
	_client.send_text(id)
	_client.send_key(13)


func _on_continue_save_pressed() -> void:
	if _save_names.is_empty():return
	var id:=str(_save_names[0].name)
	_on_load_specific_save(id,Origins.caption(id))


func _on_custom_newgame_pressed() -> void:
	if not _startup_available():return
	var fresh:=Origins.vacancy("HaokeHero",_save_names,_client.save_dir)
	if fresh.is_empty():
		_on_core_error("无法确认存档目录，已停止创建角色。")
		return
	_in_startup_menu=false
	_in_chargen=true
	_chargen_wait_t=0.0
	_last_quick_role={}
	_quick_stage=""
	_title_overlay.loading(1,1)
	_new_expedition=true
	_title_status_lbl.text="正在展开种族与职业名册…"
	_world.play_ui_click()
	_submit_name(fresh)


func _on_load_specific_save(save_name: String, disp_lbl: String) -> void:
	if not _startup_available():return
	if save_name.is_empty():
		_on_continue_save_pressed()
		return
	if save_name!=save_name.get_file() or not FileAccess.file_exists(_client.save_dir.path_join(save_name+".cs")):
		_refresh_saves_from_disk()
		return
	_in_startup_menu=false
	_last_quick_role={}
	_quick_stage=""
	_title_overlay.loading(1,1)
	_new_expedition=false
	_title_status_lbl.text="正在载入「%s」…" % disp_lbl
	_world.play_ui_click()
	_submit_name(save_name)


func _on_ui_pushed(m: Dictionary) -> void:
	var utype := str(m.get("type", ""))
	_active_ui_stack.append(m)

	if utype=="seed-selection" and not _in_game and not _is_dead and not _returning_to_lobby:
		if not _route.active():
			if not _new_expedition or _challenge_code!="":
				_route_failed()
				return
			_route.random_dialog()
		_route.on_dialog(m)
		return

	if utype == "game-over":
		var body_go := DcssClient._strip_dcss_tags(str(m.get("body", m.get("title", ""))))
		var rsn_go := DcssClient._strip_dcss_tags(str(m.get("reason", "")))
		var exit_go := str(m.get("exit", ""))
		var won_go := bool(m.get("won", false))
		var sc_go := int(m.get("score", 0))
		if _returning_to_lobby:
			_client.send_key(32)
			return
		_enter_game_over(won_go, rsn_go, sc_go, body_go, exit_go, true)
		return

	if utype == "startup-menu":
		var saves_obj = m.get("saves", {})
		var btns: Array = saves_obj.get("buttons", []) if typeof(saves_obj) == TYPE_DICTIONARY else []
		_on_startup_menu_ready(btns)
		return

	if utype == "newgame-choice":
		# Never pick a species after an unconfirmed mode change. A matching
		# name alone cannot prove the native seed dialog was accepted.
		if _route.active() or (_challenge_code!="" and _route.confirmed!=_challenge_code):
			_route_failed()
			return
		_in_startup_menu = false
		_in_chargen = true
		_chargen_wait_t = 0.0
		_new_expedition = true
		var main_items = m.get("main-items", {})
		var btns: Array = main_items.get("buttons", []) if typeof(main_items) == TYPE_DICTIONARY else []

		# 快速 6 职业自动推进（直达真实地牢！）
		if _quick_stage!="":
			var field:="sp_match" if _quick_stage=="wait_species" else ("job_match" if _quick_stage=="wait_job" else "wpn_match")
			var key:=Origins.matching_key(btns,_quick_role.get(field,[]))
			if key>0:
				_quick_stage="wait_job" if field=="sp_match" else ("wait_weapon" if field=="job_match" else "")
				_client.send_key(key)
				return
			# A different core or an unexpected choice must be left to the player.
			_last_quick_role={}
			_quick_stage=""
		_title_overlay.hide()
		_show_outer_menu_modal(m)
		return

	if utype == "newgame-random-combo":
		_in_startup_menu = false
		_in_chargen = true
		_chargen_wait_t = 0.0
		_new_expedition = true
		_title_overlay.hide()
		_show_random_combo_modal(m)
		return

	if _returning_to_lobby:
		if not _saw_exit_reason and utype != "newgame-choice":
			_client.send_key(32)
		return
	if _is_dead:
		return

	if utype=="describe-item" and _pack.open_item(m):return
	# 其他说明类/卷轴类弹窗（如技能说明、怪物检视、物品详情、帮助文档）
	if utype in READERS:
		_show_describe_modal(m)


func _on_ui_state_changed(m: Dictionary) -> void:
	if _route.active():
		if not _active_ui_stack.is_empty() and _active_ui_stack.back().get("type","")=="seed-selection":
			_route.on_state(m,_client)
		return
	if (_returning_to_lobby or _awaiting_startup_after_exit) and _saw_exit_reason:
		if str(m.get("msg", "")) == "ui-state-sync" and bool(m.get("has_focus", false)):
			_on_startup_menu_ready([])
		return
	if _in_game and not _is_dead and _menu_overlay.visible and str(m.get("msg", "")) == "ui-state":
		if not _active_ui_stack.is_empty() and str(_active_ui_stack.back().get("type", "")) == "describe-god":
			var g_prompt := str(m.get("prompt", "")).strip_edges()
			if not g_prompt.is_empty():
				_show_god_abandon_bar(g_prompt)
				return
		if m.has("text"):
			_show_describe_modal(m)


func _refresh_saves_from_disk() -> void:
	if _saves_hbox == null or _client == null or _client.save_dir == "":
		return
	var da := DirAccess.open(_client.save_dir)
	if da == null:
		return
	var names: Array[Dictionary] = []
	da.list_dir_begin()
	var fn := da.get_next()
	while fn != "":
		if not da.current_is_dir() and fn.ends_with(".cs"):
			var nm := fn.substr(0, fn.length() - 3)
			var mtime := FileAccess.get_modified_time(_client.save_dir.path_join(fn))
			names.append({"name": nm, "mtime": mtime})
		fn = da.get_next()
	da.list_dir_end()
	names.sort_custom(func(a, b):
		if a.mtime == b.mtime:
			return a.name < b.name
		return a.mtime > b.mtime)
	_save_names = names
	_render_save_page(0)


func _change_save_page(step: int) -> void:
	if _in_startup_menu and not _returning_to_lobby and _title_overlay.visible:
		_render_save_page(_save_page + step)


func _render_save_page(page: int) -> void:
	var count := _save_names.size()
	var pages := maxi(1, ceili(float(count) / SAVES_PER_PAGE))
	_save_page = clampi(page, 0, pages - 1)
	for ch in _saves_hbox.get_children():
		ch.hide()
		ch.queue_free()
	var start := _save_page * SAVES_PER_PAGE
	for i in range(start, mini(count, start + SAVES_PER_PAGE)):
		var entry:Dictionary = _save_names[i]
		entry["verified"] = MobileCheckpoint.verified(_client.save_dir, entry.name, _journal.live.get(entry.name, {}))
		_title_overlay.add_save(i,entry)
	_title_overlay.set_save_page(_save_page, pages)
	_saves_row.visible = count > 0


func _on_startup_menu_ready(btns: Array) -> void:
	_route.reset()
	_challenge_memory={}
	_challenge_code=""
	var was_returning := _returning_to_lobby or _awaiting_startup_after_exit
	# This is the shared boundary for saved, dead and restarted runs. Only
	# reset the client-side presentation. The core owns the in-game history.
	_log_quiet=false
	_log_fresh=Time.get_ticks_msec()
	_log_lines.clear()
	_log_expanded = false
	_log_rt.scroll_active = false
	_refresh_log_view()
	_in_game = false
	_in_startup_menu = true
	_in_chargen = false
	_chargen_wait_t = 0.0
	_is_dead = false
	_quick_stage=""
	_quick_role={}
	_pack.reset()
	_grimoire.reset()
	_training.reset()
	_rise.reset()
	_trail.reset()
	_lessons.reset()
	_checkpoint.lobby(self)
	_journal.reset()
	_new_expedition=false
	_active_menu={}
	_active_menu_items=[]
	_active_ui_stack.clear()
	_returning_to_lobby = false
	_saw_exit_reason = false
	_awaiting_startup_after_exit = false
	_return_pulse_cd = 0.0
	_turns.reset()
	_input_mode = 0
	_p_state = INITIAL_PLAYER.duplicate(true)
	_last_quick_role = {}
	if _world:
		_world.show()
		_world.hero_can_swim = false
		_world.boot_load = .42
		_world._fury.clear()
		_world._grasp.clear()
		_lbl_fury.hide()
		_world.hero_can_fly = false
	_hurt_alpha = 0.0
	if _hurt_overlay:
		_hurt_overlay.color.a = 0.0
	_last_death_reason = ""
	_last_death_body = ""
	_last_death_exit = ""
	_last_death_score = 0
	_last_death_won = false
	_codex.dismiss()
	_death_overlay.reset()
	_awaiting_report=0.
	_posted_result=false
	if _target_bar:
		_target_bar.visible = false
	if _prompt_bar:
		_prompt_bar.visible = false
	if _world and (was_returning or _world.hero_dead or not _world.cells.is_empty()):
		_world.set_hero_dead(false)
		_world.clear_level()
		_world.current_hero_name = "default"
		_world.set_camera_locked(false)
		_world.set_cam_preset(0, true)
		_sync_cam_buttons()
		_world.set_hero_equipment("", "", -1, false, "", "")
		_world.set_hero_outfit({})
	if _world_overlay:
		_world_overlay.queue_redraw()
	_play_hud.visible = false
	_menu_overlay.visible = false
	_in_crt_menu = false
	_crt_menu_rt = null
	_close_hud_popups()
	_title_overlay.ready_to_play()
	if _route_issue:
		_route_issue=false
		_title_overlay.route_notice()
	_title_status_lbl.add_theme_color_override("font_color", COL_GOLD)

	if not _pending_restart_role.is_empty():
		var r_next := _pending_restart_role
		_pending_restart_role = {}
		_title_overlay.visible = true
		var challenge:=_queued_challenge
		_queued_challenge={}
		call_deferred("_start_quick_role",r_next,challenge)
		return
	if _pending_restart_custom:
		_pending_restart_custom = false
		_refresh_saves_from_disk()
		_title_overlay.visible = true
		call_deferred("_on_custom_newgame_pressed")
		return

	_title_overlay.visible = true
	if not btns.is_empty():
		_save_names.clear()
		for b in btns:
			if typeof(b) != TYPE_DICTIONARY:
				continue
			var raw_lbl := _extract_btn_text(b)
			var low_lbl := raw_lbl.to_lower()
			if raw_lbl == "" or raw_lbl.contains("开始新游戏") or low_lbl.contains("new game") or low_lbl.contains("enter name"):
				continue
			var raw_name := raw_lbl.get_slice(",", 0).strip_edges()
			if not raw_name.is_empty():
				_save_names.append({"name": raw_name, "label": _localize_hero_ids(raw_lbl)})
		if not _save_names.is_empty():
			_render_save_page(0)
			return
	_refresh_saves_from_disk()


const READERS:=["formatted-scroller","describe-generic","describe-monster","describe-item","describe-spell","describe-god","describe-feature-wide","describe-pair"]
const ITEM_LISTS:=["ability","use_item","inventory","actions","spell"]

func _restore_list_after_detail(parent:Dictionary)->void:
	# A parent can be popped or replaced in the same bundle as its child.
	if not _in_game or _is_dead or _returning_to_lobby or not _active_ui_stack.is_empty():return
	if _active_menu.get("tag","")=="inventory" and _input_mode in [2,3,4,5,7,8]:return
	if _active_menu.is_empty() or not is_same(parent,_active_menu) or not _client.is_core_connected():return
	if _active_menu.get("tag","") in ITEM_LISTS and not _active_menu_items.is_empty():_render_active_menu()

func _on_ui_popped() -> void:
	if not _active_ui_stack.is_empty():
		var msg:Dictionary=_active_ui_stack.pop_back()
		if msg.get("type","")=="describe-item" and _pack.item_popped():return
		if msg.get("type","") in READERS and _in_game and not _is_dead and not _returning_to_lobby:
			if _active_ui_stack.is_empty() and _active_menu.get("tag","") in ITEM_LISTS:
				_restore_list_after_detail.call_deferred(_active_menu)
				return
			if not _active_ui_stack.is_empty() and _active_ui_stack.back().get("type","") in READERS:
				_show_describe_modal(_active_ui_stack.back())
				return
	if _active_ui_stack.is_empty() and _training.current():
		_training.restore.call_deferred()
	elif _active_ui_stack.is_empty() and _active_menu.is_empty():
		_menu_overlay.visible = false


func _extract_btn_text(b: Dictionary) -> String:
	if b.has("label") and str(b["label"]) != "":
		return DcssClient._strip_dcss_tags(str(b["label"])).strip_edges()
	var lbls = b.get("labels", [])
	if typeof(lbls) == TYPE_ARRAY and not lbls.is_empty():
		var parts: PackedStringArray = PackedStringArray()
		for it in lbls:
			var t := DcssClient._strip_dcss_tags(str(it)).strip_edges()
			if t != "":
				parts.append(t)
		return "  ".join(parts)
	return DcssClient._strip_dcss_tags(str(b.get("description", "选项"))).strip_edges()


func _on_map_updated(m: Dictionary) -> void:
	if _is_dead or _returning_to_lobby:
		return
	if _in_startup_menu and not _in_chargen:
		return
	var raw_cells = m.get("cells", [])
	if not _in_game:
		if typeof(raw_cells) != TYPE_ARRAY or (raw_cells as Array).is_empty():
			return
		_in_game = true
		_in_startup_menu = false
		_in_chargen = false
		_chargen_wait_t = 0.0
		_world.show()
		_quick_stage = ""
		_title_overlay.visible = false
		_menu_overlay.visible = false
		if _death_overlay:
			_death_overlay.visible = false
		_play_hud.visible = true
		_turns.mode_changed(_input_mode)
	if bool(m.get("clear", false)):
		_atlas.dismiss()
		_turns.release_all()
		_warned_danger_ids.clear()
		if _danger_banner:
			_danger_banner.visible = false
	_world.apply_map_msg(m)
	_refresh_context_button()
	_refresh_target_info_bar()
	_check_fp_danger_alert()
	_minimap_dirty = true
	if _journal.active() and not raw_cells.is_empty():
		_journal.capture(_p_state,_world,true,_input_mode!=1)
		_show_journal_alerts()


func _show_journal_alerts()->void:
	if _world and _world._relic.awaiting_impact():return
	_trail.revisit()
	for msg in _journal.alerts():
		_trail.notice(msg[0],msg[1],msg[2],msg[3] if msg.size()>3 else {})


func _on_player_updated(m: Dictionary) -> void:
	if _returning_to_lobby or (_in_startup_menu and not _in_chargen):return
	if _is_dead:
		# DCSS can send its final hp AFTER game_over and disclose all items
		# in this packet. Keep hp/turn only, never show posthumous discoveries.
		if _last_death_exit in ["death","dead"] and not _posted_result:
			if m.has("hp"):_p_state.hp=int(m.hp)
			if m.has("turn"):_p_state.turn=int(m.turn)
			_journal.stat(_p_state)
		return
	var first_identity := m.has("name") and str(_p_state.name).is_empty()
	for k in ["name", "species", "title", "god", "piety_rank", "penance", "poison_survival", "adjusted_noise", "lives", "hp", "hp_max", "mp", "mp_max", "ac", "ev", "sh", "str", "int", "dex", "xl", "progress", "gold", "place", "depth", "turn", "haoke_species_en", "haoke_weapon", "haoke_weapon_cls", "haoke_weapon_ranged", "haoke_weapon_reach", "haoke_shield", "haoke_runes", "haoke_orb", "haoke_dead", "haoke_swim", "haoke_fly", "weapon_index", "offhand_index", "branch_code", "quiver_item", "quiver_available"]:
		if m.has(k):
			_p_state[k] = m[k]
	if m.has("depth") or m.has("branch_code"):
		_trail.place_changed()
		_lessons.update_floor()
	if m.has("haoke_res") and typeof(m["haoke_res"]) == TYPE_ARRAY:
		_p_state["haoke_res"] = m["haoke_res"]
	if m.has("haoke_spells") and typeof(m["haoke_spells"]) == TYPE_ARRAY:
		if _in_game and _journal.active() and not first_identity and int(_p_state.hp)>0 and _p_state.name==_journal.run.name:
			_trail.learned(_p_state["haoke_spells"],m["haoke_spells"])
		_p_state["haoke_spells"] = m["haoke_spells"]
	if m.has("name"):
		_world.current_hero_name = str(m["name"])
		if first_identity:
			var nm := str(m["name"])
			if _view_by_hero.has(nm):
				var view: Vector2i = _view_by_hero[nm]
				_view_by_hero.erase(nm)
				_world.set_cam_preset(view.x, true)
				_world.set_camera_locked(view.y != 0)
				_sync_cam_buttons()
			if _last_quick_role.is_empty() and not _new_expedition:
				var preset:=int(_journal.live.get(nm,{}).get("role",Origins.index(nm)))
				if preset>=0:_last_quick_role=QUICK_ROLES[preset].duplicate(true)
	if m.has("ac"):
		_world.boot_load=clampf((float(_p_state["ac"])-1.0)/6.0,.0,1.)
	if m.has("haoke_swim"):
		_world.hero_can_swim = int(_p_state.get("haoke_swim", 0)) != 0
	if m.has("haoke_fly"):
		_world.hero_can_fly = int(_p_state.get("haoke_fly", 0)) != 0
	if m.has("haoke_species_en") or m.has("species"):
		_world.set_hero_species(str(_p_state.get("haoke_species_en", "")), str(_p_state.get("species", "")),Origins.index(str(_last_quick_role.get("name","")))==3)
	if m.has("haoke_weapon") or m.has("haoke_weapon_cls") or m.has("haoke_weapon_ranged") or m.has("haoke_shield"):
		_world.set_hero_equipment(
			str(_p_state.get("haoke_weapon", "")), "",
			int(_p_state.get("haoke_weapon_cls", -1)),
			int(_p_state.get("haoke_weapon_ranged", 0)) != 0,
			str(_p_state.get("haoke_shield", "")), ""
		)
	if m.get("haoke_outfit") is Dictionary:
		_p_state.haoke_outfit=m.haoke_outfit.duplicate()
		_world.set_hero_outfit(_p_state.haoke_outfit)
	if m.has("abs_pos") and not _is_dead:
		var ap = m["abs_pos"]
		if typeof(ap) == TYPE_ARRAY and ap.size() >= 2:
			_world.set_hero_grid(int(ap[0]), int(ap[1]))
	if m.has("status") and typeof(m["status"]) == TYPE_ARRAY:
		_p_state["statuses"] = m["status"]
		var live:=_in_game and _journal.active() and not first_identity and not _returning_to_lobby and not _is_dead and int(_p_state.hp)>0 and str(_p_state.name)==str(_journal.run.name)
		_world._fury.sync(_p_state.statuses,live)
		_world._grasp.sync(_p_state.statuses,live)
	var before:={}
	var gear_added:=false
	if m.has("inv") and typeof(m["inv"]) == TYPE_DICTIONARY:
		if _journal.active() and not first_identity:before=Gear.gear_set(_p_state.inv)
		var inv_d: Dictionary = _p_state["inv"]
		for sk in m["inv"].keys():
			var item_patch = m["inv"][sk]
			if typeof(item_patch) == TYPE_DICTIONARY:
				if int(item_patch.get("quantity", 1)) == 0:
					inv_d.erase(sk)
				else:
					if not inv_d.has(sk) and int(item_patch.get("base_type",-1)) in [0,2,6,9]:gear_added=true
					var cur: Dictionary = inv_d.get(sk, {})
					for ik in item_patch.keys():
						cur[ik] = item_patch[ik]
					inv_d[sk] = cur

	if m.has("weapon_index") or m.has("inv") or m.has("haoke_weapon") or m.has("haoke_species_en") or m.has("species"):
		_world.set_held_sheen(_p_state.inv.get(str(int(_p_state.weapon_index)),{}))
	if first_identity and not str(_p_state.name).is_empty():
		var origin_id:=Origins.index(str(_last_quick_role.get("name","")))
		var previous:Dictionary = _journal.live.get(_p_state.name, {})
		if not _new_expedition and previous.get("species") == _p_state.species and int(previous.get("turn", -1)) > int(_p_state.turn):
			_append_hud_note("已读入第 %d 回合的存档。手记中的第 %d 回合未写入存档。" % [int(_p_state.turn), int(previous.turn)])
		_checkpoint.begin(int(_p_state.turn))
		_journal.begin(_p_state,origin_id,_new_expedition,_world._hero_species_key,_challenge_memory)
		_lessons.begin(_new_expedition,not _challenge_memory.is_empty())
		_challenge_memory={}
		_challenge_code=""
	elif _journal.active():
		_journal.stat(_p_state)
		_rise.on_player(_p_state,m)
		if m.has("inv"):_journal.note_kit(_p_state.inv)
		if gear_added and int(_p_state.hp)>0 and int(_p_state.turn)>0:
			_trail.gains(before,_p_state.inv)
		if _in_game and _input_mode==1:
			_journal.capture(_p_state,_world)
			_show_journal_alerts()
	_refresh_hero_hud()
	_refresh_context_button()
	if _in_game and not _returning_to_lobby:
		var dead_flag := int(_p_state.get("haoke_dead", 0)) != 0
		# A character may have another life pending at zero HP.
		if dead_flag:
			_enter_game_over(false, "", 0, "", "death")


func _refresh_hero_hud() -> void:
	var sp := str(_p_state["species"])
	var tt := str(_p_state["title"])
	var pl := str(_p_state["place"])
	if pl == "主地牢" or pl == "Dungeon":
		pl = "地牢"
	var dp := int(_p_state["depth"])
	var place_txt := ("%s · 第%d层" % [pl, dp]) if dp > 0 else pl
	_lbl_hero_hdr.text = "%s %s  |  %s" % [sp, tt, place_txt]
	if _status_crest and _world:
		_status_crest.set_hero(_world._hero_species_key,int(_p_state.xl),int(_p_state.progress),int(_journal.run.get("role",-1)))

	var hp := int(_p_state["hp"])
	var hpm := maxi(1, int(_p_state["hp_max"]))
	var ps := int(_p_state.get("poison_survival", -1))
	_hp_bar.max_value = hpm
	_hp_bar.value = hp
	if _hp_poison_bar:
		if ps >= 0 and ps < hp and hp > 0:
			_hp_poison_bar.anchor_left = clampf(float(ps) / float(hpm), 0.0, 1.0)
			_hp_poison_bar.anchor_right = clampf(float(hp) / float(hpm), 0.0, 1.0)
			_hp_poison_bar.color = Color(0.26, 0.96, 0.24, 0.94) if ps == 0 else Color(0.24, 0.80, 0.30, 0.82)
			_hp_poison_bar.visible = true
			_hp_lbl.text = ("生命 %d / %d (毒死!)" % [hp, hpm]) if ps == 0 else ("生命 %d / %d → %d" % [hp, hpm, ps])
		else:
			_hp_poison_bar.visible = false
			_hp_lbl.text = "生命 %d / %d" % [hp, hpm]
	else:
		_hp_lbl.text = "生命 %d / %d" % [hp, hpm]

	var mp := int(_p_state["mp"])
	var mpm := maxi(1, int(_p_state["mp_max"]))
	_mp_bar.max_value = mpm
	_mp_bar.value = mp
	_mp_lbl.text = "魔力 %d / %d" % [mp, mpm]

	var fury=_world._fury
	var grip:int=_world._grasp.state
	_lbl_fury.text=fury.caption()
	var tone:=Color("ff9860") if fury.phase==fury.RUSH else (Color("ffc84f") if fury.phase==fury.FADING else Color("92c9f8"))
	if grip>0:
		_lbl_fury.text=_world._grasp.LABELS[grip]+"　·　等待也可能受伤"
		if fury.active():_lbl_fury.text+="　·　"+("狂暴中" if fury.phase==fury.RUSH else "狂暴将尽")
		elif fury.phase==fury.SPENT:_lbl_fury.text+="　·　"+("迟缓" if fury.slowed else "狂暴冷却")
		tone=Color("ff9985")
	_lbl_fury.visible=not _lbl_fury.text.is_empty()
	if _lbl_fury.visible:
		_lbl_fury.add_theme_color_override("font_color",tone)
	var st_tags := ""
	for st in _p_state["statuses"]:
		if typeof(st) == TYPE_DICTIONARY:
			var t := _localize_hero_ids(_words.status_word(str(st.get("light",st.get("text","")))))
			if str(st.get("light","")) in ["Berserk","-Berserk","Constr"]:continue
			if fury.phase==fury.SPENT and str(st.get("light",""))=="Slow":continue
			if not t.is_empty() and t.length()<22 and t.unicode_at(0)<128:
				var zh:=_creature_zh(t)
				if zh!="":t=zh
			if t != "":
				st_tags += "  [%s]" % t
	var runes := int(_p_state.get("haoke_runes", 0))
	var orb := int(_p_state.get("haoke_orb", 0))
	var obj_txt := ""
	if runes > 0:
		obj_txt += "   符文 %d" % runes
	if orb > 0:
		obj_txt += "   ★佐特宝珠"
	_lbl_hero_stats.text = "护甲 %d    闪避 %d    格挡 %d    金币 %d%s%s" % [
		int(_p_state["ac"]), int(_p_state["ev"]), int(_p_state["sh"]),
		int(_p_state["gold"]), obj_txt, st_tags
	]
	var hp_size:=15 if _hp_lbl.text.length()>=17 else 17
	if _hp_lbl.get_theme_font_size("font_size")!=hp_size:_hp_lbl.add_theme_font_size_override("font_size",hp_size)
	if _lbl_hero_meta:
		var parts: PackedStringArray = PackedStringArray()
		if int(_p_state.progress)>0:parts.append("经验 %d%%" % int(_p_state.progress))
		var god_s := _localize_hero_ids(str(_p_state.get("god", "")).strip_edges())
		if god_s != "":
			var pr := clampi(int(_p_state.get("piety_rank", 0)), 0, 6)
			var stars := "★".repeat(pr) + "☆".repeat(6 - pr)
			var pen := " (受罚)" if int(_p_state.get("penance", 0)) != 0 else ""
			parts.append("信仰 %s %s%s" % [god_s, stars, pen])
		var lives_n := int(_p_state.get("lives", 0))
		if lives_n > 0:
			parts.append("余命 %d" % lives_n)
		var res_arr = _p_state.get("haoke_res", [])
		if typeof(res_arr) == TYPE_ARRAY and (res_arr as Array).size() >= 8:
			var ra: Array = res_arr as Array
			var r_parts: PackedStringArray = PackedStringArray()
			var r_defs := [["火", int(ra[0])], ["冰", int(ra[1])], ["电", int(ra[3])], ["负", int(ra[4])]]
			for rd in r_defs:
				var rv := int(rd[1])
				if rv > 0:
					r_parts.append("%s%s" % [str(rd[0]), "+".repeat(mini(3, rv))])
				elif rv < 0:
					r_parts.append("%s-" % str(rd[0]))
			if int(ra[2]) > 0:
				r_parts.append("毒免")
			if int(ra[5]) > 0:
				r_parts.append("酸抗")
			var wlp := int(ra[6])
			if wlp >= 2:
				r_parts.append("意%s" % "+".repeat(mini(5, wlp)))
			if int(ra[7]) > 0:
				r_parts.append("破隐")
			if not r_parts.is_empty():
				parts.append(" ".join(r_parts))
		var nz := int(_p_state.get("adjusted_noise", 0))
		if nz >= 6:
			parts.append("声响大")
		if parts.is_empty():
			_lbl_hero_meta.visible = false
		else:
			_lbl_hero_meta.text = "  ·  ".join(parts)
			_lbl_hero_meta.visible = true


func _is_pickable_item(hi: Variant) -> bool:
	return hi is Dictionary and not Dungeon3DWorld._is_remains(hi)


func _refresh_context_button() -> void:
	_turns.context()


var _loc_segments:Dictionary={}
var _loc_rules_compiled: Array = []
var _loc_cjk_space_re: RegEx = null
var _loc_article_re: RegEx = null


func _ensure_loc_rules() -> void:
	if not _loc_rules_compiled.is_empty():
		return
	_loc_cjk_space_re = RegEx.new()
	_loc_cjk_space_re.compile("([\\x{4e00}-\\x{9fff}]) ([\\x{4e00}-\\x{9fff}])")
	_loc_article_re = RegEx.new()
	_loc_article_re.compile("(?i)(?<![A-Za-z])(?:an?|the)\\s+(?=[\\x{4e00}-\\x{9fff}]|\\+[0-9])")
	# 完整覆盖 DCSS 0.34.1 item-name.cc 全部药水/卷轴/魔杖/戒指/护符/法杖随机外观词、尸体词与常见残留英文（严格词边界匹配，不破坏任何标签）
	const PHRASE_MAP := [
		["berserk rage之药水", "狂暴药水"], ["heal wounds之药水", "疗伤药水"],
		["enlightenment之药水", "启迪药水"], ["lignification之药水", "树化药水"],
		["cancellation之药水", "净化药水"], ["invisibility之药水", "隐身药水"],
		["resistance之药水", "抗性药水"], ["brilliance之药水", "睿智药水"],
		["attraction之药水", "吸引药水"], ["experience之药水", "经验药水"],
		["moonshine之药水", "月光酒"], ["ambrosia之药水", "琼浆药水"],
		["mutation之药水", "突变药水"], ["curing之药水", "治愈药水"],
		["haste之药水", "加速药水"], ["might之药水", "力量药水"],
		["magic之药水", "魔力药水"],
		["berserk rage", "狂暴"], ["heal wounds", "疗伤"],
		["enchant weapon之卷轴", "武器附魔卷轴"], ["enchant armour之卷轴", "护甲附魔卷轴"],
		["teleportation之卷轴", "传送卷轴"], ["vulnerability之卷轴", "脆弱卷轴"],
		["brand weapon之卷轴", "武器烙印卷轴"], ["acquirement之卷轴", "祈愿卷轴"],
		["butterflies之卷轴", "幻蝶卷轴"], ["immolation之卷轴", "献祭卷轴"],
		["revelation之卷轴", "洞察卷轴"], ["summoning之卷轴", "召唤卷轴"],
		["identify之卷轴", "鉴定卷轴"], ["blinking之卷轴", "瞬移卷轴"],
		["silence之卷轴", "沉默卷轴"], ["torment之卷轴", "折磨卷轴"],
		["amnesia之卷轴", "遗忘卷轴"], ["poison之卷轴", "剧毒卷轴"],
		["noise之卷轴", "噪音卷轴"], ["fear之卷轴", "恐惧卷轴"], ["fog之卷轴", "迷雾卷轴"],
		["kneel at了", "跪拜于"], ["kneel at", "跪拜于"],
		["potions of heal wounds", "疗伤药水"], ["potion of heal wounds", "疗伤药水"],
		["potions of berserk rage", "狂暴药水"], ["potion of berserk rage", "狂暴药水"],
		["potions of enlightenment", "启迪药水"], ["potion of enlightenment", "启迪药水"],
		["potions of lignification", "树化药水"], ["potion of lignification", "树化药水"],
		["potions of cancellation", "净化药水"], ["potion of cancellation", "净化药水"],
		["potions of invisibility", "隐身药水"], ["potion of invisibility", "隐身药水"],
		["potions of resistance", "抗性药水"], ["potion of resistance", "抗性药水"],
		["potions of brilliance", "睿智药水"], ["potion of brilliance", "睿智药水"],
		["potions of attraction", "吸引药水"], ["potion of attraction", "吸引药水"],
		["potions of experience", "经验药水"], ["potion of experience", "经验药水"],
		["potions of moonshine", "月光酒"], ["potion of moonshine", "月光酒"],
		["potions of ambrosia", "琼浆药水"], ["potion of ambrosia", "琼浆药水"],
		["potions of mutation", "突变药水"], ["potion of mutation", "突变药水"],
		["potions of curing", "治愈药水"], ["potion of curing", "治愈药水"],
		["potions of haste", "加速药水"], ["potion of haste", "加速药水"],
		["potions of might", "力量药水"], ["potion of might", "力量药水"],
		["potions of magic", "魔力药水"], ["potion of magic", "魔力药水"],
		["药水 of moonshine", "月光酒"], ["药水 of experience", "经验药水"],
		["药水 of berserk rage", "狂暴药水"], ["药水 of heal wounds", "疗伤药水"],
		["药水 of enlightenment", "启迪药水"], ["药水 of lignification", "树化药水"],
		["药水 of cancellation", "净化药水"], ["药水 of invisibility", "隐身药水"],
		["药水 of resistance", "抗性药水"], ["药水 of brilliance", "睿智药水"],
		["药水 of attraction", "吸引药水"], ["药水 of ambrosia", "琼浆药水"],
		["药水 of mutation", "突变药水"], ["药水 of curing", "治愈药水"],
		["药水 of haste", "加速药水"], ["药水 of might", "力量药水"],
		["药水 of magic", "魔力药水"],
		["scrolls of enchant weapon", "武器附魔卷轴"], ["scroll of enchant weapon", "武器附魔卷轴"],
		["scrolls of enchant armour", "护甲附魔卷轴"], ["scroll of enchant armour", "护甲附魔卷轴"],
		["scrolls of teleportation", "传送卷轴"], ["scroll of teleportation", "传送卷轴"],
		["scrolls of vulnerability", "脆弱卷轴"], ["scroll of vulnerability", "脆弱卷轴"],
		["scrolls of brand weapon", "武器烙印卷轴"], ["scroll of brand weapon", "武器烙印卷轴"],
		["scrolls of acquirement", "祈愿卷轴"], ["scroll of acquirement", "祈愿卷轴"],
		["scrolls of butterflies", "幻蝶卷轴"], ["scroll of butterflies", "幻蝶卷轴"],
		["scrolls of immolation", "献祭卷轴"], ["scroll of immolation", "献祭卷轴"],
		["scrolls of revelation", "洞察卷轴"], ["scroll of revelation", "洞察卷轴"],
		["scrolls of summoning", "召唤卷轴"], ["scroll of summoning", "召唤卷轴"],
		["scrolls of identify", "鉴定卷轴"], ["scroll of identify", "鉴定卷轴"],
		["scrolls of blinking", "瞬移卷轴"], ["scroll of blinking", "瞬移卷轴"],
		["scrolls of silence", "沉默卷轴"], ["scroll of silence", "沉默卷轴"],
		["scrolls of torment", "折磨卷轴"], ["scroll of torment", "折磨卷轴"],
		["scrolls of amnesia", "遗忘卷轴"], ["scroll of amnesia", "遗忘卷轴"],
		["scrolls of poison", "剧毒卷轴"], ["scroll of poison", "剧毒卷轴"],
		["scrolls of noise", "噪音卷轴"], ["scroll of noise", "噪音卷轴"],
		["scrolls of fear", "恐惧卷轴"], ["scroll of fear", "恐惧卷轴"],
		["scrolls of fog", "迷雾卷轴"], ["scroll of fog", "迷雾卷轴"],
		["amulet of the acrobat", "杂技护身符"],
		["amulet of magic regeneration", "魔力再生护身符"],
		["amulet of wildshape", "野性变身护身符"],
		["amulet of chemistry", "炼金护身符"],
		["amulet of dissipation", "消散护身符"],
		["granted powers:", "神赐权能："],
		["(cost)", "（消耗）"],
		["embroidered", "绣纹"], ["dyed", "染色"],
		["moonshine", "月光酒"], ["experience", "经验"],
		["lignification", "树化"], ["enlightenment", "启迪"],
		["cancellation", "净化"], ["invisibility", "隐身"],
		["brilliance", "睿智"], ["attraction", "吸引"],
		["ambrosia", "琼浆"], ["mutation", "突变"],
		["resistance", "抗性"], ["wildshape", "野性变身"],
		["chemistry", "炼金"], ["dissipation", "消散"], ["amnesia", "遗忘"],
		["you aren't carrying any items that you can evoke.", "你身上没有可激发的魔杖或奇物。"],
		["you aren't carrying anything.", "你身上没有携带任何物品。"],
		["you don't have any abilities.", "你目前没有任何可用能力。"],
		["search for what [? for help]?", "要搜索什么物品或地点？（输入 ? 查看帮助）"],
		["search for what?", "要搜索什么物品或地点？"],
		["search for what", "要搜索什么"],
		["inscribe with what?", "要为该物品写上什么铭文？"],
		["enter note:", "请输入笔记内容："],
		["how many?", "请输入数量："],
		["enter quantity", "请输入数量"],
		["choose a new name", "请输入新名称"],
		["you are not religious.", "你目前尚未信仰任何神明。"],
		["you don't know any spells.", "你目前尚未学会任何法术。"],
		["done exploring.", "探索完成。"],
		["done waiting.", "等待结束。"],
		["okay, then.", "好的。"],
		["shift-dir - straight line", ""],
		["press: ? - help,", ""],
		["press: ? - help", ""],
		["q - 选择 action", ""],
		["选择 action", ""],
		["(weapon in hand)", "（手持）"],
		["(around neck)", "（颈部）"],
		["(left hand)", "（左手）"],
		["(right hand)", "（右手）"],
		["(quivered)", "（已备箭）"],
		["(melded)", "（融合）"],
		["(worn)", "（已穿戴）"],
		["dungeon overview and level annotations", "地牢总览与楼层标注"],
		["executioner's axe", "处刑巨斧"],
		["triple crossbow", "三联弩"],
		["triple sword", "三刃剑"],
		["double sword", "双刃剑"],
		["quarterstaff", "长棍"],
		["hand cannon", "手炮"],
		["demon blade", "魔刃"],
		["quick blade", "迅捷之刃"],
		["morningstar", "晨星锤"],
		["eveningstar", "暮星锤"],
		["short sword", "短剑"],
		["long sword", "长剑"],
		["great mace", "巨锤"],
		["battleaxe", "巨斧"],
		["broad axe", "阔斧"],
		["shortbow", "短弓"],
		["longbow", "长弓"],
		["crossbow", "十字弩"],
		["arbalest", "重弩"],
		["hand axe", "手斧"],
		["war axe", "战斧"],
		["scimitar", "弯刀"],
		["lajatang", "半月杖"],
		["bardiche", "长斧"],
		["halberd", "戟"],
		["trident", "三叉戟"],
		["rapier", "细剑"],
		["glaive", "长刀"],
		["dagger", "匕首"],
		["spear", "长矛"],
		["flail", "连枷"],
		["sling", "投石索"],
		["whip", "长鞭"],
		["mace", "钉头锤"],
		["club", "木棒"],
		["tower shield", "塔盾"],
		["kite shield", "鸢盾"],
		["buckler", "小圆盾"],
		["fire:", "瞄准发射："],
		["the shining one", "光明之神"],
		["nemelex xobeh", "涅墨勒克斯"],
		["kikubaaqudgha", "基库巴库德加"],
		["hepliaklqana", "赫普利亚克纳"],
		["cheibriados", "切布里亚多斯"],
		["yredelemnul", "伊雷德莱姆努"],
		["ashenzari", "阿什扎里"],
		["dithmenos", "迪斯梅诺斯"],
		["elyvilon", "艾莉薇隆"],
		["sif muna", "希芙穆娜"],
		["wu jian", "无间议会"],
		["okawaru", "奥卡瓦鲁"],
		["vehumet", "维胡梅特"],
		["makhleb", "马克勒布"],
		["uskayaw", "乌斯卡尧"],
		["beogh", "贝奥格"],
		["fedhas", "费达斯"],
		["qazlal", "卡兹拉尔"],
		["gozag", "戈扎格"],
		["jiyva", "吉瓦"],
		["lugonu", "卢戈努"],
		["ignis", "伊格尼斯"],
		["trog", "特罗格"],
		["xom", "佐姆"],
		["zin", "辛"],
		["ru", "鲁"],
		["ecumenical temple", "普世神庙"],
		["orcish mines", "兽人矿洞"],
		["elven halls", "精灵大厅"],
		["lair of beasts", "野兽巢穴"],
		["swamp", "沼泽"],
		["shoals", "浅滩"],
		["snake pit", "蛇窟"],
		["spider nest", "蛛巢"],
		["slime pits", "史莱姆坑"],
		["vaults", "宝库"],
		["crypt", "地穴"],
		["tomb", "古墓"],
		["depths", "深层"],
		["realm of zot", "佐特领域"],
		["vestibule of hell", "地狱前厅"],
		["pandemonium", "万魔殿"],
		["tartarus", "塔耳塔洛斯"],
		["gehenna", "欣嫩子谷"],
		["cocytus", "科赛特斯"],
		["iron city of dis", "迪斯铁城"],
		["abyss", "深渊"],
		["bazaar", "集市"],
		["sewer", "下水道"],
		["ossuary", "藏骨堂"],
		["bailey", "堡垒"],
		["ice cave", "冰洞"],
		["volcano", "火山"],
		["wizlab", "法师秘境"],
		["desolation of salt", "盐荒"],
		["gauntlet", "试炼场"],
		["necropolis", "亡灵城"],
		["dungeon", "地牢"],
		["constricted", "缠绕"],
		["dangerous", "高危"],
		["wandering", "游荡"],
		["paralysed", "麻痹"],
		["poisoned", "中毒"],
		["confused", "混乱"],
		["friendly", "友方"],
		["invisible", "隐形"],
		["corroded", "腐蚀"],
		["silenced", "沉默"],
		["fleeing", "逃跑"],
		["unaware", "未察觉"],
		["neutral", "中立"],
		["You continue putting on your ", "你继续穿戴"],
		["You continue removing your ", "你继续脱下"],
		["berserk", "狂暴"],
		["asleep", "沉睡"],
		["unsafe", "有风险"],
		["slowed", "减速"],
		["hasted", "加速"],
		["netted", "被网住"],
		["webbed", "被蛛网困住"],
		["gained", "获得"],
		["safe", "安全"],
		["amulet of guardian spirit", "守护灵护身符"],
		["amulet of regeneration", "再生护身符"],
		["amulet of reflection", "反射护身符"],
		["amulet of faith", "信仰护身符"],
		["amulet of magic regeneration", "魔力再生护身符"],
		["amulet of vitality", "活力护身符"],
		["amulet of wild magic", "狂野魔法护身符"],
		["ring of protection from fire", "抗火戒指"],
		["ring of protection from cold", "抗寒戒指"],
		["ring of positive energy", "正能量戒指"],
		["ring of resist corrosion", "抗腐蚀戒指"],
		["ring of see invisible", "识破隐形戒指"],
		["ring of flight", "飞行戒指"],
		["ring of poison resistance", "抗毒戒指"],
		["ring of magical power", "魔力戒指"],
		["ring of wizardry", "巫术戒指"],
		["ring of willpower", "意志戒指"],
		["ring of stealth", "潜行戒指"],
		["ring of slaying", "杀戮戒指"],
		["ring of protection", "防护戒指"],
		["ring of evasion", "闪避戒指"],
		["ring of strength", "力量戒指"],
		["ring of intelligence", "智力戒指"],
		["ring of dexterity", "敏捷戒指"],
		["ring of ice", "寒冰戒指"],
		["ring of fire", "烈焰戒指"],
		["the acrobat", "杂技"],
		["护身符之杂技", "杂技护身符"],
		["guardian spirit", "守护灵"],
		["regeneration", "再生"],
		["reflection", "反射"],
		["decaying skeleton", "腐朽骸骨"],
		["things that are here:", "此处地面物品："],
		["there is", "此处有"],
		["open了the door", "推开了门"],
		["the door", "木门"],
		["chunks of flesh", "肉块"],
		["chunk of flesh", "肉块"],
		["gold pieces", "枚金币"],
		["gold piece", "枚金币"],
		["lapis lazuli", "青金石"],
		["throwing nets", "捕网"],
		["throwing net", "捕网"],
		["large rocks", "巨石"],
		["large rock", "巨石"],
		["leather armour", "皮甲"],
		["ring mail", "环甲"],
		["scale mail", "鳞甲"],
		["chain mail", "锁子甲"],
		["plate armour", "板甲"],
		["unidentified", "未鉴定"],
		["uncursed", "未诅咒"],
		["enchanted", "附魔"],
		["labelled", "铭刻"],
		["(curse)", "（诅咒）"],
		["(inert)", "（耗尽）"],
		["corpses", "尸体"],
		["corpse", "尸体"],
		["skeletons", "骸骨"],
		["skeleton", "骸骨"],
		["emulsified", "乳浊"], ["sedimented", "沉淀"], ["fluorescent", "荧光"],
		["triangular", "三角"], ["tourmaline", "碧玺"], ["malachite", "孔雀石"],
		["blackened", "熏黑"], ["encrusted", "嵌饰"], ["scratched", "划痕"],
		["sharpened", "锋锐"], ["inscribed", "铭文"], ["tarnished", "晦暗"],
		["zirconium", "锆石"], ["moonstone", "月长石"], ["soapstone", "皂石"],
		["cabochon", "凸圆宝石"], ["amethyst", "紫水晶色"], ["sapphire", "蓝宝石"],
		["platinum", "秘银"], ["obsidian", "黑曜石"], ["polished", "抛光"],
		["jewelled", "镶宝"], ["jeweled", "镶宝"], ["bubbling", "冒泡"],
		["metallic", "金属光泽"], ["coppery", "红铜色"], ["silvery", "银白色"],
		["filigree", "银丝镂空"], ["emerald", "祖母绿"], ["peridot", "橄榄石"],
		["diamond", "钻石"], ["citrine", "黄水晶"], ["granite", "花岗岩"],
		["twisted", "扭纹"], ["glowing", "微光"], ["viscous", "粘稠"],
		["tapered", "锥形"], ["crooked", "弯曲"], ["tubular", "管状"],
		["notched", "缺口"], ["knobbly", "节疤"], ["gnarled", "盘结"],
		["smoking", "冒烟"], ["cursed", "受诅咒的"], ["spiked", "带刺"],
		["ornate", "华丽"], ["etched", "雕纹"], ["curved", "弧形"],
		["forked", "分叉"], ["dented", "凹陷"], ["square", "方形"],
		["fuming", "冒烟"], ["gluggy", "浓稠"], ["golden", "镀金"],
		["silver", "白银"], ["bronze", "青铜"], ["copper", "红铜"],
		["wooden", "木制"], ["marble", "大理石"], ["garnet", "石榴石"],
		["jasper", "碧玉"], ["gilded", "鎏金"], ["purple", "紫色"],
		["orange", "橙色"], ["yellow", "黄色"], ["clear", "清澈"],
		["fizzy", "气泡"], ["lumpy", "块状"], ["smoky", "烟雾"],
		["murky", "浑浊"], ["slimy", "黏滑"], ["runed", "符文"],
		["thick", "厚重"], ["shiny", "亮泽"], ["small", "小巧"],
		["large", "硕大"], ["short", "短柄"], ["weird", "奇异"],
		["crude", "粗制"], ["ivory", "象牙"], ["brass", "黄铜"],
		["steel", "精钢"], ["agate", "玛瑙"], ["glass", "琉璃"],
		["pearl", "珍珠"], ["coral", "珊瑚"], ["cameo", "浮雕"],
		["beryl", "绿柱石"], ["brown", "褐色"], ["green", "绿色"],
		["black", "黑色"], ["white", "白色"], ["oily", "油状"],
		["thin", "纤细"], ["dull", "暗哑"], ["worn", "陈旧"],
		["long", "长柄"], ["tiny", "微小"], ["dark", "深暗"],
		["inky", "墨黑色"], ["puce", "暗紫褐"], ["ruby", "红宝石"],
		["grey", "灰色"], ["gray", "灰色"], ["pink", "粉色"],
		["blue", "蓝色"], ["cyan", "青色"], ["iron", "黑铁"],
		["gold", "黄金"], ["jade", "翠玉"], ["bone", "白骨"],
		["opal", "蛋白石"], ["onyx", "缟玛瑙"], ["lead", "铅制"],
		["pewter", "锡制"], ["red", "红色"],
		["potions", "药水"], ["potion", "药水"],
		["scrolls", "卷轴"], ["scroll", "卷轴"],
		["amulets", "护身符"], ["amulet", "护身符"],
		["rings", "戒指"], ["ring", "戒指"],
		["wands", "魔杖"], ["wand", "魔杖"],
		["staves", "法杖"], ["staff", "法杖"],
		["javelins", "标枪"], ["javelin", "标枪"],
		["boomerangs", "回旋镖"], ["boomerang", "回旋镖"],
		["darts", "吹箭"], ["dart", "吹箭"],
		["stones", "石子"], ["stone", "石子"],
		["armour", "护甲"], ["shield", "盾牌"], ["helmet", "头盔"],
		["cloak", "斗篷"], ["gloves", "手套"], ["boots", "长靴"], ["robe", "长袍"],
		["open", "打开"], ["of", "之"],
	]
	for pair in PHRASE_MAP:
		var pat_raw: String = pair[0]
		if pat_raw.is_empty():
			continue
		var esc := pat_raw.replace("\\", "\\\\").replace(".", "\\.").replace("?", "\\?").replace("+", "\\+").replace("*", "\\*").replace("(", "\\(").replace(")", "\\)").replace("[", "\\[").replace("]", "\\]").replace("$", "\\$").replace("^", "\\^").replace("|", "\\|").replace(" ", "\\s+")
		var c0 := pat_raw.unicode_at(0)
		var c1 := pat_raw.unicode_at(pat_raw.length() - 1)
		var pre := "(?<![A-Za-z])" if ((c0 >= 65 and c0 <= 90) or (c0 >= 97 and c0 <= 122)) else ""
		var suf := "(?![A-Za-z])" if ((c1 >= 65 and c1 <= 90) or (c1 >= 97 and c1 <= 122)) else ""
		var re := RegEx.new()
		re.compile("(?i)" + pre + esc + suf)
		_loc_rules_compiled.append([re, pair[1]])


func _localize_plain_segment(seg: String) -> String:
	if _loc_segments.has(seg):return _loc_segments[seg]
	var out := Choices.Wands.normalize(seg)
	for k in HERO_DISPLAY_NAMES.keys():
		if out.contains(k):
			out = out.replace(k, HERO_DISPLAY_NAMES[k])
	# 快速跳过纯中文无英文字母段
	var has_ascii := false
	for i in range(out.length()):
		var c := out.unicode_at(i)
		if (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			has_ascii = true
			break
	if has_ascii:
		for rule in _loc_rules_compiled:
			var re: RegEx = rule[0]
			out = re.sub(out, rule[1], true)
		if _loc_article_re != null:
			out = _loc_article_re.sub(out, "", true)
	# 消除残余在两个中文字之间的孤立单空格（如“暗浊 粉色 药水” -> “暗浊粉色药水”），不破坏多空格排版列
	if _loc_cjk_space_re != null:
		out = _loc_cjk_space_re.sub(out, "$1$2", true)
		out = _loc_cjk_space_re.sub(out, "$1$2", true)
	if seg.length()<=96:
		if _loc_segments.size()>=384:_loc_segments.clear()
		_loc_segments[seg]=out
	return out


func _localize_hero_ids(s: String) -> String:
	if s.is_empty():
		return s
	_ensure_loc_rules()
	if "[? for help]" in s:
		s = s.replace("[? for help]?", "？（输入 ? 查看帮助）").replace("[? for help]", "（输入 ? 查看帮助）")
	# 严格跳过 [...] BBCode 标签与 <...> 原始颜色标签，绝不破坏 [color=#...] 或 <lightred>！
	var res := ""
	var i := 0
	var n := s.length()
	var buf_start := 0
	while i < n:
		var ch := s.substr(i, 1)
		if ch == "[" or ch == "<":
			var closer := "]" if ch == "[" else ">"
			var end_idx := s.find(closer, i + 1)
			if end_idx > i:
				if i > buf_start:
					res += _localize_plain_segment(s.substr(buf_start, i - buf_start))
				res += s.substr(i, end_idx - i + 1)
				i = end_idx + 1
				buf_start = i
				continue
		i += 1
	if buf_start < n:
		res += _localize_plain_segment(s.substr(buf_start, n - buf_start))
	return res


var _bb_strip_re: RegEx = null
var _throw_subject := RegEx.create_from_string("(?i)(?<![A-Za-z])(?:the|a|an) +([^<。，；！\\n]+?) +(throws|shoots|fires) +(?:an? +)?")
var _encounter_count := RegEx.create_from_string("你遭遇了([0-9]+) +([^<，。；！\\n]+)(?=[，。；！<]|$)")
var _kill_verb := RegEx.create_from_string("你击杀(?!了|过)([^<，。；！\\n]+)！")


func _strip_bbcode(s: String) -> String:
	if _bb_strip_re == null:
		_bb_strip_re = RegEx.new()
		_bb_strip_re.compile("\\[/?[a-zA-Z0-9_=#,\\s]+\\]")
	return _bb_strip_re.sub(s, "", true).strip_edges()


func _filter_visible_combat_log(bb: String) -> String:
	# Retain the complete native outcomes including misses and collateral damage.
	return bb.replace("Dir - move target", "方向盘或点选移动准星").replace("Dir - look around, f - activate", "移动准星后确认使用").replace("v - describe, . - travel", "查看详情或选择目的地").replace("Hit: ", "攻击　").replace("Attack: ", "主手　").replace("Nothing wielded","徒手").replace("你险些未击中","你差点打中").replace("你勉强未击中","你没能击中").replace("你差一点未击中","你差点就击中了")


func _on_messages_received(lines: Array) -> void:
	for item in lines:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		# 1. 先转换 DCSS 颜色标签为 BBCode，再对标签外正文执行词边界汉化，100% 保留彩色高亮
		var raw_msg := str(item.get("text", ""))
		raw_msg=_turns.orders.reply(raw_msg,int(item.get("channel",-1)),int(item.get("turn",-1)))
		raw_msg=raw_msg.replace("hasn't noticed you","还没察觉你").replace("has not noticed you","还没察觉你").replace("你处于no longer berserk状态。","你的狂暴结束了。").replace("Throw: ","投掷　").replace("Abil: ","能力　")
		var chan:=int(item.get("channel",-1))
		if chan in [11,2]:_rise.observe(DcssClient._strip_dcss_tags(raw_msg),chan)
		# Break only DCSS's tag-wrapped message separator. Keep all discoveries
		# even when help, pickups, monsters and stairs arrive in one packet.
		raw_msg=raw_msg.replace("<lightgrey>; </lightgrey><lightgrey>", "\n<lightgrey>")
		raw_msg=_words.public_line(raw_msg)
		raw_msg=raw_msg.replace("Game seed: ","地图种子　").replace(" (custom seed)","（自选）")
		raw_msg=raw_msg.replace("检测到按键，已停止explore。","停下探索。").replace("检测到按键，已停止travel。","停下脚步。")
		raw_msg=raw_msg.replace("和quivering ", "，已预备").replace("quivering ","已预备").replace("Vhi之羊皮纸的Electric Charge","法术羊皮纸「维希的闪电冲锋」")
		raw_msg=raw_msg.replace("石化差一点就击中了你。","石子擦身而过。").replace("石化没有击中你。","石子没有击中你。").replace("石化击中了你","石子击中了你")
		raw_msg=raw_msg.replace("险些未能击中","差一点就击中").replace("险些未击中","差一点就击中")
		if raw_msg.contains(" throws ") or raw_msg.contains(" fires ") or raw_msg.contains(" shoots "):
			raw_msg=_throw_subject.sub(raw_msg,"$1 $2 ",true)
			raw_msg=raw_msg.replace(" throws ","掷出").replace(" fires ","射出").replace(" shoots ","射出")
		raw_msg=raw_msg.replace("is lightly damaged","受了轻伤").replace("is moderately wounded","受了伤").replace("is heavily wounded","身受重伤")
		raw_msg=raw_msg.replace("这里有敞开的大型门在此处。","你穿过了敞开的大门。")
		if "你遭遇了" in raw_msg:
			raw_msg=_encounter_count.sub(raw_msg,"你遇到了$2 × $1",true)
		if "你击杀" in raw_msg:
			raw_msg=_kill_verb.sub(raw_msg,"你击杀了$1！",true)
		raw_msg = raw_msg.replace(" and return to the main menu", "并返回角色大厅")
		raw_msg = raw_msg.replace(" and quit the game", "并退出游戏")
		raw_msg = raw_msg.replace("risk of failure", "失败率").replace("(safe; ", "（安全，")
		raw_msg = raw_msg.replace("asleep", "沉睡").replace("% to hit", "% 命中率")
		raw_msg = raw_msg.replace("你唤出了一些狐火术", "你唤出了狐火").replace("在此处。", "。")
		# Tagged Q / () fragments in the two-line desktop help are not
		# prompts. Leave target information and any subsequent lines intact.
		if "Press: ? - help" in raw_msg and "Shift-Dir - straight line" in raw_msg:
			var help_start:=raw_msg.find("Press: ? - help")
			raw_msg=raw_msg.left(help_start)+raw_msg.substr(raw_msg.find("Shift-Dir - straight line",help_start)+"Shift-Dir - straight line".length())
		raw_msg = raw_msg.replace("Shift-Dir - straight line", "").replace("Press: ? - help, ", "").replace("Press: ? - help", "").replace("Q - 选择 action", "").replace("选择 action", "")
		for sub_ln in raw_msg.split("\n"):
			var bb := _localize_hero_ids(_dcss_tags_to_bbcode(sub_ln))
			bb = bb.replace("你entershallow水域", "你踏入了浅水区").replace("entershallow水域", "踏入浅水区").replace("entershallow", "踏入浅水").replace("你enterdeep水域", "你踏入了深水区").replace("enterdeep水域", "踏入深水区")
			var plain_pre := _strip_bbcode(bb)
			if plain_pre.contains("查看指令列表及其他信息") or plain_pre.contains("查看指令列表及其它信息"):
				var hint:=Journal.MOBILE_HINT
				for desc in ["查看指令列表及其他信息","查看指令列表及其它信息"]:
					for prefix in ["按 ? ","按？","按 ?","按?"]:
						plain_pre=plain_pre.replace(prefix+desc+"。",hint)
				bb="[color=#efcb85]"+plain_pre+"[/color]"
			bb = bb.replace("unsafe;", "有风险，").replace("safe;", "安全，").replace("dangerous;", "高危，").replace("safe)", "安全）")
			bb = bb.replace("安全; ", "安全，").replace("安全； ", "安全，").replace("有风险; ", "有风险，").replace("高危; ", "高危，")
			# Preserve native results including misses, blocks and collateral hits.
			bb = _filter_visible_combat_log(bb)
			# The native controller needs the original prompt, including '?',
			# to request the list. Only translate the copy shown on the phone.
			var semantic:=_strip_bbcode(bb).strip_edges()
			var channel:=int(item.get("channel",-1))
			if channel==24:
				var walking:=_turns.walk_message(semantic,channel,int(item.get("turn",-1)))
				if walking!=semantic:
					bb=bb.replace(semantic,walking)
					semantic=walking
			if _turns.root_key==116 and _turns.orders.feed(semantic,channel,int(item.get("turn",-1))):
				if _turns.orders.ready_list and _turns.mode==_turns.PROMPT:_turns._update_ui()
				continue
			var quick:bool=channel==2 and _grimoire.pending()
			_turns.on_text(semantic,channel)
			_journal.on_line(semantic,int(item.get("turn",_p_state.turn)),channel)
			_trail.read_message(semantic)
			if _turns.is_spell_list_hint(semantic,channel):
				if quick:continue
				bb=bb.replace(semantic,"轻触法术施放，右侧可固定快捷键。")
			elif semantic.begins_with("正在施放：") and channel==2:
				# z reports the previous spell before this list has been selected.
				if quick:continue
				bb=bb.replace("正在施放：","默认法术：")
			var plain_chk := _strip_bbcode(bb).replace(",", "").replace("，", "").replace(";", "").replace("；", "").replace(":", "").replace("。", "").replace("-", "").replace("Q", "").strip_edges()
			if plain_chk != "":
				# 折叠连续重复的楼梯/脚下提示（如反复踩楼梯刷屏“这里有向下的石阶。”）
				var plain_full := _strip_bbcode(bb).strip_edges()
				var is_dup_stair := (not _log_lines.is_empty()) and _strip_bbcode(_log_lines[_log_lines.size() - 1]).strip_edges() == plain_full and (plain_full.contains("石阶") or plain_full.contains("楼梯") or plain_full.contains("这里有一座通往") or plain_full in ["本层已探索完毕。","探索完成。","部分区域尚无法到达，自动探索暂停。"])
				if not is_dup_stair:
					_append_log_line(bb)
	if _in_game and _journal.active() and _journal.has_alerts():_show_journal_alerts()
	while _log_lines.size() > 28:
		_log_lines.pop_front()
	_refresh_log_view()


func _append_log_line(line:String) -> void:
	_log_fresh=Time.get_ticks_msec()
	_log_quiet=false
	_log_lines.append(line)


func _refresh_log_view() -> void:
	var show_n := 14 if _log_expanded else (1 if _log_quiet else 3)
	var start := maxi(0, _log_lines.size() - show_n)
	var slice: PackedStringArray = PackedStringArray()
	for i in range(start, _log_lines.size()):
		slice.append(_log_lines[i])
	var text:="\n".join(slice)
	if _log_rt.text!=text:_log_rt.text=text
	# Leave space for wrapped CJK text. Reference the actual rich-text layout
	# so a long message or a font change cannot cover the newest line.
	_fit_message_panel()


func _fit_message_panel() -> void:
	if not is_instance_valid(_log_panel) or not is_instance_valid(_log_rt):
		return
	_log_panel.visible = _log_expanded or not _log_lines.is_empty()
	var h := clampi(_log_rt.get_content_height() + 17, 49, 95)
	_log_panel.offset_top = -340 if _log_expanded else -(16 + h)


func _dcss_tags_to_bbcode(s: String) -> String:
	var out := s
	var cmap := {
		"yellow": "#f5d76e", "lightred": "#ff6b6b", "red": "#e55039",
		"lightgreen": "#7bed9f", "green": "#2ed573", "lightcyan": "#70d6ff",
		"cyan": "#4bcffa", "lightblue": "#74b9ff", "blue": "#4a69bd",
		"lightmagenta": "#e056fd", "magenta": "#be2edd", "white": "#ffffff",
		"lightgrey": "#e6e0d2", "darkgrey": "#9aa0a6", "brown": "#d4a359",
	}
	for k in cmap.keys():
		out = out.replace("<%s>" % k, "[color=%s]" % cmap[k])
		out = out.replace("</%s>" % k, "[/color]")
	# 清理其余未映射标签
	var clean := ""
	var i := 0
	while i < out.length():
		var ch := out.substr(i, 1)
		if ch == "<":
			var end := out.find(">", i)
			if end > i:
				i = end + 1
				continue
		clean += ch
		i += 1
	return clean


func _on_vfx_event(fx: Dictionary) -> void:
	_journal.on_fx(fx,_world)
	_lessons.effect(fx)
	_world.play_vfx(fx,_grimoire.action_spell)


func _on_input_mode_changed(mode: int) -> void:
	if mode!=1 and is_instance_valid(_atlas):_atlas.dismiss()
	_input_mode = mode
	if _in_game and is_instance_valid(_pack):_pack.yield_to_prompt(mode)
	if mode!=1 and is_instance_valid(_risk):_risk.dismiss()
	_turns.mode_changed(mode)
	_grimoire.after_mode(mode)
	_training.after_mode(mode)
	_rise.mode_changed(mode)


func _on_prompt_text(text: String) -> void:
	if _is_dead or _returning_to_lobby or _turns.orders.visible:
		return
	_prompt_lbl.text = _localize_hero_ids(text)
	_prompt_bar.visible = not _menu_overlay.visible


func _on_game_over_fx(fx: Dictionary) -> void:
	if _returning_to_lobby:
		return
	_enter_game_over(
		bool(fx.get("won", false)),
		DcssClient._strip_dcss_tags(str(fx.get("reason", ""))),
		int(fx.get("score", 0)),
		"",
		str(fx.get("exit", ""))
	)


func _on_exit_reason_received(reason: String, message: String) -> void:
	if reason in ["unknown",""]:
		return
	if reason == "saved":
		_checkpoint.leaving()
		_rise.reset()
		_journal.flush()
		if _world and not _is_dead and not str(_p_state.name).is_empty():
			_view_by_hero[_p_state.name] = Vector2i(_world.cam_preset, int(_world.camera_locked))
		_saw_exit_reason = true
		_awaiting_startup_after_exit = true
		_returning_to_lobby = true
		_in_game = false
		_is_dead = false
		_turns.reset()
		_play_hud.visible = false
		_menu_overlay.visible = false
		_in_crt_menu = false
		_crt_menu_rt = null
		_close_hud_popups()
		if _target_bar: _target_bar.visible = false
		if _prompt_bar: _prompt_bar.visible = false
		_title_overlay.loading(1,1)
		_title_status_lbl.text = "进度已保存，正在返回角色大厅…"
		_title_overlay.visible = true
		return
	if _returning_to_lobby:
		_saw_exit_reason = true
		return
	if not _in_game and not _is_dead and reason in ["cancel", "abort", "error"]:
		_return_to_lobby_after_chargen_abort()
		return
	if (_in_game or _is_dead) and reason in ["won","bailed out","dead","quit"]:
		_enter_game_over(reason=="won", DcssClient._strip_dcss_tags(message), _last_death_score, _last_death_body, reason,true)


func _return_to_lobby_after_chargen_abort(status_text: String = "") -> void:
	_returning_to_lobby = true
	_awaiting_startup_after_exit = true
	_saw_exit_reason = true
	_in_chargen = false
	_chargen_wait_t = 0.0
	_in_startup_menu = false
	_in_game = false
	_quick_stage = ""
	_quick_role = {}
	_last_quick_role = {}
	_new_expedition = false
	_active_menu.clear()
	_active_menu_items.clear()
	_active_ui_stack.clear()
	_in_crt_menu = false
	_crt_menu_rt = null
	_menu_overlay.visible = false
	_play_hud.visible = false
	_close_hud_popups()
	_title_overlay.loading(1, 1)
	_title_status_lbl.text = status_text if not status_text.is_empty() else MapKey.say("正在返回角色大厅…", "Returning to lobby…")
	_title_overlay.visible = true


func _on_core_disconnected() -> void:
	if _route.active():
		_route.reset()
		_challenge_memory={}
		_challenge_code=""
		_route_issue=true
		_returning_to_lobby=true
	if _returning_to_lobby:
		_client.stop_core()
		_client.start_core()
		return
	if not _in_game and not _is_dead:
		_return_to_lobby_after_chargen_abort()
		_client.stop_core()
		_client.start_core()
		return
	if _in_game and not _is_dead:
		_enter_game_over(false, "石汤核心连接已断开。", 0, "", "disconnect",true)


func _enter_game_over(won:bool,reason:String,score:int,body:String,exit_str:String,final_packet:=false)->void:
	if _in_startup_menu or _returning_to_lobby or _journal.run.is_empty():return
	if exit_str.is_empty():exit_str="won" if won else "dead"
	if exit_str not in ["dead","death","won","quit","bailed out","disconnect"]:return
	if _posted_result and not final_packet:return
	var already:=_is_dead
	if not already:
		_awaiting_report=.6
		_trail.reset()
		_rise.reset()
		_pack.reset()
		_grimoire.reset()
		_training.reset()
	_is_dead = true
	_turns.reset()
	if _target_info_panel:
		_target_info_panel.visible = false
	if _danger_banner:
		_danger_banner.visible = false
	_danger_banner_t = 0.0
	_warned_danger_ids.clear()
	if _world and not already and exit_str in ["dead","death"]:
		_world.set_hero_dead(true)
	if _target_bar:
		_target_bar.visible = false
	if _prompt_bar:
		_prompt_bar.visible = false
	_close_hud_popups()
	_in_crt_menu = false
	_crt_menu_rt = null
	if _menu_overlay:
		_menu_overlay.visible = false
	_last_death_won=exit_str=="won"
	if reason.strip_edges() != "":
		_last_death_reason = reason.strip_edges()
	if body.strip_edges() != "":
		_last_death_body = body.strip_edges()
	if exit_str != "":
		_last_death_exit = exit_str
	if score > 0:
		_last_death_score = score

	if _hurt_overlay:
		_hurt_alpha=.22 if _last_death_exit in ["dead","death"] else .0
		_hurt_overlay.color.a=_hurt_alpha
	if final_packet:
		_present_result()


func _present_result()->void:
	_awaiting_report=.0
	if not _is_dead or _returning_to_lobby:return
	var why:=_format_death_reason_zh(_last_death_reason,_last_death_exit,_last_death_won)
	var summary:=_format_death_body_zh(_last_death_body,_last_death_reason)
	var source:=_last_death_body if not _last_death_body.is_empty() else _last_death_reason
	var page:=_journal.finish(_last_death_exit,why,_last_death_score,summary,source,_client.save_dir)
	if page.is_empty():return
	_posted_result=true
	_death_overlay.show_page(page)


func _begin_return_to_lobby(restart_same:bool,preset:=-2,challenge:Dictionary={})->void:
	if _returning_to_lobby or not _is_dead:return
	_returning_to_lobby=true
	_saw_exit_reason=false
	_return_pulse_cd=.55
	_return_pulse_step=0
	_pending_restart_custom=false
	_pending_restart_role={}
	_queued_challenge={}
	if restart_same:
		if preset==-2:preset=Origins.index(str(_last_quick_role.get("name","")))
		if preset>=0 and preset<QUICK_ROLES.size():
			_pending_restart_role=QUICK_ROLES[preset].duplicate(true)
			_queued_challenge=challenge
		else:_pending_restart_custom=true
	_death_overlay.lock(restart_same,not _queued_challenge.is_empty())
	if _client.is_core_connected():
		_client.send_key(32)
	else:
		_client.stop_core()
		_client.start_core()


func _on_death_restart_pressed()->void:
	_begin_return_to_lobby(true)


func _on_death_lobby_pressed()->void:
	_begin_return_to_lobby(false)


var _foe_lexicon:Dictionary={}

# Read the identical translation table shipped with the running core on first use.
# Exact lookup keeps short words like “rat” from altering spells and proper names.
func _creature_zh(noun:String)->String:
	if _foe_lexicon.is_empty() and not _client.data_dir.is_empty():
		var path:=_client.data_dir.path_join("dat/zh/entities.tsv")
		if FileAccess.file_exists(path):
			for pair in FileAccess.get_file_as_string(path).split("\n",false):
				var sep:=pair.find("\t")
				if sep>0:
					_foe_lexicon[pair.left(sep).to_lower()]=pair.substr(sep+1).strip_edges()
	var key:=noun.strip_edges().to_lower().trim_prefix("a ").trim_prefix("an ").trim_prefix("the ")
	return str(_foe_lexicon.get(key,""))


func _format_death_reason_zh(raw_reason: String, exit_str: String, won: bool) -> String:
	var pl := str(_p_state.get("place", "地牢"))
	var dp := int(_p_state.get("depth", 1))
	var pl_txt := ("%s · 第%d层" % [pl, dp]) if dp > 0 else pl
	if exit_str == "won" or won and exit_str != "bailed out":
		return "你带着佐特宝珠走出了地牢！"
	if exit_str == "bailed out":
		return "你从「%s」平安撤离。" % pl_txt
	if exit_str == "quit":
		return "你在「%s」结束了冒险。" % pl_txt
	if exit_str == "disconnect":
		return "连接已断开，可回大厅尝试读档。"
	var raw:=raw_reason if _last_death_body.is_empty() else _last_death_body
	var cause:=EmberText.fatal(raw,_creature_zh)
	if cause.phrase=="生命耗尽，冒险就此终结" and raw!=raw_reason:
		cause=EmberText.fatal(raw_reason,_creature_zh)
	return "你在「%s」%s。" % [pl_txt,cause.phrase]


func _format_death_body_zh(raw_body: String, raw_reason: String) -> String:
	var src := raw_body if raw_body != "" else raw_reason
	if src == "":
		return "暂无详细战报。"
	var lines: PackedStringArray = PackedStringArray()
	var sp := str(_p_state.get("species", ""))
	var tt := str(_p_state.get("title", ""))
	var pl := str(_p_state.get("place", "地牢"))
	var dp := int(_p_state.get("depth", 1))
	var pl_txt := ("%s · 第%d层" % [pl, dp]) if dp > 0 else pl
	var nm := Origins.caption(str(_p_state.get("name", "冒险者")))
	lines.append("【本局战报】")
	lines.append("角色：%s（%s %s，等级 %d）" % [nm, sp, tt, int(_p_state.get("xl", 1))])
	lines.append("地点：%s   |   回合：%d   |   金币：%d   |   得分：%d   |   符文：%d" % [
		pl_txt, int(_p_state.get("turn", 0)), int(_p_state.get("gold", 0)),
		_last_death_score, int(_p_state.get("haoke_runes", 0))
	])
	lines.append("结局：%s" % _format_death_reason_zh(raw_reason, _last_death_exit, _last_death_won))
	var rx_dur := RegEx.new()
	rx_dur.compile("The game lasted ([0-9:]+) \\((\\d+) turns?\\)")
	var md := rx_dur.search(src)
	if md:
		lines.append("耗时：%s（共 %s 回合）" % [md.get_string(1), md.get_string(2)])
	if not _journal.run.is_empty():
		var page:Dictionary=_journal.run
		if page.has("echo"):
			var old:Dictionary=page.echo
			lines.append("同图再战    上次最深第 %d 层，%d 级，得分 %d。本次单独计分。"%[int(old.depth),int(old.peak),int(old.score)])
		if int(page.get("rematch_turn",-1))>=0 and int(page.get("rival",-1))>=0:
			lines.append("第 %d 回合    再战得胜 · %s" % [int(page.rematch_turn),Journal.Index.NAMES[int(page.rival)]])
		if page.get("growth","")!="":lines.append("最近一次属性提升    "+page.growth)
		if page.weapon!="":lines.append("最后持有的武器    "+_localize_hero_ids(page.weapon))
		if int(page.finds)>0:lines.append("本局拾取装备    %d 件"%int(page.finds))
		if page.gear!="":lines.append("最近"+page.why+"    "+_localize_hero_ids(page.gear))
		if int(page.load_at)>0:lines.append("手记从第 %d 回合开始记录。"%int(page.load_at))
	return "\n".join(lines)


func _on_crt_lines_updated(lines: PackedStringArray) -> void:
	if _route.active():
		_route.on_screen(_client)
		return
	if not _in_game or _returning_to_lobby:
		return
	var non_empty: PackedStringArray = PackedStringArray()
	for ln in lines:
		var t := ln.strip_edges()
		if t != "":
			non_empty.append(t)
	if _in_crt_menu and _menu_overlay.visible:
		_render_crt_menu(lines)
	# Scroller text may mention death or a high score in normal play. Only
	# the engine's end notification or explicit haoke_dead flag can end a run.


func _clear_menu_list() -> void:
	_grimoire.clear()
	_training.clear()
	if _pack.visible:_pack.dismiss()
	_menu_backdrop.hide()
	_inventory_card.visible=false
	if is_instance_valid(_menu_alert_lbl):
		_menu_alert_lbl.visible=false
		_menu_alert_lbl.text=""
	if is_instance_valid(_menu_action_bar):
		_menu_action_bar.visible=false
		for ch in _menu_action_bar.get_children():
			ch.hide()
			ch.queue_free()
	_menu_shell.custom_minimum_size=Vector2(1120.,740.)
	for ch in _menu_vbox.get_children():
		if ch is Control:ch.hide()
		ch.queue_free()


func _on_menu_opened(m: Dictionary) -> void:
	var mtype := str(m.get("type", ""))
	var mtag := str(m.get("tag", ""))
	if mtype == "crt" and mtag == "":
		# DCSS 0.34 _show_startup_menu 通过 tiles_crt_popup 发送 {"msg":"menu","type":"crt","tag":""}，
		# 绝不能向其发送 Esc (27)，否则会触发 UIStartupMenu 取消并退出整个核心！
		if _returning_to_lobby or _awaiting_startup_after_exit:
			_on_startup_menu_ready([])
			return
		if _in_chargen:
			# 自由创建/快捷建角期间核心延迟发出的开局 CRT 帧，严禁覆盖 _in_startup_menu 导致进图丢包卡死
			return
		if not _in_game and not _is_dead:
			if not _in_startup_menu:
				_on_startup_menu_ready([])
				return
			_refresh_saves_from_disk()
			return
	if _is_dead or _returning_to_lobby:
		return
	_close_hud_popups()
	_training.reset()
	_active_menu = m
	_active_menu_items = m.get("items", []).duplicate()
	if _grimoire.opened(m):return
	if _in_game and mtype == "crt" and _active_menu_items.is_empty():
		_in_crt_menu = true
		var t_raw = m.get("title", "")
		var t_s := ""
		if typeof(t_raw) == TYPE_DICTIONARY:
			t_s = DcssClient._strip_dcss_tags(str(t_raw.get("text", "")))
		else:
			t_s = DcssClient._strip_dcss_tags(str(t_raw))
		if t_s.strip_edges() == "":
			t_s = "技能训练" if mtag == "skills" else "详情"
		_menu_title_lbl.text = _localize_hero_ids(t_s)
		_menu_more_lbl.text = "轻触技能调整训练。返回可退出当前层。" if mtag == "skills" else "上下滑动查看，点击右上角「关闭返回」"
		_render_crt_menu(_client._crt_lines if _client != null else PackedStringArray())
		_menu_overlay.visible = true
		return
	_in_crt_menu = false
	_crt_menu_rt = null
	if _pack.open_list(true):return
	_render_active_menu()


func _on_menu_updated(m: Dictionary) -> void:
	if _active_menu.is_empty() or _is_dead or _returning_to_lobby:return
	if m.has("total_items"):
		var count:=int(m.total_items)
		if count>=0 and count<_active_menu_items.size():
			_active_menu_items.resize(count)
	if m.has("items"):
		var start := int(m.get("chunk_start", 0))
		var chunk: Array = m.get("items", [])
		if not chunk.is_empty():
			_in_crt_menu = false
			_crt_menu_rt = null
		while _active_menu_items.size() < start + chunk.size():
			_active_menu_items.append(null)
		for i in range(chunk.size()):
			_active_menu_items[start + i] = chunk[i]
	if m.has("title"):
		_active_menu["title"] = m["title"]
	if m.has("more"):
		_active_menu["more"] = m["more"]
	if _grimoire.sent():return
	if _pack.visible:
		if _pack._browsing_item:return
		if not m.has("items") and not m.has("title") and not m.has("total_items"):return
		if _pack.open_list(false,m.has("title")):return
	if _active_menu.get("tag","") in ITEM_LISTS and not _active_ui_stack.is_empty() and _active_ui_stack.back().get("type","") in READERS:return
	_render_active_menu()


func _render_crt_menu(lines: PackedStringArray) -> void:
	_clear_menu_list()
	_crt_menu_rt = null
	var mtag := str(_active_menu.get("tag", ""))
	if mtag == "skills":
		if _training.present(lines):return
		_menu_title_lbl.text="技能训练"
		_menu_more_lbl.text="上下滑动查看，点返回退出当前层。"
		_training.plain_keys(lines)

	var rt := RichTextLabel.new()
	rt.bbcode_enabled = false
	rt.fit_content = true
	rt.scroll_active = false
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	rt.add_theme_font_override("normal_font", _font_semi)
	rt.add_theme_font_size_override("normal_font_size", 19)
	rt.add_theme_color_override("default_color", COL_TEXT)
	var kept: PackedStringArray = PackedStringArray()
	for ln in lines:
		var s := str(ln).strip_edges(false, true)
		if s.strip_edges() != "":
			kept.append(s)
	var joined := "\n".join(kept)
	if joined != "" and not joined.contains("地牢爬行（标准模式）"):
		rt.text = joined
	else:
		rt.text = "正在读取内容……"
	_crt_menu_rt = rt
	_menu_vbox.add_child(rt)


func _on_menu_closed() -> void:
	_grimoire.reset()
	_training.reset()
	if _pack.visible and not _pack._browsing_item:_pack.dismiss()
	_active_menu.clear()
	_active_menu_items.clear()
	_in_crt_menu = false
	_crt_menu_rt = null
	if _active_ui_stack.is_empty():
		_menu_overlay.visible = false


func _render_active_menu() -> void:
	_clear_menu_list()
	var title_d = _active_menu.get("title", {})
	var tstr := ""
	if typeof(title_d) == TYPE_DICTIONARY:
		tstr = DcssClient._strip_dcss_tags(str(title_d.get("text", "菜单")))
	else:
		tstr = DcssClient._strip_dcss_tags(str(title_d))
	_menu_title_lbl.text = _localize_hero_ids(tstr) if tstr != "" else "菜单"
	var more_s := DcssClient._strip_dcss_tags(str(_active_menu.get("more", ""))).replace("[XXX]", "").strip_edges()
	more_s = more_s.replace("[PgDn]", "[下页]").replace("[PgUp]", "[上页]").replace("[Esc]", "[关闭]")
	_menu_more_lbl.text = "直接点击任意条目执行操作，上下滑动浏览，点右上角关闭返回地牢" if more_s == "" or more_s.contains("上下键") else _localize_hero_ids(more_s)

	var kind:=str(_active_menu.get("tag",""))
	if _in_game and Choices.present(self,kind,tstr):return
	if _in_game and kind=="spell" and _grimoire.present():return
	if _in_game and kind=="prompt" and MenuArt.question_menu(self,Grimoire.S.translate(_menu_title_lbl.text.strip_edges())):return
	if _in_game and kind in ["spell","actions"]:
		MenuArt.action_menu(self,kind,tstr)
		return
	var inventory := kind=="inventory" and _in_game
	var category:=""
	if inventory:
		_inventory_card.visible=true
		_inventory_card.queue_redraw()
		_menu_shell.custom_minimum_size=Vector2(1146.,clampf(184.+float(_active_menu_items.size())*70.,534.,752.))
		if tstr.begins_with("装备：") and tstr.ends_with("（左右键 / Tab 切换分类）"):
			var count_text:=tstr.trim_prefix("装备：").get_slice(" ",0)
			_menu_title_lbl.text="背包与装备     %s 格" % count_text
			_menu_more_lbl.text="轻点物品查看可用操作     ·     上下滑动浏览     ·     外接键盘可用左右键或 Tab 切换分类"
	for raw in _active_menu_items:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var it: Dictionary = raw
		var level := int(it.get("level", 2))
		var txt := _localize_hero_ids(DcssClient._strip_dcss_tags(str(it.get("text", ""))).strip_edges())
		if txt == "":
			continue
		if level <= 1:
			var hdr := Label.new()
			category=txt.get_slice("（快捷键",0).strip_edges()
			hdr.text = "  " + category if inventory else "— " + txt + " —"
			hdr.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			hdr.add_theme_font_override("font", _font_bold)
			hdr.add_theme_font_size_override("font_size", 20)
			hdr.add_theme_color_override("font_color", COL_GOLD)
			_menu_vbox.add_child(hdr)
		else:
			var btn := Button.new()
			btn.text = txt
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			btn.custom_minimum_size = Vector2(0, 50)
			_style_btn(btn, false, 19)
			var hks = it.get("hotkeys", [])
			var hk := int(hks[0]) if (typeof(hks) == TYPE_ARRAY and not hks.is_empty()) else 0
			if inventory:
				MenuArt.item(btn,category,hk)
			else:
				btn.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			btn.pressed.connect(func():
				if hk > 0:
					_client.send_key(hk)
			)
			_menu_vbox.add_child(btn)

	_menu_overlay.visible = true


func _show_outer_menu_modal(m: Dictionary) -> void:
	_close_hud_popups()
	_in_crt_menu = false
	_crt_menu_rt = null
	_clear_menu_list()
	_menu_title_lbl.text = _localize_hero_ids(DcssClient._strip_dcss_tags(str(m.get("title", "角色创建"))))
	_menu_more_lbl.text = _localize_hero_ids(DcssClient._strip_dcss_tags(str(m.get("prompt", "请选择一项"))))

	var main_items = m.get("main-items", {})
	var btns:Array=main_items.get("buttons",[]) if main_items is Dictionary else []
	MenuArt.origin_choice(self,m,btns,_menu_title_lbl.text)


func _show_random_combo_modal(m: Dictionary) -> void:
	_close_hud_popups()
	_in_crt_menu = false
	_crt_menu_rt = null
	_clear_menu_list()
	_menu_shell.custom_minimum_size = Vector2(900.0, 340.0)
	_menu_title_lbl.text = MapKey.say("随机角色组合", "Random Character")
	_menu_more_lbl.text = MapKey.say("轻触下方按钮确认出发、重新随机或返回大厅", "Tap below to start, reroll, or return")
	var prompt_txt := _localize_hero_ids(DcssClient._strip_dcss_tags(str(m.get("prompt", "")))).strip_edges()
	var note := Label.new()
	note.text = prompt_txt if not prompt_txt.is_empty() else MapKey.say("是否使用这组角色搭配开始冒险？", "Play this character combination?")
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_override("font", _font_bold)
	note.add_theme_font_size_override("font_size", 24)
	note.add_theme_color_override("font_color", COL_TEXT)
	_menu_vbox.add_child(note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	_menu_vbox.add_child(row)
	var entries := [
		[MapKey.say("返回大厅", "Lobby"), 113, false, Color("92dfc1"), "close"],
		[MapKey.say("换一组", "Reroll"), 110, false, MenuArt.Steel, "compass"],
		[MapKey.say("确认出发", "Start"), 121, true, MenuArt.Dawn, "sword"],
	]
	for entry in entries:
		var b := Button.new()
		b.text = str(entry[0])
		b.custom_minimum_size = Vector2(210, 62)
		Gallery.keyface(b, entry[3], bool(entry[2]), str(entry[4]))
		var kc: int = int(entry[1])
		b.pressed.connect(func():
			for ch in row.get_children():
				if ch is BaseButton:
					ch.disabled = true
			_world.play_ui_click()
			if kc == 113:
				_return_to_lobby_after_chargen_abort()
			_client.send_key(kc)
		)
		row.add_child(b)
	_menu_overlay.visible = true


const Scout=preload("res://scripts/ember_scout.gd")
var _opponent:=preload("res://scripts/ember_opponent.gd").new()

func _show_describe_modal(m: Dictionary) -> void:
	var utype := str(m.get("type", ""))
	if utype=="describe-monster" and _in_game and not _is_dead and not _returning_to_lobby:
		_close_hud_popups()
		_in_crt_menu=false
		_crt_menu_rt=null
		_clear_menu_list()
		_menu_shell.custom_minimum_size=Vector2(1230.,752.)
		if m.get("spellset") is Array and not m.spellset.is_empty():_opponent.names_at(_client.data_dir)
		var summary:=Scout.new()
		summary.present(self,m,_opponent.page(m))
		_menu_overlay.show()
		return
	var mtag := str(m.get("tag", ""))
	var raw_title := DcssClient._strip_dcss_tags(str(m.get("title", ""))).strip_edges()
	var body_raw := ""
	if utype == "describe-god":
		if raw_title == "":
			raw_title = DcssClient._strip_dcss_tags(str(m.get("name", ""))).strip_edges()
		var gparts: PackedStringArray = PackedStringArray()
		for gk in ["description", "favour", "service_fee"]:
			var gv := str(m.get(gk, "")).strip_edges()
			if gv != "":
				gparts.append(gv)
		var plist = m.get("powers_list", null)
		if typeof(plist) == TYPE_ARRAY and not (plist as Array).is_empty():
			var plines: PackedStringArray = PackedStringArray()
			for pe in plist:
				if typeof(pe) == TYPE_DICTIONARY:
					var pt := str(pe.get("power", pe.get("text", pe.get("desc", "")))).strip_edges()
					if pt != "":
						plines.append("• " + pt)
				else:
					var ps := str(pe).strip_edges()
					if ps != "":
						plines.append("• " + ps)
			if not plines.is_empty():
				gparts.append("<green>神赐权能：</green>\n" + "\n".join(plines))
		elif typeof(plist) == TYPE_STRING and str(plist).strip_edges() != "":
			gparts.append(str(plist).strip_edges())
		for gk2 in ["powers", "wrath", "extra"]:
			var gv2 := str(m.get(gk2, "")).strip_edges()
			if gv2 != "":
				gparts.append(gv2)
		body_raw = "\n\n".join(gparts)
	elif utype == "describe-feature-wide" and typeof(m.get("feats", null)) == TYPE_ARRAY:
		var fparts: PackedStringArray = PackedStringArray()
		for ft in m.get("feats", []):
			if typeof(ft) != TYPE_DICTIONARY:
				continue
			var ft_t := str(ft.get("title", "")).strip_edges()
			var ft_b := str(ft.get("body", "")).strip_edges()
			var ft_q := str(ft.get("quote", "")).strip_edges()
			var blk := ""
			if ft_t != "":
				blk += "<yellow>" + ft_t + "</yellow>\n"
			if ft_b != "":
				blk += ft_b
			if ft_q != "":
				blk += "\n<darkgrey>" + ft_q + "</darkgrey>"
			if blk.strip_edges() != "":
				fparts.append(blk.strip_edges())
		body_raw = "\n\n".join(fparts)
	else:
		body_raw = str(m.get("body", m.get("text", m.get("desc", ""))))
		var quote_s := str(m.get("quote", "")).strip_edges()
		if quote_s != "":
			body_raw += "\n\n<darkgrey>" + quote_s + "</darkgrey>"

	if utype=="describe-item":
		body_raw=Gear.item_description(body_raw)
		raw_title=raw_title.replace("（已备箭）","（当前预备）")
	if utype=="describe-spell":
		body_raw=_opponent.spell_body(body_raw)
	if _active_menu.get("tag","")=="ability" and utype=="describe-generic":
		body_raw=Choices.description(body_raw)
		raw_title=Choices.ability_name(raw_title)
	body_raw = body_raw.replace("SPELLSET_PLACEHOLDER", "").strip_edges(false, true)
	var plain_chk := DcssClient._strip_dcss_tags(body_raw)
	if raw_title == "" or raw_title == "说明" or raw_title == "详情检视":
		if mtag == "overmap" or plain_chk.contains("地牢总览") or plain_chk.contains("Dungeon Overview"):
			raw_title = "地牢总览与楼层标注"
		elif utype == "describe-god":
			raw_title = "神明详情"
		elif utype == "describe-item":
			raw_title = "物品详情"
		elif utype == "describe-spell":
			raw_title = "法术详情"
		elif utype == "describe-monster":
			raw_title = "怪物检视"
		elif plain_chk.contains("回合：") or plain_chk.contains("角色属性") or plain_chk.contains("抗火") or plain_chk.contains("火抗") or plain_chk.contains("rFire"):
			raw_title = "角色属性"
		elif plain_chk.contains("常见问题") or plain_chk.contains("帮助首页") or plain_chk.contains("指令列表"):
			raw_title = "游戏帮助"
		elif plain_chk.contains("技能"):
			raw_title = "技能说明"
		else:
			raw_title = "详情"

	# 去除标题末尾多余英文句点及正文开头空行/与标题重复的首行
	var loc_title := _localize_hero_ids(raw_title).strip_edges()
	if loc_title.ends_with(".") and not loc_title.ends_with(".."):
		loc_title = loc_title.substr(0, loc_title.length() - 1).strip_edges()
	var lines := body_raw.split("\n")
	var first_idx := 0
	while first_idx < lines.size() and DcssClient._strip_dcss_tags(lines[first_idx]).strip_edges() == "":
		first_idx += 1
	if first_idx < lines.size():
		var first_plain := _localize_hero_ids(DcssClient._strip_dcss_tags(lines[first_idx]).strip_edges())
		if first_plain == loc_title:
			first_idx += 1
			while first_idx < lines.size() and DcssClient._strip_dcss_tags(lines[first_idx]).strip_edges() == "":
				first_idx += 1
	if first_idx > 0:
		body_raw = "\n".join(lines.slice(first_idx))

	_show_text_modal(loc_title, body_raw, false)
	if utype == "describe-god" and bool(m.get("is_altar", false)):
		_show_god_altar_bar(loc_title, str(m.get("service_fee", "")).strip_edges())


func _show_god_altar_bar(god_title: String, fee_txt: String) -> void:
	if not is_instance_valid(_menu_action_bar):
		return
	for ch in _menu_action_bar.get_children():
		ch.hide()
		ch.queue_free()
	if not fee_txt.is_empty():
		_menu_alert_lbl.text = _localize_hero_ids(fee_txt)
		_menu_alert_lbl.add_theme_color_override("font_color", COL_GOLD)
		_menu_alert_lbl.visible = true
	else:
		_menu_alert_lbl.visible = false
	var decline := Button.new()
	decline.text = MapKey.say("暂不信奉", "Decline")
	decline.custom_minimum_size = Vector2(230, 58)
	Gallery.keyface(decline, Color("92dfc1"), false, "close")
	decline.pressed.connect(func():
		if _active_ui_stack.is_empty() or str(_active_ui_stack.back().get("type", "")) != "describe-god":
			return
		_world.play_ui_click()
		_client.send_key(27)
	)
	_menu_action_bar.add_child(decline)

	var short_god := god_title.get_slice("，", 0).get_slice(",", 0).strip_edges()
	if short_god.length() > 10:
		short_god = short_god.left(10)
	var join := Button.new()
	join.text = (MapKey.say("信奉 %s", "Join %s") % short_god) if not short_god.is_empty() else MapKey.say("信奉该神明", "Join Religion")
	join.custom_minimum_size = Vector2(310, 58)
	Gallery.keyface(join, Gallery.GOLD, true, "crystal")
	join.pressed.connect(func():
		if _active_ui_stack.is_empty() or str(_active_ui_stack.back().get("type", "")) != "describe-god":
			return
		_world.play_ui_click()
		_client.send_key(74) # 'J' — native join religion key in describe_god_with_join
	)
	_menu_action_bar.add_child(join)
	_menu_action_bar.visible = true
	_menu_more_lbl.text = MapKey.say("上下滑动阅读神赐与教义，轻点下方按钮即可信奉或放弃", "Scroll to read, then tap below to join or decline")


func _show_god_abandon_bar(prompt_raw: String) -> void:
	if not is_instance_valid(_menu_action_bar):
		return
	for ch in _menu_action_bar.get_children():
		ch.hide()
		ch.queue_free()
	var clean_p := _localize_hero_ids(DcssClient._strip_dcss_tags(prompt_raw)).replace("[Y]es or [n]o only, please.", "").strip_edges()
	if clean_p.begins_with("Are you sure you want to abandon "):
		var old_g := _localize_hero_ids(clean_p.trim_prefix("Are you sure you want to abandon ").trim_suffix("?").strip_edges())
		clean_p = MapKey.say("确定要背弃「%s」并改信当前神明吗？可能会招致神罚！", "Are you sure you want to abandon %s?") % old_g
	_menu_alert_lbl.text = clean_p
	_menu_alert_lbl.add_theme_color_override("font_color", Color("ff9283"))
	_menu_alert_lbl.visible = true

	var keep := Button.new()
	keep.text = MapKey.say("保留原信仰", "Keep Current God")
	keep.custom_minimum_size = Vector2(260, 58)
	Gallery.keyface(keep, Color("92dfc1"), false, "shield")
	keep.pressed.connect(func():
		if _active_ui_stack.is_empty() or str(_active_ui_stack.back().get("type", "")) != "describe-god":
			return
		_world.play_ui_click()
		_client.send_key(78) # 'N'
	)
	_menu_action_bar.add_child(keep)

	var abandon := Button.new()
	abandon.text = MapKey.say("确认改信", "Confirm Abandon")
	abandon.custom_minimum_size = Vector2(260, 58)
	Gallery.keyface(abandon, Color("f78365"), false, "check")
	abandon.pressed.connect(func():
		if _active_ui_stack.is_empty() or str(_active_ui_stack.back().get("type", "")) != "describe-god":
			return
		_world.play_ui_click()
		_client.send_key(89) # 'Y' — exact uppercase required by describe_god_with_join
	)
	_menu_action_bar.add_child(abandon)
	_menu_action_bar.visible = true
	_menu_more_lbl.text = MapKey.say("改信可能招致旧神惩戒，请确认选择", "Abandoning a god may invoke divine wrath")


func _show_text_modal(title: String, body: String, show_continue: bool) -> void:
	_close_hud_popups()
	_in_crt_menu = false
	_crt_menu_rt = null
	_clear_menu_list()
	_menu_title_lbl.text = _localize_hero_ids(title) if title != "" else "详情"
	_menu_more_lbl.text = "上下滑动查看，点击下方按钮继续" if show_continue else "上下滑动查看，点击右上角「关闭返回」"
	var lesson:=not show_continue and _training.explain(_menu_title_lbl.text)
	if not show_continue and _active_ui_stack.size()>=2 and _active_ui_stack.back().get("type","")=="describe-spell" and _active_ui_stack[-2].get("type","")=="describe-monster":
		lesson=true
		var owner_name:=str(_opponent.title_of(str(_active_ui_stack[-2].get("title",""))))
		_menu_shell.custom_minimum_size=Vector2(1020.,432.)
		_menu_title_lbl.text=owner_name+"   ·   "+_menu_title_lbl.text
		_menu_more_lbl.text="关闭后返回生物资料"
		(_menu_vbox.get_parent() as ScrollContainer).scroll_vertical=0
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.scroll_active = false
	rt.selection_enabled = false
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rt.mouse_filter = Control.MOUSE_FILTER_PASS
	rt.add_theme_font_override("normal_font", _font_semi)
	rt.add_theme_font_override("bold_font", _font_bold)
	rt.add_theme_font_size_override("normal_font_size", 23 if lesson else 20)
	rt.add_theme_color_override("default_color", COL_TEXT)
	rt.add_theme_constant_override("line_separation", 7 if lesson else 4)
	var bb := _localize_hero_ids(_dcss_tags_to_bbcode(body))
	bb = bb.replace("Home :", "首页 :").replace("Home    :", "首页 :")
	rt.text = bb
	_menu_vbox.add_child(rt)
	if show_continue:
		var cb := Button.new()
		cb.text = "继续 / 返回开局界面"
		cb.custom_minimum_size = Vector2(280, 52)
		_style_btn(cb, true, 20)
		cb.pressed.connect(func():
			_client.send_char(" ")
			_menu_overlay.visible = false
		)
		_menu_vbox.add_child(cb)
	_menu_overlay.visible = true


# ==============================================================================
#  4. 世界投影名牌/血条/飘字 + 实时战术小地图绘制
# ==============================================================================

# Reserve a place for each offscreen cue. Reuse the existing projected
# direction and priority. Never infer an actor outside DCSS visibility.
const ThreatLabels:=preload("res://scripts/threat_labels.gd")

static func _edge_cue(ideal: Rect2, occupied: Array[Rect2], side: bool, lower: float, upper: float) -> Rect2:
	var step := ideal.size.y + 5. if side else ideal.size.x + 7.
	var origin := ideal.get_center().y if side else ideal.get_center().x
	var best := ideal
	var least := INF
	for n in range(17):
		var spot := origin + float((n + 1) >> 1) * step * (1. if (n & 1) == 0 else -1.)
		if spot < lower or spot > upper:continue
		var candidate := ideal
		if side:candidate.position.y = spot - ideal.size.y*.5
		else:candidate.position.x = spot - ideal.size.x*.5
		var overlap := 0.
		for old in occupied:
			if candidate.intersects(old):overlap += candidate.intersection(old).get_area()
		if overlap < least:
			least = overlap
			best = candidate
			if overlap < .01:break
	occupied.append(best)
	return best


const Tether=preload("res://scripts/ember_tether.gd")

func _draw_world_overlay() -> void:
	if not _in_game or _world == null or not _world.visible:
		return

	# 1. 绘制近距 3D 世界地标小胶囊（祭坛/商店/分支/陷阱/符文门/危险云雾/神器，自动去重叠）
	_turns.draw_grid(_world_overlay)
	var vp_sz := _world_overlay.size
	var is_fp_view := _world.is_first_person()
	_world.label_bounds.clear()
	var drawn_rects:=ThreatLabels.reserve(self)
	var loot:Variant={} if _trail.may_point() else null
	var lms := _world.get_projected_landmarks(loot)
	var mark:=-1
	if _input_mode in [2,3,4]:
		var aimed:Vector2i=_turns.marked_grid()
		mark=0 if aimed==_turns.EMPTY else _world.get_live_monster_id_at_grid(aimed)
	var mons := _world.get_projected_monsters(mark)
	var last_block:=int(_turns.blocked_actor())
	var hero_safe:=ThreatLabels.hero_space(_world) if not mons.is_empty() or (loot!=null and not loot.is_empty()) else Rect2()
	if hero_safe.has_area():drawn_rects.append(hero_safe)
	ThreatLabels.guard_actors(_world,mons,vp_sz,drawn_rects)
	for lm in lms:
		var lsp: Vector2 = lm["screen"]
		if lsp.x<72. or lsp.x>vp_sz.x-84. or lsp.y<32. or lsp.y>vp_sz.y-59.:continue
		var ltxt := str(lm["label"])
		var ldanger := bool(lm.get("danger", false))
		if ldanger and not ltxt.begins_with("⚠"):
			ltxt = "⚠ " + ltxt
		var lcol: Color = lm["col"]
		var label_sz := 17 if ldanger or ltxt == "地牢出口" else 15
		var ltw := _font_semi.get_string_size(ltxt, HORIZONTAL_ALIGNMENT_CENTER, -1, label_sz).x
		var lr := Rect2(lsp.x - ltw * 0.5 - 13.0, lsp.y - 15.0, ltw + 26.0, 28.0)
		if lr.position.x < 8.0 or lr.end.x > vp_sz.x - 8.0:
			continue
		var ov_lm := false
		for pr in drawn_rects:
			if lr.intersects(pr.grow(3.0)):
				ov_lm = true
				break
		if ov_lm:
			continue
		drawn_rects.append(lr)
		var plaque := Color("53151a") if ldanger else Color("182b3e")
		Gallery._metal(_world_overlay, lr, 7., Color(plaque, .95), Color("060d19dc"))
		Gallery._border(_world_overlay, lr, 7., Color(lcol,.89 if ldanger else .75),1.34)
		_world_overlay.draw_string(_font_semi, Vector2(lsp.x - ltw * .5, lsp.y + 5.), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, label_sz, Color("ffe8cf") if ldanger else lcol.lerp(Color.WHITE,.25))
		Gallery._star(_world_overlay,Vector2(lsp.x,lr.end.y+2.),4.,5.,lcol)

	# 2. 绘制可见怪物头顶中文名称、原版 4 级威胁配色、精英/职阶标、血条、异常状态胶囊与特殊武器提示
	for md in mons:
		var sp: Vector2 = md["screen"]
		var zh: String = _localize_hero_ids(str(md["zh"]))
		var is_sel := bool(md.get("selected", false))
		var recent_atk := bool(md.get("recent_atk", false))
		var occluded := bool(md.get("occluded", false))
		var is_behind := bool(md.get("behind", false))
		var dist_tiles := int(md.get("dist_tiles", 9))
		var thr := int(md.get("threat", 1))
		var is_uniq := bool(md.get("uniq", false))
		var att_i := int(md.get("att", 0))
		# Friendly sparks are ephemeral projectiles. Leave their team ring and
		# emissive silhouette clear, not a stack of duplicate combat plaques.
		if att_i>=3 and not is_sel and not recent_atk and _world._monsters.get(md.id,{}).get("move_mode","")=="foxfire":continue
		if is_behind:
			var dx_b := float(md.get("dir_x", 0.0))
			var edge_x := (vp_sz.x * 0.5) if absf(dx_b) < 0.35 else (vp_sz.x - 10.0 if dx_b > 0.0 else 10.0)
			var edge_y := vp_sz.y - 10.0 if absf(dx_b) < 0.85 else vp_sz.y * 0.58
			sp = Vector2(edge_x, edge_y)
		var off_l := is_behind and float(md.get("dir_x", 0.0)) < -0.35 or (not is_behind and sp.x < 16.0)
		var off_r := is_behind and float(md.get("dir_x", 0.0)) > 0.35 or (not is_behind and sp.x > vp_sz.x - 16.0)
		var off_t := (not is_behind) and sp.y < 16.0
		var off_b := (is_behind and absf(float(md.get("dir_x", 0.0))) < 0.85) or (not is_behind and sp.y > vp_sz.y - 16.0)
		var is_off := is_behind or off_l or off_r or off_t or off_b
		var note:=Tether.state(_world._monsters.get(md.id,{}),int(md.id)==last_block)
		if is_off:
			if int(md.get("att", 0)) >= 2 and not is_sel:
				continue
			if is_fp_view and not is_sel and not recent_atk and dist_tiles > 2:
				continue
			var arrow := "▼" if (is_behind and absf(float(md.get("dir_x", 0.0))) < 0.35) else ("▲" if off_t else ("▼" if (off_b and not off_l and not off_r) else ("◀" if off_l else "▶")))
			var short_zh := zh.substr(0, 4) if zh.length() > 4 else zh
			if is_uniq:
				short_zh = "★" + short_zh
			var suffix := " (身后)" if (is_behind and dist_tiles <= 1) else ("!" if recent_atk else ("⚠" if (att_i == 0 and thr >= 3) else ""))
			var tag := "%s %s%s" % [arrow, short_zh, suffix]
			var edge_font:=22 if note!=0 else 18
			if note!=0:tag+="   "+str(Tether.LABEL[note])
			var etw := _font_semi.get_string_size(tag, HORIZONTAL_ALIGNMENT_CENTER, -1, edge_font).x
			var ex := clampf(sp.x, etw * 0.5 + 18.0, vp_sz.x - etw * 0.5 - 18.0)
			var min_y:=34.
			var max_y:=vp_sz.y-40.
			if not (off_l or off_r) and off_b and _log_panel.visible:
				max_y=minf(max_y,_log_panel.get_global_rect().position.y-24.)
			var ey := clampf(sp.y, min_y, max_y)
			var side_cue := off_l or off_r
			var eh:=41. if note!=0 else 30.
			var er := Rect2(ex - etw * 0.5 - 10.0, ey - eh*.5, etw + 20.0, eh)
			er = _edge_cue(er, drawn_rects, side_cue, min_y if side_cue else 20. + etw*.5, max_y if side_cue else vp_sz.x - 20. - etw*.5)
			ex = er.get_center().x
			ey = er.get_center().y
			var bg_c := Color(0.42, 0.05, 0.04, 0.92) if recent_atk else (Color(0.28, 0.14, 0.04, 0.90) if is_sel else Color(0.24, 0.05, 0.04, 0.84))
			var bd_c := Color(1.0, 0.24, 0.18, 0.98) if recent_atk else (Color(1.0, 0.82, 0.30, 0.96) if is_sel else Color(1.0, 0.42, 0.28, 0.90))
			if note!=0:
				bd_c=Tether.RIM[note]
				bg_c=Color("723c14") if note==Tether.NET else Color("722119")
			if _world._monsters.has(md.id):
				_world.label_bounds[md.id]={"box":er,"grid":_world._monsters[md.id].grid,"note":note,"edge":true}
			Gallery._metal(_world_overlay,er,7.,bg_c,Color("130e19ea"))
			Gallery._border(_world_overlay,er,7.,bd_c,2.0 if (recent_atk or is_sel) else 1.5)
			_world_overlay.draw_string(_font_semi, Vector2(ex - etw * 0.5, ey + (8. if note!=0 else 6.)), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, edge_font, Color(1.0, 0.92, 0.78))
			continue
		var role_tags := ""
		if bool(md.get("cast", false)):
			role_tags += "[法]"
		if bool(md.get("rng", false)):
			role_tags += "[远]"
		var mspd_i := int(md.get("spd", 10))
		if mspd_i > 10:
			role_tags += "[快]"
		elif mspd_i > 0 and mspd_i < 10:
			role_tags += "[慢]"
		if role_tags != "":
			zh += " " + role_tags
		if bool(md["sleep"]):
			zh += " (眠)"
		if occluded and (is_sel or recent_atk or dist_tiles <= 4):
			zh += " [墙后]"
		var dmg := int(md["dmg"])
		var hp_frac := 1.0
		var bar_col := Color(0.28, 0.84, 0.42)
		match dmg:
			1:
				hp_frac = 0.78
				bar_col = Color(0.84, 0.82, 0.24)
			2:
				hp_frac = 0.55
				bar_col = Color(0.95, 0.62, 0.18)
			3:
				hp_frac = 0.30
				bar_col = Color(0.94, 0.32, 0.18)
			4:
				hp_frac = 0.12
				bar_col = Color(0.96, 0.14, 0.14)

		var prefix := ""
		if is_sel:
			prefix = "▼ "
		elif recent_atk:
			prefix = "！ "
		if is_uniq:
			prefix += "★ "
		elif att_i == 0 and thr >= 3:
			prefix += "⚠ "
		var disp_zh := prefix + zh
		var immediate:=att_i==0 and dist_tiles<=1
		var top:=_world.is_top_down()
		var fsz:=21 if immediate or is_sel or recent_atk or is_uniq else 18
		var tw := _font_semi.get_string_size(disp_zh, HORIZONTAL_ALIGNMENT_CENTER, -1, fsz).x
		# Measure the same text that will be painted. The reserved rectangle
		# is also the hit area, including state labels and any unusual gear.
		var extra:=.0
		var reserve_w:=maxf(72.,tw+20.)
		var chip_fs:=16 if immediate or is_sel or is_uniq else 15
		var chip_h:=float(chip_fs)+5.
		var chips:Array[Dictionary]=[]
		var span:=0.
		if note!=0:
			extra+=Tether.HEIGHT+3.
			reserve_w=maxf(reserve_w,Tether.WIDTH[note])
		for token in md.get("st",[]):
			if token=="net" and note!=Tether.COVER:continue
			var meta:=_mon_status_meta(str(token))
			if meta.is_empty():continue
			var width:=ceilf(_font_semi.get_string_size(str(meta.t),HORIZONTAL_ALIGNMENT_LEFT,-1,chip_fs).x)+12.
			if not chips.is_empty():span+=3.
			chips.append({"meta":meta,"w":width})
			span+=width
			if chips.size()==4:break
		if not chips.is_empty():
			extra+=chip_h+2.
			reserve_w=maxf(reserve_w,span)
		var gear:=""
		var gear_w:=0.
		if md.get("unus",false):
			gear=_localize_hero_ids(str(md.get("gear",""))).strip_edges()
			if gear!="":
				gear="装备  "+(gear.left(10)+"…" if gear.length()>10 else gear)
				gear_w=ceilf(_font_semi.get_string_size(gear,HORIZONTAL_ALIGNMENT_CENTER,-1,chip_fs).x)+12.
				extra+=chip_h+2.
				reserve_w=maxf(reserve_w,gear_w)
		var anchor:=sp
		if not is_fp_view:anchor.y-=32. if top else 5.
		var box:=ThreatLabels.place(anchor,Vector2(reserve_w,fsz+17.+extra),vp_sz,drawn_rects)
		if _world._monsters.has(md.id):
			_world.label_bounds[md.id]={"box":box,"grid":_world._monsters[md.id].grid,"note":note}
		sp=Vector2(box.get_center().x,box.end.y-extra-3.)
		var rim:=Color("f3a373") if att_i==0 else Color("a1dec7")
		if is_sel or is_uniq:rim=Color("ffda76")
		if recent_atk:rim=Color("ff6952")
		ThreatLabels.mark(_world_overlay,anchor,box,rim,top)
		var bg_rect:=Rect2(sp.x-tw*.5-9.,sp.y-fsz-14.,tw+18.,fsz+8.)
		var card_bg := Color(0.32, 0.05, 0.04, 0.90) if recent_atk else (Color(0.24, 0.08, 0.04, 0.90) if is_uniq else (Color(0.18, 0.08, 0.04, 0.88) if is_sel else Color(0.03, 0.04, 0.07, 0.76)))
		Gallery._metal(_world_overlay,bg_rect,6.,card_bg,Color("06101de9"))
		var name_col := _threat_name_color(att_i, thr, is_uniq, is_sel, recent_atk)
		if immediate and thr<2 and not recent_atk and not is_uniq:
			name_col=Color("fff1db")
			Gallery._border(_world_overlay,bg_rect,6.,rim,1.58)
		if is_sel or recent_atk or is_uniq or (att_i == 0 and thr >= 3):
			var bd_col := Color(1.0, 0.30, 0.22, 0.98) if recent_atk else (Color(1.0, 0.84, 0.24, 0.98) if (is_sel or is_uniq) else Color(1.0, 0.24, 0.20, 0.92))
			Gallery._border(_world_overlay,bg_rect,6.,bd_col,2.0 if (is_sel or is_uniq or recent_atk) else 1.5)
		_world_overlay.draw_string(_font_semi, Vector2(sp.x - tw * 0.5, sp.y - 12.0), disp_zh, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, name_col)

		# 血条（按伤势分段变色）
		var bw := 66.0 if (is_uniq or is_sel) else 58.0
		var brect := Rect2(sp.x - bw * 0.5, sp.y - 4.0, bw, 6.0)
		_world_overlay.draw_rect(brect.grow(1.2), Color("0d0608"), true)
		_world_overlay.draw_rect(brect, Color("381822"), true)
		_world_overlay.draw_rect(Rect2(brect.position, Vector2(bw*hp_frac,6.)),bar_col.darkened(.17))
		_world_overlay.draw_rect(Rect2(brect.position, Vector2(bw*hp_frac,2.)),bar_col.lightened(.29))

		var st_y:=sp.y+5.
		if note!=0:
			Tether.paint(_world_overlay,note,sp.x,st_y)
			st_y+=Tether.HEIGHT+3.
		var baseline:=roundf((chip_h+_font_semi.get_ascent(chip_fs)-_font_semi.get_descent(chip_fs))*.5)
		if not chips.is_empty():
			var cx:=roundf(sp.x-span*.5)
			for ch in chips:
				var cr:=Rect2(cx,st_y,ch.w,chip_h)
				var info:Dictionary=ch.meta
				_world_overlay.draw_rect(cr,info.bg,true)
				_world_overlay.draw_rect(Rect2(cr.position,Vector2(2.,chip_h)),Color(info.fg,.68))
				_world_overlay.draw_string(_font_semi,Vector2(cx+6.,st_y+baseline),str(info.t),HORIZONTAL_ALIGNMENT_LEFT,-1,chip_fs,info.fg)
				cx+=float(ch.w)+3.
			st_y+=chip_h+2.
		if gear!="":
			var x0:=roundf(sp.x-gear_w*.5)
			_world_overlay.draw_rect(Rect2(x0,st_y,gear_w,chip_h),Color("321742f0"),true)
			_world_overlay.draw_string(_font_semi,Vector2(x0+6.,st_y+baseline),gear,HORIZONTAL_ALIGNMENT_LEFT,-1,chip_fs,Color("f9cfff"))

	# 绘制实时战斗伤害/击杀飘字
	_trail.draw_find(_world_overlay,drawn_rects,loot)
	var pops:=_world.get_projected_popups()
	if pops.is_empty():return
	# Reserve nameplates and the main HUD. A pulse on a fresh hit is a
	# baseline offset, not a rescale of the font on every draw.
	if hero_safe.has_area():drawn_rects.erase(hero_safe)
	pops.reverse()
	for p in pops:
		var sp:Vector2=p.screen
		var txt:String=p.text
		var col:Color=p.col
		col.a=float(p.alpha)
		var font_px:=33 if p.score else 23
		if txt.begins_with("暴击"):font_px=33
		if p.hero:sp.x-=39.
		if p.score and not _world.reduced_motion:sp.y-=6.*sin(PI*smoothstep(.0,.27,float(p.frac)))
		var size:=Vector2(_font_bold.get_string_size(txt,HORIZONTAL_ALIGNMENT_CENTER,-1,font_px).x+12.,font_px+8.)
		var loc:=sp-size*.5
		if loc.x<0. or loc.x+size.x>vp_sz.x or loc.y<-size.y:continue
		loc.y=clampf(loc.y,72.,vp_sz.y-63.)
		var placed:=false
		for d in [Vector2.ZERO,Vector2(0.,-1.),Vector2(0.,-2.),Vector2(-1.,0.),Vector2(1.,0.),Vector2(0.,1.)]:
			var box:=Rect2((loc+d*size).round(),size)
			if box.position.y<70. or box.position.x<1. or box.end.x>=vp_sz.x or box.end.y>vp_sz.y:continue
			var pass0:=true
			for old:Rect2 in drawn_rects:
				if old.intersects(box):
					pass0=false
					break
			if not pass0:continue
			var at:=box.position+Vector2(6.,font_px+1.)
			drawn_rects.append(box)
			_world_overlay.draw_string_outline(_font_bold,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,6,Color(.009,.013,.026,col.a*.952))
			_world_overlay.draw_string(_font_bold,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,col)
			placed=true
			break
		if not placed:continue


func _draw_minimap_footer() -> void:
	if not _in_game or not _world:return
	var hud:=_map_footer
	var sz:=hud.size
	var known:Dictionary=_world.chart.sites
	var here:=str(_world.chart.known.get(_world._dcss_grid,""))
	var down:int=known.get("stairs_down",[]).size()
	var k:=here if here in MapKey.WAYPOINTS else "stairs_down"
	const MapArt=MapKey.Art
	hud.draw_rect(Rect2(Vector2.ZERO,sz),Color("071120f8"))
	hud.draw_line(Vector2.ZERO,Vector2(sz.x,0),Color("a9966c88"),1.)
	var c:=Vector2(15,sz.y*.5)
	MapKey.badge(hud,c,k,10.)
	var s:=MapKey.say("下楼 %d 处","Down · %d")%down
	if down==0:s=MapKey.say("未发现","Not found")
	if here==k:s=MapKey.say("脚下 · ","Here · ")+MapKey.say("下楼","Down")
	if here=="stairs_up":s=MapKey.say("脚下 · 上楼","Here · Up")
	if here=="escape_up":s=MapKey.say("地牢出口","Exit")
	MapArt.write(hud,s,Vector2(32,sz.y*.5+6.),17,MapKey.hue(k) if down>0 or here==k else MapArt.MUTE,124.,HORIZONTAL_ALIGNMENT_LEFT,true)
	MapArt.write(hud,MapKey.say("展开","Map"),Vector2(sz.x-88,sz.y*.5+6.),18,MapArt.GOLD,55.,HORIZONTAL_ALIGNMENT_RIGHT,true)
	var p:=Vector2(sz.x-16.,sz.y*.5)
	for sign0:float in [-1.,1.]:
		var dir:=Vector2(1,-1)*sign0
		hud.draw_polyline(PackedVector2Array([p+Vector2(dir.x,-dir.y*7.),p+Vector2(-dir.x*7.,-dir.y*7.),p+Vector2(-dir.x*7.,dir.y)]),MapArt.GOLD,1.65,true)
	hud.draw_line(p-Vector2(6,6),p+Vector2(6,6),MapArt.GOLD,1.65,true)

func _refresh_minimap()->void:
	if not _in_game or not is_instance_valid(_minimap_canvas):return
	if _minimap_visible:
		_minimap_canvas.refresh()
		_map_footer.queue_redraw()
	if is_instance_valid(_atlas) and _atlas.visible:_atlas.changed()


# ==============================================================================
#  5. 横屏摇杆、3D 镜头滑屏、点地寻路与键盘联调输入
# ==============================================================================

var _overlay_was_nonempty := false


func _process(delta: float) -> void:
	if _route.expired(delta):_route_failed()
	if _in_chargen and not _in_game and not _is_dead and not _returning_to_lobby:
		if not _menu_overlay.visible and not _title_overlay.visible:
			_chargen_wait_t += delta
			if _chargen_wait_t >= 0.16:
				_title_overlay.loading(1, 1)
				_title_status_lbl.text = MapKey.say("正在生成地牢，请稍候…", "Generating dungeon, please wait…")
				_title_overlay.visible = true
		else:
			_chargen_wait_t = 0.0
	if _returning_to_lobby and not _is_dead and not _client.is_core_connected() and not _client._connecting:
		_return_pulse_cd -= delta
		if _return_pulse_cd <= 0.0:
			_return_pulse_cd = 1.2
			_client.stop_core()
			_client.start_core()
	if _in_game: _checkpoint.poll(self)
	if _in_game and is_instance_valid(_world):
		if not _is_dead and not _returning_to_lobby and _journal.active() and _journal.has_alerts():_show_journal_alerts()
		var view=_world._encounter
		view.choosing=_input_mode in [2,3,4]
		view.target=_turns.frame_grid()
		var fixed:bool=_input_mode in [2,3,4] and (view.target==_turns.EMPTY or view.manual or _world.reduced_motion or _world.cam_preset!=0)
		var hud_busy:bool=_menu_overlay.visible or _sys_menu_panel.visible or _turns.adjusting() or _risk.visible or _rise.visible or _atlas.visible
		view.held=fixed or hud_busy or not _cam_touches.is_empty() or (not OS.has_feature("mobile") and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if _scenic.visible and (not _in_game or _is_dead or _input_mode != 1 or _menu_overlay.visible or _prompt_bar.visible or _danger_banner.visible):
		_scenic.leave()
	if _is_dead and (_world.visible or _play_hud.visible) and _death_overlay.visible and _death_overlay.modulate.a>=.998:
		# Once the report fully covers the floor, keep the core and effects clocks
		# alive but stop issuing all of its hidden mesh draws.
		_world.hide()
		_play_hud.hide()
		_world_overlay.queue_redraw()
		_overlay_was_nonempty=false
	if _world_overlay and _in_game and not _scenic.visible and _world.visible:
		var has_overlay: bool = _turns.has_cursor() or _trail.may_point() or (_world._vault != null and _world._vault._active and _world._vault._altar.visible) or (not _world._monsters.is_empty()) or (not _world.floating_popups.is_empty()) or (not _world._cloud_nodes.is_empty()) or (not _world._prop_nodes.is_empty())
		if has_overlay or _overlay_was_nonempty:
			_world_overlay.queue_redraw()
			_overlay_was_nonempty = has_overlay
	if _danger_banner_t > 0.0:
		_danger_banner_t -= delta
		if _danger_banner_t <= 0.0 and _danger_banner:
			_danger_banner.visible = false
	# 手机单指长按（>=0.42s 且未拖动）直接弹出该怪物或地形格的完整中文百科详情
	if _in_game and _input_mode == 1 and not _turns.forced and not _is_dead and not _menu_overlay.visible and _cam_touches.size() == 1:
		var tk_arr := _cam_touches.keys()
		var td_lp: Dictionary = _cam_touches[tk_arr[0]]
		if not bool(td_lp["dragged"]) and not bool(td_lp.get("inspected", false)):
			var held := (Time.get_ticks_msec() / 1000.0) - float(td_lp["time"])
			if held >= 0.42:
				td_lp["inspected"] = true
				td_lp["dragged"] = true
				_inspect_world_at_screen(td_lp["start"] as Vector2)

	if _is_dead:
		if _awaiting_report>0.:
			_awaiting_report-=delta
			if _awaiting_report<=0.:_present_result()
		if _returning_to_lobby:
			_return_pulse_cd -= delta
			if _return_pulse_cd <= 0.0:
				_return_pulse_cd = 0.55
				_return_pulse_step += 1
				if _client.is_core_connected():
					# 仅在尚未收到 exit_reason 时补发一次 Space 关闭 game-over/more；一旦收到 exit_reason 立即停发，避免把多余按键灌进即将打开的 UIStartupMenu！
					if not _saw_exit_reason and _return_pulse_step <= 8:
						_client.send_key(32)
				elif _return_pulse_step >= 3:
					_client.stop_core()
					_client.start_core()
					_return_pulse_step = 0
		if _auto_dir != "":
			_run_auto_playtest(delta)
		return

	if _in_game and not _menu_overlay.visible and not _scenic.visible:
		if _hurt_alpha > 0.001 and _hurt_overlay:
			_hurt_alpha = maxf(0.0, _hurt_alpha - delta * 1.35)
			_hurt_overlay.color.a = _hurt_alpha

		if _world._hero_grid != _last_hud_grid:
			_last_hud_grid = _world._hero_grid
			_refresh_context_button()
			_minimap_dirty = true
			_minimap_cd = 0.0
		if _minimap_dirty and _minimap_canvas:
			_minimap_cd -= delta
			if _minimap_cd <= 0.0:
				_minimap_dirty = false
				_minimap_cd = 0.14
				_refresh_minimap()
	if _auto_dir != "":
		_run_auto_playtest(delta)


func _dir_key_for_delta(dx: int, dy: int) -> String:
	if dx == -1 and dy == 0: return "h"
	if dx == 1 and dy == 0: return "l"
	if dx == 0 and dy == -1: return "k"
	if dx == 0 and dy == 1: return "j"
	if dx == -1 and dy == -1: return "y"
	if dx == 1 and dy == -1: return "u"
	if dx == -1 and dy == 1: return "b"
	if dx == 1 and dy == 1: return "n"
	return ""


func _sync_cam_buttons() -> void:
	var names := ["斜俯", "一视", "特写", "顶视"]
	if _btn_cam:
		_btn_cam.text = names[_world.cam_preset % 4]
	if _btn_fp:
		var is_fp := _world.is_first_person()
		_btn_fp.text = "退出一视" if is_fp else "第一视角"
		_style_hud_chip(_btn_fp, is_fp, 16)
	if _btn_cam_lock:
		var lk := _world.camera_locked
		_btn_cam_lock.text = "已锁" if lk else "锁视角"
		_style_hud_chip(_btn_cam_lock, lk, 15)


func _on_toggle_cam_lock() -> void:
	_world.play_ui_click()
	_world.set_camera_locked(not _world.camera_locked)
	_sync_cam_buttons()


func _on_cycle_camera() -> void:
	_world.play_ui_click()
	_world.set_cam_preset((_world.cam_preset + 1) % 4)
	_sync_cam_buttons()


func _on_toggle_first_person() -> void:
	_world.play_ui_click()
	_world.set_cam_preset(0 if _world.is_first_person() else 1)
	_sync_cam_buttons()


func _on_mark_wall_pressed() -> void:
	if _world == null or not _in_game or _is_dead:
		return
	var msg := _world.try_mark_facing_wall()
	if msg != "":
		_append_log_line("[color=#e8e6dc]%s[/color]" % msg)
		while _log_lines.size() > 28:
			_log_lines.pop_front()
		_refresh_log_view()
	if _minimap_canvas:
		_refresh_minimap()


func _append_hud_note(msg: String) -> void:
	if msg == "":
		return
	_append_log_line("[color=#e8e6dc]%s[/color]" % msg)
	while _log_lines.size() > 28:
		_log_lines.pop_front()
	_refresh_log_view()


func _on_hero_hurt(intensity: float) -> void:
	_hurt_alpha = clampf(0.14 + intensity * 0.20, 0.14, 0.34)
	if _hurt_overlay:
		_hurt_overlay.color.a = _hurt_alpha


func _on_target_changed(_mid: int) -> void:
	_refresh_target_info_bar()
	if _world_overlay:
		_world_overlay.queue_redraw()


static func _threat_name_color(att: int, thr: int, is_uniq: bool, is_sel: bool, recent_atk: bool) -> Color:
	if att >= 3:
		return Color(0.46, 0.96, 0.62)
	if att >= 1:
		return Color(0.62, 0.84, 1.0)
	if recent_atk:
		return Color(1.0, 0.80, 0.74)
	if is_uniq:
		return Color(1.0, 0.86, 0.34)
	if thr >= 3:
		return Color(1.0, 0.38, 0.34)
	if thr == 2:
		return Color(1.0, 0.82, 0.34)
	if thr == 0:
		return Color(0.76, 0.80, 0.86)
	return Color(1.0, 0.92, 0.62) if is_sel else Color(1.0, 0.94, 0.86)


static func _mon_status_meta(code: String) -> Dictionary:
	match code:
		# Public flags describe a condition. They cannot guarantee the next
		# action will be a stab or that a poison stack will kill this enemy.
		"stab": return {"t": "有破绽", "bg": Color("0a4d48ef"), "fg": Color(0.78, 1.0, 0.94)}
		"berserk": return {"t": "狂暴!", "bg": Color(0.64, 0.08, 0.08, 0.94), "fg": Color(1.0, 0.90, 0.82)}
		"haste": return {"t": "加速!", "bg": Color(0.56, 0.40, 0.06, 0.92), "fg": Color(1.0, 0.96, 0.72)}
		"mirror": return {"t": "反伤!", "bg": Color(0.54, 0.12, 0.58, 0.94), "fg": Color(1.0, 0.86, 1.0)}
		"silent": return {"t": "静默光环", "bg": Color(0.28, 0.28, 0.34, 0.92), "fg": Color(0.96, 0.96, 1.0)}
		"might": return {"t": "力量", "bg": Color(0.48, 0.24, 0.08, 0.90), "fg": Color(1.0, 0.88, 0.72)}
		"agile": return {"t": "敏捷", "bg": Color(0.16, 0.36, 0.48, 0.90), "fg": Color(0.82, 0.96, 1.0)}
		"resist": return {"t": "抗性", "bg": Color(0.26, 0.32, 0.56, 0.90), "fg": Color(0.86, 0.90, 1.0)}
		"rmsl": return {"t": "偏矢", "bg": Color(0.18, 0.38, 0.42, 0.90), "fg": Color(0.80, 0.98, 1.0)}
		"regen": return {"t": "再生", "bg": Color(0.14, 0.42, 0.22, 0.90), "fg": Color(0.80, 1.0, 0.84)}
		"invis": return {"t": "隐身", "bg": Color(0.24, 0.28, 0.44, 0.90), "fg": Color(0.82, 0.88, 1.0)}
		"pois3": return {"t": "重度中毒", "bg": Color(0.10, 0.48, 0.12, 0.94), "fg": Color(0.76, 1.0, 0.72)}
		"pois2": return {"t": "中度中毒", "bg": Color(0.12, 0.40, 0.14, 0.92), "fg": Color(0.78, 1.0, 0.76)}
		"pois": return {"t": "中毒", "bg": Color(0.14, 0.34, 0.16, 0.88), "fg": Color(0.80, 1.0, 0.80)}
		"para": return {"t": "麻痹", "bg": Color(0.38, 0.38, 0.42, 0.92), "fg": Color(1.0, 1.0, 1.0)}
		"petr": return {"t": "石化", "bg": Color(0.34, 0.32, 0.30, 0.92), "fg": Color(0.92, 0.90, 0.86)}
		"conf": return {"t": "混乱", "bg": Color(0.50, 0.14, 0.46, 0.92), "fg": Color(1.0, 0.84, 0.98)}
		"blind": return {"t": "失明", "bg": Color(0.22, 0.24, 0.36, 0.90), "fg": Color(0.84, 0.88, 0.98)}
		"slow": return {"t": "减速", "bg": Color(0.14, 0.28, 0.52, 0.90), "fg": Color(0.80, 0.92, 1.0)}
		"fear": return {"t": "逃跑", "bg": Color(0.42, 0.34, 0.10, 0.90), "fg": Color(1.0, 0.94, 0.72)}
		"net": return {"t": "束缚", "bg": Color(0.38, 0.28, 0.14, 0.90), "fg": Color(0.98, 0.90, 0.74)}
		"burn": return {"t": "身缠火焰", "bg": Color(0.58, 0.22, 0.06, 0.92), "fg": Color(1.0, 0.92, 0.76)}
		"corr": return {"t": "腐蚀", "bg": Color(0.38, 0.46, 0.08, 0.90), "fg": Color(0.96, 1.0, 0.72)}
		"weak": return {"t": "虚弱", "bg": Color(0.32, 0.18, 0.42, 0.90), "fg": Color(0.92, 0.84, 1.0)}
		"vitr": return {"t": "脆化", "bg": Color(0.34, 0.22, 0.38, 0.90), "fg": Color(0.96, 0.88, 1.0)}
		"vex": return {"t": "烦乱", "bg": Color(0.44, 0.18, 0.36, 0.90), "fg": Color(1.0, 0.84, 0.94)}
		"drain": return {"t": "衰弱", "bg": Color(0.28, 0.20, 0.32, 0.88), "fg": Color(0.88, 0.82, 0.94)}
		"charm": return {"t": "魅惑", "bg": Color(0.52, 0.18, 0.40, 0.90), "fg": Color(1.0, 0.86, 0.94)}
		"sum": return {"t": "召唤", "bg": Color(0.14, 0.34, 0.42, 0.86), "fg": Color(0.80, 0.96, 1.0)}
		"unaware": return {"t": "未觉", "bg": Color(0.20, 0.28, 0.36, 0.86), "fg": Color(0.84, 0.92, 0.98)}
		_: return {}


# Shared space above the player. A long translated prompt can add a line
# without displacing its reply buttons or masking a simultaneous warning.
func _position_alerts() -> void:
	var y := 16.
	for strip:PanelContainer in [_target_bar, _target_info_panel, _prompt_bar, _danger_banner]:
		if not is_instance_valid(strip) or not strip.visible:continue
		var h := maxf(60.,strip.get_combined_minimum_size().y)
		if not is_equal_approx(strip.offset_top,y) or not is_equal_approx(strip.offset_bottom,y+h):
			strip.offset_top = y
			strip.offset_bottom = y + h
		y += h + 9.


func _draw_target_portrait()->void:
	var o:=_target_portrait
	var r:=Rect2(Vector2.ZERO,o.size).grow(-1.)
	if _target_species<0:
		MenuArt._emblem(o,"reticle",Color("f3c474"))
		return
	Journal.Index.paint(o,_target_species,r,1.06)
	o.draw_rect(r,Color("e6bd7e"),false,1.7)


func _refresh_target_info_bar() -> void:
	if _target_info_panel == null or _target_info_lbl == null or _world == null:
		return
	if not _in_game or _is_dead or (_target_bar and _target_bar.visible):
		_target_info_panel.visible = false
		return
	var info := _world.get_selected_monster_info()
	if info.is_empty():
		_target_info_panel.visible = false
		return
	var nm := _localize_hero_ids(str(info["zh"]))
	var kind:=Journal.Index.foe_id(nm)
	if kind>=0 and not _journal.book.has(str(kind)):kind=-1
	if _target_species!=kind:
		_target_species=kind
		_target_portrait.queue_redraw()
	var thr := int(info.get("threat", 1))
	var uniq := bool(info.get("uniq", false))
	var att := int(info.get("att", 0))
	var thr_labels: Array[String] = ["极弱", "普通", "较强", "极危"]
	var thr_hexes: Array[String] = ["#b8c2d0", "#f4ecd8", "#ffd157", "#ff5e57"]
	var thr_txt: String = "友方" if att >= 3 else ("中立" if att >= 1 else thr_labels[clampi(thr, 0, 3)])
	var thr_hex: String = "#75f59e" if att >= 3 else ("#9ed6ff" if att >= 1 else thr_hexes[clampi(thr, 0, 3)])
	var head := "[color=%s][b]%s%s[/b]  %s[/color]" % [thr_hex, "★" if uniq else "", nm, thr_txt]
	var tags: PackedStringArray = PackedStringArray()
	var mhp := str(info.get("mhp", "")).replace("about ", "约")
	if mhp != "":
		tags.append("生命%s" % mhp)
	tags.append("甲%d 闪%d" % [int(info.get("ac", 0)), int(info.get("ev", 10))])
	var wlp := clampi(int(info.get("wl", 0)), 0, 5)
	if wlp > 0:
		tags.append("意%s" % "○".repeat(wlp))
	tags.append("距%d格" % int(info.get("dist_tiles", 1)))
	if bool(info.get("cast", false)):
		tags.append("[color=#a2b8ff]施法[/color]")
	if bool(info.get("rng", false)):
		tags.append("[color=#7cecff]远程[/color]")
	var spd := int(info.get("spd", 10))
	if spd > 10:
		tags.append("[color=#ffd157]高速[/color]")
	elif spd > 0 and spd < 10:
		tags.append("[color=#a6c4e8]低速[/color]")
	var gear := _localize_hero_ids(str(info.get("gear", "")))
	if gear != "":
		tags.append("[color=#f2c4ff]装备%s[/color]" % gear)
	var st_names: PackedStringArray = PackedStringArray()
	for sv in (info.get("st", []) as Array):
		var meta := _mon_status_meta(str(sv))
		if not meta.is_empty():
			st_names.append(str(meta["t"]))
			if st_names.size() >= 3:
				break
	if not st_names.is_empty():
		tags.append("[color=#9cf5d8][%s][/color]" % "/".join(st_names))
	var line:="%s    [color=#ae8f59]◆[/color]    %s" % [head, "  ·  ".join(tags)]
	if _target_info_lbl.text!=line:_target_info_lbl.text=line
	_target_info_panel.visible = true


# All direct monster inspection paths use a visible, live actor in
# command mode. Right click asks DCSS for information and never fires.
func _read_actor(mid:int,click_sound:=true)->bool:
	if _input_mode!=1 or not _turns.open() or _turns.forced or _sys_menu_panel.visible or _prompt_bar.visible:return false
	if mid<=0 or not _world._monsters.has(mid):return false
	if _world._dying_monsters.has(mid) or _world._missing_monsters.has(mid):return false
	var target:Vector2i=_world._monsters[mid].grid
	if int(_world.cells.get(target,{}).get("hv",0))!=2:return false
	if click_sound:_world.play_ui_click()
	_client.send_click_abs(target.x,target.y,3)
	return true

func _on_inspect_selected_monster() -> void:
	_read_actor(_world.selected_monster_id)


func _inspect_world_at_screen(pos: Vector2) -> void:
	if _input_mode != 1 or not _turns.open() or _turns.forced:
		return
	var mid := _world.select_monster_at_screen(pos)
	if mid != 0:
		_read_actor(mid,false)
		return
	var g := _world.screen_to_grid(pos)
	if g.x > -900:
		_world.play_ui_click()
		_client.send_click_abs(g.x, g.y, 3)


func _check_fp_danger_alert() -> void:
	if _danger_banner == null or _danger_lbl == null or _world == null or not _in_game or _is_dead:
		return
	if not _world.is_first_person():
		return
	var info := _world.count_awake_hostiles()
	var total := int(info["total"])
	var thr := int(info["top_threat"])
	var uniq := bool(info["top_uniq"])
	var tid := int(info["top_id"])
	var tname := _localize_hero_ids(str(info["top_name"]))
	if (uniq or thr >= 3) and tid != 0 and not _warned_danger_ids.has(tid):
		_warned_danger_ids[tid] = true
		_danger_lbl.text = "⚠ 发现%s：%s，建议切俯视观察！" % ["精英" if uniq else "极危目标", tname]
		_danger_banner.visible = true
		_danger_banner_t = 4.5
	elif total >= 3 and (Time.get_ticks_msec() / 1000.0 - _warned_surround_t) > 12.0:
		_warned_surround_t = Time.get_ticks_msec() / 1000.0
		_danger_lbl.text = "⚠ 周围有 %d 只敌对怪物，建议切俯视看清站位！" % total
		_danger_banner.visible = true
		_danger_banner_t = 4.0


func _on_log_gui_input(event: InputEvent) -> void:
	if OS.has_feature("mobile") and event is InputEventMouseButton:return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_toggle_log_expand()
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_toggle_log_expand()


func _toggle_log_expand() -> void:
	_log_expanded = not _log_expanded
	_log_rt.scroll_active = _log_expanded
	_refresh_log_view()


func _cancel_dialog() -> void:
	_grimoire.cancel()
	if _grimoire.sent():return
	if _training.back():return
	if _pack.close_or_cancel():return
	if not _in_game and _in_chargen and _menu_overlay.visible:
		var top: Dictionary = _active_ui_stack.back() if not _active_ui_stack.is_empty() else {}
		var top_type := str(top.get("type", ""))
		if top_type == "newgame-choice":
			var raw_title := DcssClient._strip_dcss_tags(str(top.get("title", ""))).to_lower()
			var raw_prompt := DcssClient._strip_dcss_tags(str(top.get("prompt", ""))).to_lower()
			var is_equip := "初始武器" in raw_prompt or "weapon" in raw_prompt
			var is_career := (not is_equip) and ("职业" in raw_title or "background" in raw_title or "职业" in _menu_title_lbl.text)
			if is_career or is_equip:
				for ch in _menu_vbox.find_children("*", "BaseButton", true, false):
					ch.disabled = true
				_world.play_ui_click()
				_menu_more_lbl.text = MapKey.say("正在返回种族选择…", "Returning to species selection…") if is_career else MapKey.say("正在返回重新选择…", "Returning to character setup…")
				# On C_JOB, Space (32 -> M_ABORT) cleanly returns to species selection without aborting core;
				# on weapon selection, Esc (27) cleanly steps back into _choose_char without exiting core.
				_client.send_key(32 if is_career else 27)
				return
		_world.play_ui_click()
		_return_to_lobby_after_chargen_abort()
		_client.send_key(113 if top_type == "newgame-random-combo" else 27)
		return
	_in_crt_menu = false
	_crt_menu_rt = null
	_client.send_key(27)
	_menu_overlay.visible = false


func _notification(what:int) -> void:
	if not is_inside_tree() or not is_instance_valid(_turns):return
	if what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		if is_instance_valid(_world):_world._soundscape.focus(true)
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		if is_instance_valid(_atlas):_atlas.dismiss()
		if is_instance_valid(_world):_world._soundscape.focus(false)
		_turns.release_all()
		if is_instance_valid(_death_overlay):_death_overlay.suspend()
		_grimoire.cancel()
		_training.cancel_digit()
		if is_instance_valid(_pack):_pack.cancel_route()
		if is_instance_valid(_risk):_risk.dismiss()
		_checkpoint.poll(self, true)
		if _journal.active():_journal.flush()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(_prompt_modal) and _prompt_modal.visible:
			_prompt_modal.cancel()
			return
		if is_instance_valid(_atlas) and _atlas.visible:
			_atlas.dismiss()
			return
		_grimoire.cancel()
		if is_instance_valid(_risk) and _risk.visible:
			_risk.dismiss()
			return
		if is_instance_valid(_rise) and _rise.visible:
			_rise.back()
			return
		if is_instance_valid(_codex) and _codex.visible:
			_codex.dismiss()
			return
		if _death_overlay.visible:
			_death_overlay.android_back()
			return
		if _title_overlay.visible and _title_overlay.back():return
		if _scenic.visible: _scenic.leave()
		elif _menu_overlay.visible: _cancel_dialog()
		elif _in_game and not _is_dead: _turns.back_out()


func _input(event: InputEvent) -> void:
	if is_instance_valid(_prompt_modal) and _prompt_modal.visible:
		if event is InputEventKey:
			if event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
				_prompt_modal.cancel()
				get_viewport().set_input_as_handled()
			elif not _prompt_modal.is_editing_text():
				get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_atlas) and _atlas.visible:
		if event is InputEventKey:
			if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:_atlas.dismiss()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_turns) and _turns.orders.visible:
		if event is InputEventKey:
			if event.pressed and not event.echo:
				var code:int=27 if event.keycode==KEY_ESCAPE else int(event.unicode)
				if code==27 or code==33 or _turns.orders.offered.has(code):_turns.answer(code)
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_risk) and _risk.visible:
		if event is InputEventKey:
			if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:_risk.dismiss()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_rise) and _rise.visible:
		if event is InputEventKey:
			_rise.key(event)
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_codex) and _codex.visible:
		if event is InputEventKey:
			if event.pressed and event.keycode==KEY_ESCAPE and not event.echo:_codex.dismiss()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_death_overlay) and _death_overlay.visible:
		if event is InputEventKey:
			if _death_overlay.replay.visible:_death_overlay.replay.key(event)
			elif event.pressed and event.keycode==KEY_ESCAPE and not event.echo:_death_overlay.android_back()
			get_viewport().set_input_as_handled()
		return
	if not _in_game or _is_dead or _scenic.visible or not is_instance_valid(_turns):return
	if _turns.adjusting():
		if event is InputEventKey:
			if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:_turns.back_out()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and event.pressed:
		# A second contact cancels the first action, including any camera tap.
		if _turns.pad.finger != -2 and event.index != _turns.pad.finger:
			_turns.pad.cancel()
			get_viewport().set_input_as_handled()
			return
		for td in _cam_touches.values():td["dragged"]=true
	if not event is InputEventKey or not event.pressed or event.echo:return
	var key:=event as InputEventKey
	_grimoire.cancel()
	if _training.current():_training.cancel_digit(true)
	if _grimoire.sent():
		get_viewport().set_input_as_handled()
		return
	if key.keycode==KEY_ESCAPE:
		if _menu_overlay.visible:_cancel_dialog()
		else:_turns.back_out()
		get_viewport().set_input_as_handled()
		return
	if _pack.inspecting() or _pack.navigating():
		get_viewport().set_input_as_handled()
		return
	if key.keycode==KEY_F6 and not _menu_overlay.visible:
		_on_cycle_camera()
		return
	var n:=key.unicode
	match key.keycode:
		KEY_ENTER,KEY_KP_ENTER:n=13
		KEY_TAB:n=112 if key.shift_pressed else 9
		KEY_BACKSPACE:n=8
		KEY_UP,KEY_KP_8:n=107
		KEY_DOWN,KEY_KP_2:n=106
		KEY_LEFT,KEY_KP_4:n=104
		KEY_RIGHT,KEY_KP_6:n=108
		KEY_HOME,KEY_KP_7:n=121
		KEY_END,KEY_KP_1:n=98
		KEY_PAGEUP,KEY_KP_9:n=117
		KEY_PAGEDOWN,KEY_KP_3:n=110
		KEY_KP_5:n=53
		KEY_KP_PERIOD:n=46
	if key.ctrl_pressed and key.keycode>=KEY_A and key.keycode<=KEY_Z:
		n=key.keycode-KEY_A+1
	elif n>=97 and n<=122 and key.keycode!=KEY_TAB:
		if key.ctrl_pressed:n-=96
		elif key.shift_pressed:n-=32
	if n<=0 or n>=128:return
	get_viewport().set_input_as_handled()
	if _menu_overlay.visible:
		if not _grimoire.key_from_list(n):
			if _pack.visible:_pack.note_key(n)
			else:Choices.note_key(self,n)
			_client.send_key(n)
	elif _turns.guide.visible or _turns.forced:
		return
	elif _input_mode==1:
		_close_hud_popups()
		_turns._issue(n)
	else:
		_turns.answer(n)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_prompt_modal) and _prompt_modal.visible:return
	if is_instance_valid(_atlas) and _atlas.visible:return
	if is_instance_valid(_turns) and _turns.orders.visible:return
	if is_instance_valid(_risk) and _risk.visible:return
	if is_instance_valid(_rise) and _rise.visible:return
	if not _in_game or _is_dead or _scenic.visible or _menu_overlay.visible or _turns.adjusting():return
	if event is InputEventScreenTouch:
		var st:=event as InputEventScreenTouch
		if st.pressed:
			_cam_touches[st.index]={"start":st.position,"last":st.position,"time":Time.get_ticks_msec()/1000.0,"dragged":not _cam_touches.is_empty()}
			if _cam_touches.size()==2:
				var ks:=_cam_touches.keys()
				_pinch_prev_dist=(_cam_touches[ks[0]]["last"] as Vector2).distance_to(_cam_touches[ks[1]]["last"] as Vector2)
		else:
			if _cam_touches.has(st.index):
				var td: Dictionary = _cam_touches[st.index]
				_cam_touches.erase(st.index)
				var elapsed := (Time.get_ticks_msec() / 1000.0) - float(td["time"])
				if not st.canceled and not bool(td["dragged"]) and elapsed < 0.38:
					_turns.tap(st.position)

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if _cam_touches.has(sd.index):
			var td: Dictionary = _cam_touches[sd.index]
			var prev_p: Vector2 = td["last"]
			td["last"] = sd.position
			if (sd.position - (td["start"] as Vector2)).length() > 14.0:
				td["dragged"] = true
			if _cam_touches.size() == 1:
				var rel := sd.position - prev_p
				_world.orbit_camera(rel.x, rel.y)
			elif _cam_touches.size() >= 2:
				var ks := _cam_touches.keys()
				var dist := (_cam_touches[ks[0]]["last"] as Vector2).distance_to(_cam_touches[ks[1]]["last"] as Vector2)
				if _pinch_prev_dist > 10.0:
					_world.zoom_camera((_pinch_prev_dist - dist) * 0.025)
				_pinch_prev_dist = dist

	# 桌面端鼠标操控（安卓/iOS 端严禁响应触摸仿真鼠标事件，防止摇杆抬手误触发点地回走！）
	elif event is InputEventMouseButton:
		if OS.get_name() in ["Android", "iOS"]:
			return
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_rmb_dragging = true
				_rmb_down_pos = mb.position
				_rmb_dragged = false
			else:
				_rmb_dragging = false
				if not _rmb_dragged:
					_inspect_world_at_screen(mb.position)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_world.zoom_camera(-0.9)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_world.zoom_camera(0.9)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_lmb_down_pos = mb.position
				_lmb_down_time = Time.get_ticks_msec() / 1000.0
			else:
				if mb.position.distance_to(_lmb_down_pos) < 12.0 and (Time.get_ticks_msec() / 1000.0 - _lmb_down_time) < 0.35:
					_turns.tap(mb.position)

	elif event is InputEventMouseMotion and _rmb_dragging:
		if OS.get_name() in ["Android", "iOS"]:
			return
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_rmb_down_pos) > 8.0:
			_rmb_dragged = true
		_world.orbit_camera(mm.relative.x, mm.relative.y)


# ==============================================================================
#  6. 桌面端自动化端到端联调验收截图（验证开局、进图、自动探索战斗、背包菜单）
# ==============================================================================

func _run_auto_playtest(delta: float) -> void:
	_auto_t += delta
	if _auto_stage == 0 and _auto_t >= 2.0 and _client.is_core_connected():
		_save_shot("00_lobby.png")
		_auto_stage = 1
		_start_quick_role(QUICK_ROLES[0])
		_auto_t = 0.0
	elif _auto_stage == 1 and _in_game and not _world.cells.is_empty():
		_auto_stage = 10
		_auto_t = 0.0
	elif _auto_stage == 10 and _auto_t >= 1.2:
		_auto_stage = 2
		_client.send_char("o") # 自动探索走出出生点寻找怪物与火把走廊
		_auto_t = 0.0
	elif _auto_stage == 2 and _auto_t >= 2.2:
		var has_mon := false
		for mid in _world._monsters.keys():
			if not bool(_world._monsters[mid].get("is_plant", false)):
				has_mon = true
				break
		if has_mon or _auto_t >= 5.2:
			_auto_stage = 3
			# 1. 先切入第一人称真人眼高视角：优先朝向视线无遮挡的怪物，其次朝向最深邃的可通行走廊！
			_world.set_cam_preset(1, true)
			_sync_cam_buttons()
			var picked_dir := false
			for mid in _world._monsters.keys():
				if not bool(_world._monsters[mid].get("is_plant", false)):
					var mp: Vector3 = _world._monsters[mid]["pos"]
					if _world._has_line_of_sight_world(_world._hero_world_pos, mp):
						var dv := mp - _world._hero_world_pos
						_world._fp_goal_yaw = wrapf(atan2(dv.x, dv.z) + PI, -PI, PI)
						_world._fp_yaw = _world._fp_goal_yaw
						picked_dir = true
						break
			if not picked_dir:
				var best_d := -1
				var best_v := Vector2i(1, 0)
				var cardinals: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
				for dv2 in cardinals:
					var steps := 0
					for s in range(1, 8):
						var g2: Vector2i = _world._hero_grid + dv2 * s
						if _world._is_walkable_feat(str(_world.cells.get(g2, {}).get("hf", ""))):
							steps += 1
						else:
							break
					if steps > best_d:
						best_d = steps
						best_v = dv2
				_world._fp_goal_yaw = wrapf(atan2(float(best_v.x), float(best_v.y)) + PI, -PI, PI)
				_world._fp_yaw = _world._fp_goal_yaw
			_auto_t = 0.0
		else:
			_client.send_char("o")
			_auto_t = 0.4
	elif _auto_stage == 3 and _auto_t >= 0.7:
		_auto_stage = 4
		_save_shot("01_fp_look_ahead.png")
		# 2. 第一人称大幅低头 -62°，真实检验自己身体、铠甲、双手、真盾、真斧与双脚战靴！
		_world._fp_goal_pitch = deg_to_rad(-62.0)
		_world._fp_pitch = _world._fp_goal_pitch
		_auto_t = 0.0
	elif _auto_stage == 4 and _auto_t >= 0.45:
		_auto_stage = 5
		_save_shot("02_fp_look_down_body.png")
		# 3. 抬头平视，测试在最近石墙上真实抬手画白色粉笔 × 标记！
		_world._fp_goal_pitch = -0.04
		_world._fp_pitch = -0.04
		var mres := _world.try_mark_facing_wall()
		print("CHECK_MARK_RESULT=", mres)
		if _minimap_canvas:
			_refresh_minimap()
		_auto_t = 0.0
	elif _auto_stage == 5 and _auto_t >= 0.40:
		_auto_stage = 6
		_save_shot("03_fp_chalk_drawing.png")
		_auto_t = 0.0
	elif _auto_stage == 6 and _auto_t >= 0.65:
		_auto_stage = 7
		_save_shot("04_fp_chalk_done.png")
		# 4. 转向走廊开阔方向，发起慢速有力三段式战斧劈砍，在蓄力高举瞬间（0.28s）抓拍！
		var open_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		var atk_v := Vector2i(1, 0)
		for dv2 in open_dirs:
			if _world._is_walkable_feat(str(_world.cells.get(_world._hero_grid + dv2, {}).get("hf", ""))):
				atk_v = dv2
				break
		_world._fp_goal_yaw = wrapf(atan2(float(atk_v.x), float(atk_v.y)) + PI, -PI, PI)
		_world._fp_yaw = _world._fp_goal_yaw
		_world._fp_goal_pitch = -0.04
		_world._fp_pitch = -0.04
		_world.play_vfx({
			"kind": "melee_hit", "ax": _world._hero_grid.x, "ay": _world._hero_grid.y,
			"dx": _world._hero_grid.x + atk_v.x, "dy": _world._hero_grid.y + atk_v.y,
			"dmg": 14, "player": true, "crit": true,
		})
		_auto_t = 0.0
	elif _auto_stage == 7 and _world._hero_atk_elapsed >= 0.28:
		_auto_stage = 8
		_save_shot("05_fp_axe_windup.png")
		_auto_t = 0.0
	elif _auto_stage == 8 and (not _world._hero_atk_active or _world._hero_atk_elapsed >= 0.47):
		_auto_stage = 9
		print("CHECK_FP_HIT_STATE: atk_active=", _world._hero_atk_active, " elapsed=", _world._hero_atk_elapsed, " pending=", _world._pending_impacts.size(), " sparks=", _world._clash._flecks.size(), " slashes=", _world._active_slashes.size())
		_save_shot("06_fp_axe_impact.png")
		# 5. 切第三人称特写，再触发一次战斧劈砍并检查 0.45s 劈中瞬间（同时验证右手真战斧朝向！）
		_world.set_cam_preset(2, true)
		_sync_cam_buttons()
		_auto_t = 0.0
	elif _auto_stage == 9 and _auto_t >= 0.70:
		_auto_stage = 11
		var atk_g := _world._hero_grid + Vector2i(1, 0)
		var atk_dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
		for dv2 in atk_dirs:
			if _world._is_walkable_feat(str(_world.cells.get(_world._hero_grid + dv2, {}).get("hf", ""))):
				atk_g = _world._hero_grid + dv2
				break
		_world.play_vfx({
			"kind": "melee_hit", "ax": _world._hero_grid.x, "ay": _world._hero_grid.y,
			"dx": atk_g.x, "dy": atk_g.y,
			"dmg": 16, "player": true, "crit": true,
		})
		_auto_t = 0.0
	elif _auto_stage == 11 and _auto_t >= 0.46:
		_auto_stage = 12
		_save_shot("07_3p_axe_impact.png")
		print("CHECK_V13_PLAYER: sp_en=", _p_state.get("haoke_species_en", ""), " wpn=", _p_state.get("haoke_weapon", ""), " sh=", _p_state.get("haoke_shield", ""), " runes=", _p_state.get("haoke_runes", 0), " orb=", _p_state.get("haoke_orb", 0), " hero_key=", _world._hero_species_key, " wpn_key=", _world._hero_wpn_key, " sh_key=", _world._hero_sh_key)
		print("CHECK_MARK_COUNT=", _world._marks_nodes.size(), " FILE_EXISTS=", FileAccess.file_exists(_world.WALL_MARKS_SAVE_PATH))
		print("CHECK_LOC_AMULET=", _localize_hero_ids("d - amulet of the acrobat"))
		print("CHECK_FLT_HIDE_1=[", _filter_visible_combat_log("你击中了短尾矮袋鼠。 巨鼠受了轻伤。"), "]")
		var y0 := _world._goal_yaw
		var p0 := _world._goal_pitch
		_on_toggle_cam_lock()
		_world.orbit_camera(300.0, 150.0)
		_world.zoom_camera(5.0)
		print("CHECK_CAM_LOCK_OK=", (_world.camera_locked and is_equal_approx(_world._goal_yaw, y0) and is_equal_approx(_world._goal_pitch, p0)))
		_on_toggle_cam_lock()
		_auto_t = 0.0
	elif _auto_stage == 12 and _auto_t >= 0.25:
		_client.stop_core()
		get_tree().quit(0)


func _save_shot(fname: String) -> void:
	DirAccess.make_dir_recursive_absolute(_auto_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(_auto_dir.path_join(fname))
	print("SAVED_PLAYTEST_SHOT:", _auto_dir.path_join(fname))
