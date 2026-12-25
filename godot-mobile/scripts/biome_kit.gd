extends RefCounted
class_name BiomeKit

## 9 种怪物常居与全分支地形生态 + 37 种怪物攻击/尸体配置 + 战斧永久刻痕纹理 + 低面数 3D 装饰网格
## 全部装饰均用于 MultiMeshInstance3D 合批，确保移动端 60 帧低发热运行。

const BIOME_BRICK := 0 # 主地牢暖黄石砖
const BIOME_CAVE := 1  # 阴暗山洞（蝙蝠/鼠/蜥蜴/矮袋鼠）
const BIOME_MOSS := 2  # 苔藓湿穴（蜘蛛/蛞蝓/蛇/青蛙/沼泽魔）
const BIOME_ORC := 3   # 兽人木石矿洞营地（兽人/哥布林/狗头人/巨魔/猎犬）
const BIOME_CRYPT := 4 # 阴冷古墓石室（骷髅/僵尸/幽灵/邪教徒）
const BIOME_VAULT := 5 # 黄金宝库与神庙/精灵殿堂
const BIOME_ICE := 6   # 寒冰洞窟与冰狱（冰冻石板与寒晶岩壁）
const BIOME_HELL := 7  # 炼狱黑曜石堡垒（地狱四分支/火山/深渊）
const BIOME_ZOT := 8   # 佐特领域与混沌万神殿（秘法紫石）
const BIOME_COUNT := 9

const BIOME_KEYS: Array[String] = ["brick", "cave", "moss", "orc", "crypt", "vault", "ice", "hell", "zot"]
const BIOME_ZH: Array[String] = ["石砖地牢", "阴暗山洞", "苔藓湿穴", "兽人营地", "阴冷古墓", "秘银宝库", "寒霜冰窟", "炼狱黑石", "佐特领域"]

const BIOME_MINIMAP_FLOOR: Array[Color] = [
	Color(0.56, 0.50, 0.42),
	Color(0.42, 0.44, 0.48),
	Color(0.32, 0.52, 0.34),
	Color(0.52, 0.38, 0.28),
	Color(0.38, 0.44, 0.56),
	Color(0.62, 0.56, 0.40),
	Color(0.42, 0.62, 0.72),
	Color(0.56, 0.30, 0.24),
	Color(0.52, 0.40, 0.64),
]

const BIOME_CHIP_TINT: Array[Color] = [
	Color(0.68, 0.64, 0.56), # 石砖崩口
	Color(0.58, 0.60, 0.64), # 灰岩崩口
	Color(0.52, 0.58, 0.48), # 苔石崩口
	Color(0.62, 0.48, 0.32), # 木桩新木茬
	Color(0.64, 0.68, 0.74), # 青石崩口
	Color(0.76, 0.70, 0.54), # 宝库镶金石崩口
	Color(0.72, 0.88, 0.96), # 冰岩碎碴
	Color(0.48, 0.36, 0.34), # 黑曜石崩口
	Color(0.70, 0.62, 0.80), # 紫石秘法崩口
]


static func monster_preferred_biome(sym: String, zh: String) -> int:
	if zh.contains("冰") or zh.contains("霜") or zh.contains("寒") or zh.contains("雪"):
		return BIOME_ICE
	if sym in ["1", "2", "3", "4", "&"] or zh.contains("炎魔") or zh.contains("巴洛") or zh.contains("火龙") or zh.contains("地狱") or zh.contains("炼狱") or zh.contains("火巨"):
		return BIOME_HELL
	if sym in ["X", "v", "E"] or zh.contains("佐特") or zh.contains("法球") or zh.contains("星") or zh.contains("混沌") or zh.contains("紫龙") or zh.contains("暗影龙"):
		return BIOME_ZOT
	if sym in ["8", "9", "A", "e"] or zh.contains("宝库") or zh.contains("魔像") or zh.contains("天使") or zh.contains("精灵") or zh.contains("金龙") or zh.contains("守护者"):
		return BIOME_VAULT
	if sym in ["b", "B", "r", "l"] or zh.contains("蝙蝠") or zh.contains("飞虫") or zh.contains("鼠") or zh.contains("袋鼠") or zh.contains("蜥") or zh.contains("壁虎"):
		return BIOME_CAVE
	if sym in ["s", "a", "S", "F", "m", "N", "n", "w", "J", "j", "5", "i"] or zh.contains("蛛") or zh.contains("蛇") or zh.contains("蟒") or zh.contains("蛙") or zh.contains("蛞蝓") or zh.contains("蠕虫") or zh.contains("蜈蚣") or zh.contains("软泥") or zh.contains("史莱姆") or zh.contains("蟑螂") or zh.contains("蝎") or zh.contains("沼") or zh.contains("人鱼") or zh.contains("娜迦"):
		return BIOME_MOSS
	if sym in ["o", "O", "T", "C", "t", "g", "k", "K", "h", "c"] or zh.contains("兽人") or zh.contains("巨魔") or zh.contains("食人魔") or zh.contains("巨人") or zh.contains("牛头") or zh.contains("哥布林") or zh.contains("地精") or zh.contains("狗头人") or zh.contains("豺狼") or zh.contains("猎犬") or zh.contains("狼"):
		return BIOME_ORC
	if sym in ["z", "Z", "G", "W", "L", "M", "V"] or zh.contains("骷髅") or zh.contains("僵尸") or zh.contains("骸骨") or zh.contains("食尸鬼") or zh.contains("幽灵") or zh.contains("怨灵") or zh.contains("暗影") or zh.contains("巫妖") or zh.contains("木乃伊") or zh.contains("吸血鬼") or zh.contains("邪教"):
		return BIOME_CRYPT
	return -1


static func fallback_biome(gx: int, gy: int, branch: String) -> int:
	# 以 7x7 宏观区块生成确定性自然片区，保证不同房间/走廊也有明显生态区分，绝不单格花屏
	var bx := int(floor(float(gx) / 7.0))
	var by := int(floor(float(gy) / 7.0))
	var h := int(abs(bx * 73856093 ^ by * 19349663 ^ 911)) % 100
	match branch:
		"Lair", "Swamp", "Spider", "Snake", "Slime", "Sewer":
			return BIOME_MOSS if h < 72 else BIOME_CAVE
		"Shoals":
			return BIOME_ICE if h < 30 else (BIOME_CAVE if h < 70 else BIOME_MOSS)
		"Orc":
			return BIOME_ORC if h < 76 else BIOME_CAVE
		"Bailey", "Gauntlet", "Arena", "Desolation":
			return BIOME_BRICK if h < 58 else BIOME_ORC
		"Crypt", "Tomb", "Ossuary":
			return BIOME_CRYPT if h < 78 else BIOME_CAVE
		"Vaults", "Temple", "Elf", "Bazaar", "Trove":
			return BIOME_VAULT if h < 82 else BIOME_BRICK
		"IceCv", "Coc":
			return BIOME_ICE if h < 84 else BIOME_CAVE
		"Hell", "Dis", "Geh", "Volcano":
			return BIOME_HELL if h < 84 else BIOME_CAVE
		"Tar":
			return BIOME_CRYPT if h < 58 else BIOME_HELL
		"Depths":
			if h < 45:
				return BIOME_CRYPT
			elif h < 78:
				return BIOME_HELL
			return BIOME_CAVE
		"Zot", "Pan", "Abyss", "WizLab":
			if h < 78:
				return BIOME_ZOT
			return BIOME_HELL if branch in ["Abyss", "Pan"] else BIOME_VAULT
		"Zig":
			return h % BIOME_COUNT
		_:
			# 主地牢：石砖为主，自然穿插山洞、苔藓湿穴、兽人矿洞与古墓片区
			if h < 42:
				return BIOME_BRICK
			elif h < 62:
				return BIOME_CAVE
			elif h < 76:
				return BIOME_MOSS
			elif h < 90:
				return BIOME_ORC
			return BIOME_CRYPT


static func make_pbr_mat(alb_path: String, nrm_path: String, orm_path: String, tint: Color, rough: float, nrm_scale: float, uv_scale: Vector3, is_mobile: bool, filter_mode: BaseMaterial3D.TextureFilter, is_fog: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var alb := load(alb_path) as Texture2D if ResourceLoader.exists(alb_path) else null
	if alb:
		mat.albedo_texture = alb
	# 视野外已探索迷雾采用清晰冷蓝灰石调（与视野内暖金火把照明形成强烈冷暖对比，忠实还原原版视野边界！）
	mat.albedo_color = tint if not is_fog else Color(tint.r * 0.34, tint.g * 0.39, tint.b * 0.50)
	mat.roughness = rough if not is_fog else 0.96
	mat.uv1_scale = uv_scale
	mat.texture_filter = filter_mode
	if not is_fog:
		var nrm := load(nrm_path) as Texture2D if ResourceLoader.exists(nrm_path) else null
		var orm := load(orm_path) as Texture2D if ResourceLoader.exists(orm_path) else null
		if nrm:
			mat.normal_enabled = true
			mat.normal_texture = nrm
			mat.normal_scale = nrm_scale
		if orm:
			mat.roughness_texture = orm
			mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
			if not is_mobile:
				mat.ao_enabled = true
				mat.ao_texture = orm
				mat.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
				mat.ao_light_affect = 0.45
	return mat


static func build_stalactite_mesh() -> ArrayMesh:
	# 7 棱不规则倒挂钟乳石（原点在顶部 y=0，尖端朝 -Y 至 -1.0）
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	var rings := [
		[0.0, 0.24],
		[-0.28, 0.16],
		[-0.66, 0.085],
		[-1.00, 0.015],
	]
	for ri in range(rings.size() - 1):
		var y0: float = rings[ri][0]
		var r0: float = rings[ri][1]
		var y1: float = rings[ri + 1][0]
		var r1: float = rings[ri + 1][1]
		for i in range(sides):
			var i2 := (i + 1) % sides
			var a0 := float(i) / float(sides) * TAU
			var a1 := float(i2) / float(sides) * TAU
			var j0 := 0.84 + 0.30 * fmod(sin(float(i * 19 + ri * 7)) * 43.0 + 50.0, 1.0)
			var j1 := 0.84 + 0.30 * fmod(sin(float(i2 * 19 + ri * 7)) * 43.0 + 50.0, 1.0)
			var j2 := 0.84 + 0.30 * fmod(sin(float(i * 19 + (ri + 1) * 7)) * 43.0 + 50.0, 1.0)
			var j3 := 0.84 + 0.30 * fmod(sin(float(i2 * 19 + (ri + 1) * 7)) * 43.0 + 50.0, 1.0)
			var p00 := Vector3(cos(a0) * r0 * j0, y0, sin(a0) * r0 * j0)
			var p10 := Vector3(cos(a1) * r0 * j1, y0, sin(a1) * r0 * j1)
			var p01 := Vector3(cos(a0) * r1 * j2, y1, sin(a0) * r1 * j2)
			var p11 := Vector3(cos(a1) * r1 * j3, y1, sin(a1) * r1 * j3)
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p01)
			st.add_vertex(p10); st.add_vertex(p11); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


static func build_rock_outcrop_mesh() -> ArrayMesh:
	# 粗粝多面岩块（原点在底面中心，高度约 0.85，半径约 0.55），贴墙角/地面打破方块墙死板感
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	var base_pts: Array[Vector3] = []
	var mid_pts: Array[Vector3] = []
	var top_pt := Vector3(0.06, 0.88, -0.04)
	for i in range(sides):
		var a := float(i) / float(sides) * TAU
		var rb := 0.44 + 0.22 * (0.5 + 0.5 * sin(float(i) * 2.7))
		var rm := 0.34 + 0.16 * (0.5 + 0.5 * cos(float(i) * 3.1 + 1.0))
		var ym := 0.40 + 0.18 * (0.5 + 0.5 * sin(float(i) * 1.9 + 0.6))
		base_pts.append(Vector3(cos(a) * rb, 0.0, sin(a) * rb))
		mid_pts.append(Vector3(cos(a + 0.18) * rm, ym, sin(a + 0.18) * rm))
	for i in range(sides):
		var i2 := (i + 1) % sides
		st.add_vertex(base_pts[i]); st.add_vertex(base_pts[i2]); st.add_vertex(mid_pts[i])
		st.add_vertex(base_pts[i2]); st.add_vertex(mid_pts[i2]); st.add_vertex(mid_pts[i])
		st.add_vertex(mid_pts[i]); st.add_vertex(mid_pts[i2]); st.add_vertex(top_pt)
	st.generate_normals()
	return st.commit()


static func build_mushroom_cluster_mesh() -> ArrayMesh:
	# 3 朵大小错落的苔穴蘑菇簇（含顶点色：灰白菌柄 + 暗青绿菌盖）
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var specs := [
		[Vector3(0.0, 0.0, 0.0), 0.26, 0.14, 0.032],
		[Vector3(0.14, 0.0, 0.09), 0.17, 0.095, 0.022],
		[Vector3(-0.12, 0.0, 0.10), 0.14, 0.08, 0.020],
	]
	var stem_c := Color(0.68, 0.64, 0.56)
	var cap_c := Color(0.28, 0.56, 0.34)
	for sp in specs:
		var o: Vector3 = sp[0]
		var h: float = sp[1]
		var cr: float = sp[2]
		var sr: float = sp[3]
		var seg := 6
		for i in range(seg):
			var i2 := (i + 1) % seg
			var a0 := float(i) / float(seg) * TAU
			var a1 := float(i2) / float(seg) * TAU
			var b0 := o + Vector3(cos(a0) * sr * 1.15, 0.0, sin(a0) * sr * 1.15)
			var b1 := o + Vector3(cos(a1) * sr * 1.15, 0.0, sin(a1) * sr * 1.15)
			var t0 := o + Vector3(cos(a0) * sr * 0.85, h * 0.85, sin(a0) * sr * 0.85)
			var t1 := o + Vector3(cos(a1) * sr * 0.85, h * 0.85, sin(a1) * sr * 0.85)
			st.set_color(stem_c); st.add_vertex(b0); st.set_color(stem_c); st.add_vertex(b1); st.set_color(stem_c); st.add_vertex(t0)
			st.set_color(stem_c); st.add_vertex(b1); st.set_color(stem_c); st.add_vertex(t1); st.set_color(stem_c); st.add_vertex(t0)
			var c0 := o + Vector3(cos(a0) * cr, h * 0.80, sin(a0) * cr)
			var c1 := o + Vector3(cos(a1) * cr, h * 0.80, sin(a1) * cr)
			var apex := o + Vector3(0.0, h * 1.12, 0.0)
			st.set_color(cap_c); st.add_vertex(c0); st.set_color(cap_c); st.add_vertex(c1); st.set_color(cap_c * 1.25); st.add_vertex(apex)
	st.generate_normals()
	return st.commit()


static func build_timber_post_mesh(height: float = 2.38) -> ArrayMesh:
	# 兽人营地粗糙八角木支撑柱 + 顶部斜撑（原点底面）
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood_c := Color(0.36, 0.24, 0.14)
	var iron_c := Color(0.28, 0.29, 0.31)
	var seg := 6
	var r := 0.115
	for i in range(seg):
		var i2 := (i + 1) % seg
		var a0 := float(i) / float(seg) * TAU
		var a1 := float(i2) / float(seg) * TAU
		var b0 := Vector3(cos(a0) * r * 1.08, 0.0, sin(a0) * r * 1.08)
		var b1 := Vector3(cos(a1) * r * 1.08, 0.0, sin(a1) * r * 1.08)
		var t0 := Vector3(cos(a0) * r * 0.96, height, sin(a0) * r * 0.96)
		var t1 := Vector3(cos(a1) * r * 0.96, height, sin(a1) * r * 0.96)
		st.set_color(wood_c); st.add_vertex(b0); st.set_color(wood_c); st.add_vertex(b1); st.set_color(wood_c); st.add_vertex(t0)
		st.set_color(wood_c); st.add_vertex(b1); st.set_color(wood_c); st.add_vertex(t1); st.set_color(wood_c); st.add_vertex(t0)
		# 中段铁箍
		for band_y in [0.42, height - 0.36]:
			var ir := r * 1.14
			var ib0 := Vector3(cos(a0) * ir, band_y, sin(a0) * ir)
			var ib1 := Vector3(cos(a1) * ir, band_y, sin(a1) * ir)
			var it0 := Vector3(cos(a0) * ir, band_y + 0.08, sin(a0) * ir)
			var it1 := Vector3(cos(a1) * ir, band_y + 0.08, sin(a1) * ir)
			st.set_color(iron_c); st.add_vertex(ib0); st.set_color(iron_c); st.add_vertex(ib1); st.set_color(iron_c); st.add_vertex(it0)
			st.set_color(iron_c); st.add_vertex(ib1); st.set_color(iron_c); st.add_vertex(it1); st.set_color(iron_c); st.add_vertex(it0)
	st.generate_normals()
	return st.commit()


static func build_crypt_pillar_mesh(height: float = 2.38) -> ArrayMesh:
	# 古墓阴冷青石方柱（带底座与柱帽）
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_base := Color(0.30, 0.34, 0.40)
	var col_trim := Color(0.42, 0.46, 0.52)
	var boxes := [
		[0.0, 0.22, 0.21, col_trim],
		[0.22, height - 0.22, 0.145, col_base],
		[height - 0.22, height, 0.21, col_trim],
	]
	for bx in boxes:
		var y0: float = bx[0]
		var y1: float = bx[1]
		var r: float = bx[2]
		var c: Color = bx[3]
		var corners := [Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]
		for i in range(4):
			var c0: Vector2 = corners[i]
			var c1: Vector2 = corners[(i + 1) % 4]
			var p00 := Vector3(c0.x, y0, c0.y)
			var p10 := Vector3(c1.x, y0, c1.y)
			var p01 := Vector3(c0.x, y1, c0.y)
			var p11 := Vector3(c1.x, y1, c1.y)
			st.set_color(c); st.add_vertex(p00); st.set_color(c); st.add_vertex(p10); st.set_color(c); st.add_vertex(p01)
			st.set_color(c); st.add_vertex(p10); st.set_color(c); st.add_vertex(p11); st.set_color(c); st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


static func get_combat_and_corpse_profile(sym: String, zh: String) -> Dictionary:
	# 全量怪物专属攻击方式 + 精确贴地死亡倒地姿态
	if HeroWeaponCatalog.is_wild_flora(sym,zh):
		return {
			"atk_style": "heavy_slam", "atk_dur": 0.96, "atk_hit_t": 0.42, "atk_reach": 0.84,
			"atk_sfx": "ogre", "atk_tint": Color(0.46, 0.86, 0.34), "has_bolt": false,
			"corpse_style": "back_fall", "corpse_y": 0.24, "corpse_blood": Color(0.20, 0.42, 0.16, 0.78), "corpse_blood_sz": 1.25,
		}
	if HeroWeaponCatalog.is_passive_flora(sym,zh):
		return {
			"atk_style": "none", "atk_dur": 0.5, "atk_hit_t": 0.25, "atk_reach": 0.9,
			"atk_sfx": "beast", "atk_tint": Color(0.4, 0.7, 0.3), "has_bolt": false,
			"corpse_style": "plant_wilt", "corpse_y": 0.0, "corpse_blood": Color(0.18, 0.34, 0.14, 0.65), "corpse_blood_sz": 0.72,
		}
	if sym in ["D", "d"] or zh.contains("巨龙") or zh.contains("火龙") or zh.contains("冰龙") or zh.contains("金龙") or zh.contains("暗影龙") or zh.contains("龙裔"):
		var bcol := Color(0.55, 0.92, 1.0) if (zh.contains("冰") or zh.contains("白")) else (Color(0.76, 0.48, 1.0) if (zh.contains("暗") or zh.contains("紫")) else Color(1.0, 0.48, 0.16))
		return {
			"atk_style": "breath_cone", "atk_dur": 1.02, "atk_hit_t": 0.44, "atk_reach": 0.88,
			"atk_sfx": "ogre", "atk_tint": bcol, "has_bolt": true, "bolt_col": bcol,
			"corpse_style": "back_fall", "corpse_y": 0.28, "corpse_blood": Color(0.38, 0.04, 0.03, 0.86), "corpse_blood_sz": 1.45,
		}
	if zh.contains("九头蛇") or zh.to_lower().contains("hydra"):
		return {
			"atk_style": "cobra_strike", "atk_dur": 0.82, "atk_hit_t": 0.32, "atk_reach": 0.86,
			"atk_sfx": "bite", "atk_tint": Color(0.46, 0.98, 0.34), "has_bolt": false,
			"corpse_style": "snake_collapse", "corpse_y": 0.18, "corpse_blood": Color(0.22, 0.48, 0.16, 0.86), "corpse_blood_sz": 1.38,
		}
	if zh.contains("冰魔") or zh.contains("寒霜恶魔") or zh.contains("暴雪魔") or zh.contains("霜巨") or zh.to_lower().contains("ice fiend") or zh.to_lower().contains("blizzard"):
		return {
			"atk_style": "ghost_chill", "atk_dur": 0.90, "atk_hit_t": 0.38, "atk_reach": 0.86,
			"atk_sfx": "spell", "atk_tint": Color(0.48, 0.90, 1.0), "has_bolt": true, "bolt_col": Color(0.52, 0.92, 1.0),
			"corpse_style": "ghost_wisp", "corpse_y": 0.14, "corpse_blood": Color(0.42, 0.78, 0.96, 0.58), "corpse_blood_sz": 1.24,
		}
	if zh.contains("火焰法球") or zh.to_lower().contains("orb of fire"):
		return {
			"atk_style": "breath_cone", "atk_dur": 0.84, "atk_hit_t": 0.36, "atk_reach": 0.82,
			"atk_sfx": "spell", "atk_tint": Color(1.0, 0.44, 0.10), "has_bolt": true, "bolt_col": Color(1.0, 0.48, 0.14),
			"corpse_style": "ghost_wisp", "corpse_y": 0.12, "corpse_blood": Color(1.0, 0.42, 0.12, 0.56), "corpse_blood_sz": 1.20,
		}
	if sym == "A" or zh.contains("天使") or zh.contains("炽天使") or zh.contains("提婆") or zh.contains("圣光"):
		return {
			"atk_style": "spell_bolt", "atk_dur": 0.86, "atk_hit_t": 0.36, "atk_reach": 0.82,
			"atk_sfx": "spell", "atk_tint": Color(1.0, 0.92, 0.58), "has_bolt": true, "bolt_col": Color(1.0, 0.90, 0.48),
			"corpse_style": "ghost_wisp", "corpse_y": 0.14, "corpse_blood": Color(0.85, 0.78, 0.45, 0.52), "corpse_blood_sz": 1.10,
		}
	if sym in ["L", "M"] or zh.contains("巫妖") or zh.contains("木乃伊") or zh.contains("法老"):
		var is_l := (sym == "L" or zh.contains("巫妖"))
		return {
			"atk_style": "spell_bolt", "atk_dur": 0.88, "atk_hit_t": 0.38, "atk_reach": 0.80,
			"atk_sfx": "spell", "atk_tint": Color(0.76, 0.42, 1.0) if is_l else Color(0.86, 0.76, 0.46), "has_bolt": true, "bolt_col": Color(0.72, 0.34, 1.0) if is_l else Color(0.78, 0.68, 0.38),
			"corpse_style": "back_fall", "corpse_y": 0.20, "corpse_blood": Color(0.46, 0.42, 0.36, 0.68), "corpse_blood_sz": 1.12,
		}
	if sym == "V" or zh.contains("吸血鬼"):
		return {
			"atk_style": "claw_rend", "atk_dur": 0.76, "atk_hit_t": 0.30, "atk_reach": 0.78,
			"atk_sfx": "bite", "atk_tint": Color(0.92, 0.16, 0.32), "has_bolt": false,
			"corpse_style": "back_fall", "corpse_y": 0.20, "corpse_blood": Color(0.42, 0.02, 0.06, 0.85), "corpse_blood_sz": 1.10,
		}
	if sym in ["8", "9"] or zh.contains("魔像") or zh.contains("石像鬼") or zh.contains("构装") or zh.contains("守护者"):
		return {
			"atk_style": "heavy_slam", "atk_dur": 1.06, "atk_hit_t": 0.48, "atk_reach": 0.86,
			"atk_sfx": "ogre", "atk_tint": Color(0.82, 0.84, 0.90), "has_bolt": false,
			"corpse_style": "back_fall", "corpse_y": 0.26, "corpse_blood": Color(0.38, 0.40, 0.44, 0.64), "corpse_blood_sz": 1.24,
		}
	if sym in ["X", "v", "E"] or zh.contains("元素") or zh.contains("佐特") or zh.contains("法球") or zh.contains("火焰球"):
		var ec := Color(1.0, 0.48, 0.14) if (zh.contains("火") or zh.contains("佐特")) else (Color(0.48, 0.86, 1.0) if (zh.contains("冰") or zh.contains("风")) else Color(0.82, 0.48, 1.0))
		return {
			"atk_style": "spell_bolt", "atk_dur": 0.82, "atk_hit_t": 0.34, "atk_reach": 0.80,
			"atk_sfx": "spell", "atk_tint": ec, "has_bolt": true, "bolt_col": ec,
			"corpse_style": "ghost_wisp", "corpse_y": 0.12, "corpse_blood": Color(ec.r * 0.6, ec.g * 0.6, ec.b * 0.6, 0.52), "corpse_blood_sz": 1.08,
		}
	if sym == "t" or zh.contains("牛头"):
		return {
			"atk_style": "axe_cleave", "atk_dur": 0.92, "atk_hit_t": 0.40, "atk_reach": 0.84,
			"atk_sfx": "ogre", "atk_tint": Color(1.0, 0.44, 0.18), "has_bolt": false,
			"corpse_style": "back_fall", "corpse_y": 0.26, "corpse_blood": Color(0.42, 0.03, 0.025, 0.88), "corpse_blood_sz": 1.38,
		}
	if sym in ["e", "Q", "@", "p"] or zh.contains("精灵") or zh.contains("天狗") or zh.contains("骑士") or zh.contains("卫兵") or zh.contains("宝库"):
		var is_caster := sym == "e" or zh.contains("法") or zh.contains("巫") or zh.contains("术")
		return {
			"atk_style": "spell_bolt" if is_caster else "axe_cleave", "atk_dur": 0.82, "atk_hit_t": 0.34, "atk_reach": 0.78,
			"atk_sfx": "spell" if is_caster else "sword", "atk_tint": Color(0.76, 0.56, 1.0) if is_caster else Color(0.96, 0.78, 0.42), "has_bolt": is_caster, "bolt_col": Color(0.72, 0.52, 1.0),
			"corpse_style": "back_fall", "corpse_y": 0.20, "corpse_blood": Color(0.38, 0.03, 0.03, 0.82), "corpse_blood_sz": 1.14,
		}
	if sym == "c" or zh.contains("半人马") or zh.contains("甲马") or zh.contains("牦牛人"):
		return {
			"atk_style": "spear_stab", "atk_dur": 0.76, "atk_hit_t": 0.32, "atk_reach": 0.82,
			"atk_sfx": "sword", "atk_tint": Color(0.94, 0.76, 0.42), "has_bolt": true, "bolt_col": Color(0.96, 0.84, 0.52),
			"corpse_style": "side_fall", "corpse_y": 0.22, "corpse_blood": Color(0.40, 0.03, 0.025, 0.84), "corpse_blood_sz": 1.24,
		}
	if (sym in ["m", "N", "n"] and not zh.contains("蛞蝓") and not zh.contains("虫")) or zh.contains("人鱼") or zh.contains("娜迦"):
		return {
			"atk_style": "spear_stab", "atk_dur": 0.80, "atk_hit_t": 0.34, "atk_reach": 0.82,
			"atk_sfx": "sword", "atk_tint": Color(0.38, 0.88, 0.78), "has_bolt": sym in ["N", "n"], "bolt_col": Color(0.38, 0.94, 0.34),
			"corpse_style": "side_fall", "corpse_y": 0.20, "corpse_blood": Color(0.18, 0.44, 0.36, 0.82), "corpse_blood_sz": 1.14,
		}
	if sym == "w" or zh.contains("蜈蚣"):
		return {
			"atk_style": "spider_lunge", "atk_dur": 0.76, "atk_hit_t": 0.32, "atk_reach": 0.74,
			"atk_sfx": "bite", "atk_tint": Color(0.68, 0.90, 0.32), "has_bolt": false,
			"corpse_style": "snake_collapse", "corpse_y": 0.14, "corpse_blood": Color(0.24, 0.42, 0.14, 0.80), "corpse_blood_sz": 1.06,
		}
	if sym in ["b", "B"] or zh.contains("蝙蝠") or zh.contains("飞虫"):
		return {
			"atk_style": "swoop_bite", "atk_dur": 0.78, "atk_hit_t": 0.34, "atk_reach": 0.68,
			"atk_sfx": "bite", "atk_tint": Color(0.95, 0.45, 0.38), "has_bolt": false,
			"corpse_style": "bat_drop", "corpse_y": 0.10, "corpse_blood": Color(0.36, 0.03, 0.03, 0.78), "corpse_blood_sz": 0.78,
		}
	if sym == "r" or zh.contains("鼠") or zh.contains("袋鼠"):
		return {
			"atk_style": "pounce_bite", "atk_dur": 0.72, "atk_hit_t": 0.30, "atk_reach": 0.66,
			"atk_sfx": "bite", "atk_tint": Color(0.96, 0.52, 0.34), "has_bolt": false,
			"corpse_style": "side_fall", "corpse_y": 0.18, "corpse_blood": Color(0.38, 0.03, 0.025, 0.80), "corpse_blood_sz": 0.88,
		}
	if sym == "h" or zh.contains("豺狼") or zh.contains("猎犬") or zh.contains("犬") or zh.contains("狼"):
		return {
			"atk_style": "pounce_bite", "atk_dur": 0.76, "atk_hit_t": 0.32, "atk_reach": 0.72,
			"atk_sfx": "bite", "atk_tint": Color(1.0, 0.42, 0.24), "has_bolt": false,
			"corpse_style": "side_fall", "corpse_y": 0.20, "corpse_blood": Color(0.40, 0.03, 0.025, 0.84), "corpse_blood_sz": 1.05,
		}
	if sym == "l" or zh.contains("蜥") or zh.contains("壁虎") or zh.contains("鳄"):
		return {
			"atk_style": "pounce_bite", "atk_dur": 0.76, "atk_hit_t": 0.32, "atk_reach": 0.70,
			"atk_sfx": "bite", "atk_tint": Color(0.75, 0.92, 0.42), "has_bolt": false,
			"corpse_style": "side_fall", "corpse_y": 0.14, "corpse_blood": Color(0.34, 0.06, 0.03, 0.80), "corpse_blood_sz": 0.98,
		}
	if sym == "F" or zh.contains("蛙") or zh.contains("蟾"):
		return {
			"atk_style": "pounce_bite", "atk_dur": 0.82, "atk_hit_t": 0.36, "atk_reach": 0.68,
			"atk_sfx": "slime", "atk_tint": Color(0.62, 0.95, 0.45), "has_bolt": false,
			"corpse_style": "spider_flip", "corpse_y": 0.36, "corpse_blood": Color(0.28, 0.42, 0.14, 0.78), "corpse_blood_sz": 0.86,
		}
	if sym == "S" or zh.contains("蛇") or zh.contains("蟒") or zh.contains("蝮"):
		return {
			"atk_style": "cobra_strike", "atk_dur": 0.74, "atk_hit_t": 0.28, "atk_reach": 0.74,
			"atk_sfx": "bite", "atk_tint": Color(0.36, 0.96, 0.34), "has_bolt": false,
			"corpse_style": "snake_collapse", "corpse_y": 0.14, "corpse_blood": Color(0.22, 0.48, 0.16, 0.78), "corpse_blood_sz": 1.02,
		}
	if sym in ["s", "a"] or zh.contains("蛛") or zh.contains("蟑螂") or zh.contains("蚁") or zh.contains("蝎"):
		return {
			"atk_style": "spider_lunge", "atk_dur": 0.72, "atk_hit_t": 0.28, "atk_reach": 0.68,
			"atk_sfx": "bite", "atk_tint": Color(0.72, 0.95, 0.38), "has_bolt": false,
			"corpse_style": "spider_flip", "corpse_y": 0.32, "corpse_blood": Color(0.20, 0.38, 0.14, 0.78), "corpse_blood_sz": 0.92,
		}
	if sym in ["m", "w", "J", "j"] or zh.contains("蛞蝓") or zh.contains("蠕虫") or zh.contains("软泥") or zh.contains("史莱姆") or zh.contains("果冻") or zh.contains("内质"):
		return {
			"atk_style": "acid_splash", "atk_dur": 0.88, "atk_hit_t": 0.38, "atk_reach": 0.76,
			"atk_sfx": "slime", "atk_tint": Color(0.42, 0.96, 0.28), "has_bolt": true, "bolt_col": Color(0.44, 0.98, 0.28),
			"corpse_style": "slug_flatten", "corpse_y": 0.0, "corpse_blood": Color(0.20, 0.56, 0.18, 0.82), "corpse_blood_sz": 1.15,
		}
	if sym in ["O", "T", "C"] or zh.contains("食人魔") or zh.contains("巨魔") or zh.contains("巨人"):
		return {
			"atk_style": "heavy_slam", "atk_dur": 1.04, "atk_hit_t": 0.46, "atk_reach": 0.88,
			"atk_sfx": "ogre", "atk_tint": Color(1.0, 0.38, 0.16), "has_bolt": false,
			"corpse_style": "back_fall", "corpse_y": 0.32, "corpse_blood": Color(0.42, 0.03, 0.025, 0.88), "corpse_blood_sz": 1.48,
		}
	if sym == "o" or zh.contains("兽人") or (sym == "g" and (zh.contains("大") or zh.contains("狂") or zh.contains("大地精"))):
		return {
			"atk_style": "axe_cleave", "atk_dur": 0.86, "atk_hit_t": 0.36, "atk_reach": 0.80,
			"atk_sfx": "sword", "atk_tint": Color(1.0, 0.52, 0.18), "has_bolt": false,
			"corpse_style": "back_fall", "corpse_y": 0.22, "corpse_blood": Color(0.40, 0.03, 0.025, 0.85), "corpse_blood_sz": 1.20,
		}
	if sym in ["g", "k", "K"] or zh.contains("狗头人") or zh.contains("哥布林") or zh.contains("地精"):
		return {
			"atk_style": "spear_stab", "atk_dur": 0.74, "atk_hit_t": 0.30, "atk_reach": 0.76,
			"atk_sfx": "sword", "atk_tint": Color(1.0, 0.68, 0.34), "has_bolt": false,
			"corpse_style": "side_fall", "corpse_y": 0.18, "corpse_blood": Color(0.38, 0.03, 0.025, 0.82), "corpse_blood_sz": 1.02,
		}
	if zh.contains("骷髅") or zh.contains("骸骨"):
		return {
			"atk_style": "spear_stab", "atk_dur": 0.80, "atk_hit_t": 0.32, "atk_reach": 0.78,
			"atk_sfx": "sword", "atk_tint": Color(0.88, 0.86, 0.78), "has_bolt": false,
			"corpse_style": "back_fall", "corpse_y": 0.14, "corpse_blood": Color(0.62, 0.58, 0.50, 0.62), "corpse_blood_sz": 0.96,
		}
	if sym in ["z", "Z"] or zh.contains("僵尸") or zh.contains("食尸鬼"):
		return {
			"atk_style": "claw_rend", "atk_dur": 0.92, "atk_hit_t": 0.40, "atk_reach": 0.80,
			"atk_sfx": "beast", "atk_tint": Color(0.68, 0.26, 0.22), "has_bolt": false,
			"corpse_style": "back_fall", "corpse_y": 0.24, "corpse_blood": Color(0.28, 0.06, 0.04, 0.82), "corpse_blood_sz": 1.24,
		}
	if sym in ["G", "W"] or zh.contains("幽灵") or zh.contains("怨灵") or zh.contains("暗影") or zh.contains("幻影"):
		return {
			"atk_style": "ghost_chill", "atk_dur": 0.84, "atk_hit_t": 0.34, "atk_reach": 0.78,
			"atk_sfx": "spell", "atk_tint": Color(0.42, 0.82, 1.0), "has_bolt": false,
			"corpse_style": "ghost_wisp", "corpse_y": 0.10, "corpse_blood": Color(0.35, 0.62, 0.78, 0.48), "corpse_blood_sz": 1.05,
		}
	if sym in ["&", "1", "2"] or zh.contains("大恶魔") or zh.contains("恶魔领主") or zh.contains("炎魔") or zh.contains("巴洛"):
		return {
			"atk_style": "heavy_slam", "atk_dur": 1.02, "atk_hit_t": 0.44, "atk_reach": 0.88,
			"atk_sfx": "ogre", "atk_tint": Color(1.0, 0.28, 0.14), "has_bolt": true, "bolt_col": Color(1.0, 0.34, 0.10),
			"corpse_style": "back_fall", "corpse_y": 0.30, "corpse_blood": Color(0.46, 0.04, 0.04, 0.88), "corpse_blood_sz": 1.48,
		}
	if sym in ["5", "i", "3", "4"] or zh.contains("恶魔") or zh.contains("小魔"):
		return {
			"atk_style": "claw_rend", "atk_dur": 0.76, "atk_hit_t": 0.30, "atk_reach": 0.74,
			"atk_sfx": "beast", "atk_tint": Color(1.0, 0.34, 0.20), "has_bolt": true, "bolt_col": Color(1.0, 0.40, 0.12),
			"corpse_style": "side_fall", "corpse_y": 0.18, "corpse_blood": Color(0.42, 0.04, 0.04, 0.80), "corpse_blood_sz": 0.98,
		}
	return {
		"atk_style": "spell_bolt", "atk_dur": 0.86, "atk_hit_t": 0.36, "atk_reach": 0.80,
		"atk_sfx": "spell", "atk_tint": Color(0.88, 0.38, 0.96), "has_bolt": true, "bolt_col": Color(0.92, 0.32, 0.88),
		"corpse_style": "back_fall", "corpse_y": 0.18, "corpse_blood": Color(0.36, 0.04, 0.08, 0.80), "corpse_blood_sz": 1.06,
	}


static func sample_gash_stroke_uv(kind: int, u: float) -> Vector2:
	# 1: / 单道斜劈斧痕  2: × 交叉双斧痕  3: > 指右尖劈  4: < 指左尖劈
	if kind == 1:
		return Vector2(lerpf(-0.34, 0.34, u), lerpf(0.36, -0.36, u))
	if kind == 2:
		if u < 0.50:
			var t := clampf(u / 0.46, 0.0, 1.0)
			return Vector2(lerpf(-0.34, 0.34, t), lerpf(-0.34, 0.34, t))
		var t2 := clampf((u - 0.54) / 0.46, 0.0, 1.0)
		return Vector2(lerpf(0.34, -0.34, t2), lerpf(-0.34, 0.34, t2))
	if kind == 3: # > 指右
		if u < 0.50:
			var t := clampf(u / 0.46, 0.0, 1.0)
			return Vector2(lerpf(-0.24, 0.28, t), lerpf(-0.36, 0.0, t))
		var t2 := clampf((u - 0.54) / 0.46, 0.0, 1.0)
		return Vector2(lerpf(-0.24, 0.28, t2), lerpf(0.36, 0.0, t2))
	# 4: < 指左
	if u < 0.50:
		var t := clampf(u / 0.46, 0.0, 1.0)
		return Vector2(lerpf(0.24, -0.28, t), lerpf(-0.36, 0.0, t))
	var t2 := clampf((u - 0.54) / 0.46, 0.0, 1.0)
	return Vector2(lerpf(0.24, -0.28, t2), lerpf(0.36, 0.0, t2))


const GASH_ATLAS:="res://assets/moonvault/axe_channels.res"

# This internal data texture stores stroke order, relief, chips and coverage.
# Loading raw RGBA8 prevents colour conversion or lossy normal compression.
static func axe_channels()->Image:
	if not ResourceLoader.exists(GASH_ATLAS):return null
	var data:=load(GASH_ATLAS) as Image
	if not data or data.get_size()!=Vector2i(512,128) or data.get_format()!=Image.FORMAT_RGBA8 or data.has_mipmaps():return null
	return data

static func axe_mark(kind:int,atlas:Image)->Image:
	if atlas!=null and kind>=1 and kind<=4:
		return atlas.get_region(Rect2i((kind-1)*128,0,128,128))
	return build_axe_gash_image(kind)

static func build_axe_gash_image(kind: int) -> Image:
	# 128x128 真实斧劈深痕贴图：R=笔画顺序, G=V形深凹槽, B=边缘新鲜崩口石茬, A=透明度
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 0.0, 0.0, 0.0))

	var steps := 240
	for i in range(steps):
		var u := float(i) / float(steps - 1)
		var local_u := u
		if kind >= 2:
			if u > 0.46 and u < 0.54:
				continue
			local_u = (u / 0.46) if u < 0.50 else ((u - 0.54) / 0.46)
		# 两端锐利尖细、中段宽深（真实战斧入石深度曲线）
		var taper := sin(clampf(local_u, 0.0, 1.0) * PI)
		var uv := sample_gash_stroke_uv(kind, u)
		var jx := sin(u * 61.0 + float(kind) * 2.9) * 0.0055
		var jy := cos(u * 57.0 + float(kind) * 4.1) * 0.0055
		var cx := (uv.x + jx + 0.5) * float(sz)
		var cy := (uv.y + jy + 0.5) * float(sz)
		var core_r := 1.4 + taper * 3.1
		var chip_r := core_r + 2.4 + taper * 4.8
		var x0 := maxi(0, int(floor(cx - chip_r - 1.0)))
		var x1 := mini(sz - 1, int(ceil(cx + chip_r + 1.0)))
		var y0 := maxi(0, int(floor(cy - chip_r - 1.0)))
		var y1 := mini(sz - 1, int(ceil(cy + chip_r + 1.0)))
		for py in range(y0, y1 + 1):
			for px in range(x0, x1 + 1):
				var dx := float(px) - cx
				var dy := float(py) - cy
				var d := sqrt(dx * dx + dy * dy)
				if d > chip_r:
					continue
				var hn := sin(float(px * 127 + py * 311 + kind * 97)) * 43758.5453
				var grain: float = hn - floorf(hn)
				var g_depth := clampf((1.0 - d / maxf(0.5, core_r)) * (0.82 + 0.30 * grain) * (0.45 + 0.55 * taper), 0.0, 1.0)
				var chip_ring := clampf(1.0 - absf(d - (core_r + 2.2)) / maxf(1.2, chip_r - core_r), 0.0, 1.0)
				var b_chip := clampf(chip_ring * (0.28 + 0.92 * grain) * (0.50 + 0.50 * taper), 0.0, 1.0)
				# 偶发微裂纹向外锯齿崩缺
				if grain > 0.84 and d > core_r and d < chip_r * 0.96:
					b_chip = maxf(b_chip, 0.78 * taper)
				var a := clampf(maxf(g_depth * 1.18, b_chip * 0.88), 0.0, 0.98)
				var old := img.get_pixel(px, py)
				if a > old.a or g_depth > old.g:
					var ord := minf(old.r, u) if old.a > 0.25 else u
					img.set_pixel(px, py, Color(ord, maxf(old.g, g_depth), maxf(old.b, b_chip), maxf(old.a, a)))
	return img
