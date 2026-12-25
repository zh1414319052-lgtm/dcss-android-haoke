extends RefCounted
class_name HeroWeaponCatalog

## 角色、手持和地面外观。基础模型使用项目中的 Polyfork 资产。
## 余烬远征的手工装备清单与生成脚本在 assets/blender/moonvault 下。

const BASE_CHARS := "res://assets/pbr_kit/chars/"
const BASE_BEYOND_MON := "res://assets/moonvault/monsters/"
const Armory=preload("res://scripts/ember_armory.gd")
const BASE_LOOT := "res://assets/pbr_kit/loot/"
const BASE_ENV := "res://assets/pbr_kit/env/"

# Polyfork 统一右手/左手握持偏移（以 dwarf-knight 实测 attach-held-stone-headed-maul / tower-shield 为基准）
const DEFAULT_RHAND_POS := Vector3(-0.020, -0.056, -0.181)
const DEFAULT_RHAND_ROT := Quaternion(0.6479, -0.1253, 0.2348, 0.7137)
const DEFAULT_LHAND_POS := Vector3(0.36, 0.08, -0.08)
const DEFAULT_LHAND_ROT := Quaternion(0.1382, 0.5298, 0.6935, 0.4683)

# 第一人称需要隐藏的头部/发饰/胡须/头盔网格关键词（全角色通用，绝不隐藏躯干/双臂/双手/双脚！）
const FP_HEAD_KEYWORDS: Array[String] = [
	"helmet", "beard", "hair", "hood", "mask", "crown", "halo",
	"cowl", "mane", "nose-ring", "twigs",
]


static func is_fp_head_mesh(mesh_name: String) -> bool:
	var low := mesh_name.to_lower()
	if low == "mesh_0":
		return true
	for kw in FP_HEAD_KEYWORDS:
		if low.contains(kw):
			return true
	return false


static func _draconian_tint(s: String) -> Color:
	if s.contains("red") or s.contains("红"): return Color(1.0, 0.52, 0.46)
	if s.contains("white") or s.contains("白"): return Color(0.88, 0.94, 1.0)
	if s.contains("green") or s.contains("绿"): return Color(0.58, 0.98, 0.62)
	if s.contains("yellow") or s.contains("黄"): return Color(1.0, 0.92, 0.52)
	if s.contains("purple") or s.contains("紫"): return Color(0.84, 0.62, 1.0)
	if s.contains("black") or s.contains("黑"): return Color(0.46, 0.48, 0.54)
	if s.contains("pale") or s.contains("苍"): return Color(0.76, 0.80, 0.84)
	if s.contains("grey") or s.contains("gray") or s.contains("灰"): return Color(0.72, 0.75, 0.78)
	return Color(0.92, 0.86, 0.80)


static func pick_hero_spec(species_en: String, species_zh: String = "") -> Dictionary:
	var s := (species_en + " " + species_zh).to_lower()
	if s.contains("minotaur") or s.contains("牛头"):
		return {"key": "minotaur", "path": BASE_CHARS + "char_minotaur.glb", "scale": 0.73, "y_off": -0.012, "tint": Color.WHITE, "eye_fwd": 0.22, "eye_y_add": 0.16, "walk_spd": 0.78, "run_spd": 2.05, "hand_scale": 1.45}
	if s.contains("elf") or (s.contains("精灵") and not s.contains("树精")):
		return {"key": "elf", "path": BASE_CHARS + "char_elf_mage.glb", "scale": 0.96, "y_off": -0.010, "tint": Color.WHITE, "eye_fwd": 0.16, "eye_y_add": 0.14, "walk_spd": 0.72, "run_spd": 1.95, "hand_scale": 1.05}
	if s.contains("draconian") or s.contains("龙裔") or s.contains("龙人"):
		var tc := _draconian_tint(s)
		return {"key": "drac_" + tc.to_html(false), "path": BASE_CHARS + "char_dragonborn.glb", "scale": 0.88, "y_off": -0.012, "tint": tc, "eye_fwd": 0.20, "eye_y_add": 0.15, "walk_spd": 0.76, "run_spd": 2.02, "hand_scale": 1.15}
	if s.contains("tengu") or s.contains("天狗") or s.contains("鸦"):
		return {"key": "tengu", "path": BASE_CHARS + "char_beak_priest.glb", "scale": 0.90, "y_off": -0.010, "tint": Color.WHITE, "eye_fwd": 0.22, "eye_y_add": 0.14, "walk_spd": 0.74, "run_spd": 2.00, "hand_scale": 1.12}
	if s.contains("spriggan") or s.contains("树精") or s.contains("小仙"):
		return {"key": "spriggan", "path": BASE_CHARS + "char_dryad.glb", "scale": 0.74, "y_off": -0.008, "tint": Color(0.92, 1.0, 0.88), "eye_fwd": 0.15, "eye_y_add": 0.12, "walk_spd": 0.62, "run_spd": 1.72, "hand_scale": 1.18}
	if s.contains("vine stalker") or s.contains("藤"):
		return {"key": "dryad", "path": BASE_CHARS + "char_dryad.glb", "scale": 0.92, "y_off": -0.010, "tint": Color(0.86, 0.96, 0.84), "eye_fwd": 0.16, "eye_y_add": 0.14, "walk_spd": 0.72, "run_spd": 1.92, "hand_scale": 1.08}
	if s.contains("oni") or s.contains("ogre") or s.contains("troll") or s.contains("食人魔") or s.contains("巨魔") or s.contains("鬼族") or s.contains("armataur") or s.contains("甲马") or s.contains("铠甲半人马"):
		return {"key": "barbarian", "path": BASE_CHARS + "char_barbarian.glb", "scale": 0.96, "y_off": -0.012, "tint": Color.WHITE, "eye_fwd": 0.18, "eye_y_add": 0.15, "walk_spd": 0.80, "run_spd": 2.10, "hand_scale": 1.12}
	if s.contains("orc") or s.contains("兽人"):
		return {"key": "orc_hero", "path": BASE_CHARS + "mon_orc_warrior.glb", "scale": 0.88, "y_off": -0.012, "tint": Color.WHITE, "eye_fwd": 0.17, "eye_y_add": 0.14, "walk_spd": 0.82, "run_spd": 2.14, "hand_scale": 1.15}
	if s.contains("gargoyle") or s.contains("石像鬼"):
		return {"key": "gargoyle", "path": BASE_CHARS + "char_aurelian.glb", "scale": 0.84, "y_off": -0.010, "tint": Color(0.76, 0.78, 0.82), "eye_fwd": 0.18, "eye_y_add": 0.14, "walk_spd": 0.72, "run_spd": 1.92, "hand_scale": 1.16}
	if s.contains("demigod") or s.contains("半神") or s.contains("formicid") or s.contains("蚁人"):
		return {"key": "aurelian", "path": BASE_CHARS + "char_aurelian.glb", "scale": 0.90, "y_off": -0.010, "tint": Color.WHITE, "eye_fwd": 0.17, "eye_y_add": 0.14, "walk_spd": 0.74, "run_spd": 1.96, "hand_scale": 1.12}
	if s.contains("djinni") or s.contains("灯神") or s.contains("巨灵") or s.contains("poltergeist") or s.contains("骚灵"):
		var is_dj := s.contains("djinni") or s.contains("灯神") or s.contains("巨灵")
		return {"key": "starkeeper_dj" if is_dj else "starkeeper_pg", "path": BASE_CHARS + "char_starkeeper.glb", "scale": 0.88, "y_off": -0.010, "tint": Color(1.0, 0.82, 0.62) if is_dj else Color(0.76, 0.88, 1.0), "eye_fwd": 0.18, "eye_y_add": 0.15, "walk_spd": 0.74, "run_spd": 1.96, "hand_scale": 1.14}
	if s.contains("demonspawn") or s.contains("vampire") or s.contains("魔裔") or s.contains("吸血鬼"):
		var is_ds := s.contains("demon") or s.contains("魔裔")
		return {"key": "dark_knight_ds" if is_ds else "dark_knight_vp", "path": BASE_CHARS + "char_dark_knight.glb", "scale": 0.88, "y_off": -0.012, "tint": Color(1.0, 0.78, 0.76) if is_ds else Color(0.88, 0.88, 0.96), "eye_fwd": 0.18, "eye_y_add": 0.14, "walk_spd": 0.76, "run_spd": 2.02, "hand_scale": 1.14}
	if s.contains("mummy") or s.contains("木乃伊"):
		return {"key": "mummy", "path": BASE_CHARS + "char_morbex.glb", "scale": 0.86, "y_off": -0.010, "tint": Color(0.96, 0.90, 0.76), "eye_fwd": 0.18, "eye_y_add": 0.14, "walk_spd": 0.68, "run_spd": 1.80, "hand_scale": 1.14}
	if s.contains("revenant") or s.contains("亡魂") or s.contains("亡灵骑士") or s.contains("骷髅"):
		return {"key": "skeleton_hero", "path": BASE_CHARS + "mon_skeleton.glb", "scale": 0.94, "y_off": -0.010, "tint": Color(0.90, 0.94, 1.0), "eye_fwd": 0.16, "eye_y_add": 0.14, "walk_spd": 0.86, "run_spd": 2.18, "hand_scale": 1.12}
	if s.contains("ghoul") or s.contains("食尸鬼"):
		return {"key": "ghoul_hero", "path": BASE_CHARS + "mon_zombie_fiend.glb", "scale": 0.60, "y_off": -0.010, "tint": Color(0.82, 0.92, 0.80), "eye_fwd": 0.18, "eye_y_add": 0.14, "walk_spd": 0.72, "run_spd": 1.90, "hand_scale": 1.65}
	if s.contains("merfolk") or s.contains("naga") or s.contains("octopode") or s.contains("barachi") or s.contains("人鱼") or s.contains("娜迦") or s.contains("八爪") or s.contains("章鱼人") or s.contains("蛙人"):
		var is_aq := s.contains("merfolk") or s.contains("barachi") or s.contains("人鱼") or s.contains("蛙")
		return {"key": "sea_occ_aq" if is_aq else "sea_occ_np", "path": BASE_CHARS + "char_sea_occultist.glb", "scale": 0.90, "y_off": -0.010, "tint": Color(0.78, 0.98, 0.90) if is_aq else Color(0.88, 0.82, 1.0), "eye_fwd": 0.18, "eye_y_add": 0.14, "walk_spd": 0.72, "run_spd": 1.92, "hand_scale": 1.12}
	if s.contains("kobold") or s.contains("狗头人"):
		return {"key": "kobold_hero", "path": BASE_CHARS + "mon_kobold.glb", "scale": 0.78, "y_off": -0.010, "tint": Color.WHITE, "eye_fwd": 0.16, "eye_y_add": 0.12, "walk_spd": 0.58, "run_spd": 1.54, "hand_scale": 1.25}
	if s.contains("gnoll") or s.contains("豺狼"):
		return {"key": "gnoll_hero", "path": BASE_CHARS + "mon_goblin_berserker.glb", "scale": 1.06, "y_off": -0.010, "tint": Color(0.96, 0.86, 0.70), "eye_fwd": 0.18, "eye_y_add": 0.14, "walk_spd": 0.64, "run_spd": 1.72, "hand_scale": 1.02}
	if s.contains("coglin") or s.contains("齿轮") or s.contains("forge"):
		return {"key": "forge_knight", "path": BASE_CHARS + "char_forge_knight.glb", "scale": 0.80, "y_off": -0.012, "tint": Color.WHITE, "eye_fwd": 0.18, "eye_y_add": 0.14, "walk_spd": 0.74, "run_spd": 1.96, "hand_scale": 1.22}
	if s.contains("human") or s.contains("人类"):
		return {"key": "human", "path": BASE_CHARS + "char_human_knight.glb", "scale": 0.94, "y_off": -0.012, "tint": Color.WHITE, "eye_fwd": 0.16, "eye_y_add": 0.14, "walk_spd": 0.74, "run_spd": 1.98, "hand_scale": 1.08}
	if s.contains("felid") or s.contains("猫"):
		return {"key": "deep_dweller", "path": BASE_CHARS + "char_deep_dweller.glb", "scale": 0.68, "y_off": -0.008, "tint": Color(0.95, 0.88, 0.76), "eye_fwd": 0.15, "eye_y_add": 0.12, "walk_spd": 0.62, "run_spd": 1.70, "hand_scale": 1.32}
	# 默认：山地矮人（保留 v1-v12 完美调校基准）
	return {"key": "dwarf", "path": BASE_CHARS + "hero_dwarf_knight.glb", "scale": 1.08, "y_off": -0.012, "tint": Color.WHITE, "eye_fwd": 0.14, "eye_y_add": 0.14, "walk_spd": 0.55, "run_spd": 1.45, "hand_scale": 1.0}


static func pick_weapon_spec(wpn_en: String, wpn_zh: String = "", cls: int = -1, is_ranged: bool = false) -> Dictionary:
	var s := (wpn_en + " " + wpn_zh).to_lower().strip_edges()
	if s == "":
		return {"key": "unarmed", "path": "", "scale": 1.0, "offset": Vector3.ZERO, "rot_deg": Vector3.ZERO, "b_in": Vector3(0.0, 0.04, 0.0), "b_out": Vector3(0.0, 0.24, 0.0), "b_c": Vector3(0.0, 0.16, 0.0), "ranged": false, "staff": false, "reach": 0.55}
	if cls==3 or "wand" in s or "魔杖" in s:
		return Armory._spec("wand",1.,.123,.5,.0,.75,true)
	var shaped:=Armory.weapon(s)
	if not shaped.is_empty():return shaped
	if s.contains("battleaxe") or s.contains("executioner") or s.contains("战巨斧") or s.contains("刽子手巨斧") or s.contains("双手战斧") or s.contains("处决") or s.contains("双刃斧"):
		return Armory._spec("greataxe",1.,.62,1.08,.284,1.18)
	if s.contains("hand axe") or s.contains("手斧"):
		return Armory._spec("hand_axe",1.045,.392,.65,.151,.9)
	if s.contains("axe") or (s.contains("斧") and not s.contains("长柄月斧")):
		return Armory._spec("axe",1.05,.48,.84,.268,1.02)
	# 手持中心已由 Blender 导出时统一，刃口坐标在掌心空间。
	if s.contains("quick blade") or s.contains("迅捷") or s.contains("jewel"):
		return Armory._spec("jdagger",1,0.142,0.467,0.07,0.72)
	if s.contains("dagger") or s.contains("knife") or s.contains("匕首") or s.contains("短刀"):
		return Armory._spec("dagger",1,0.124,0.459,0.015,0.74)
	if s.contains("rapier") or s.contains("细剑") or s.contains("刺剑") or s.contains("短剑"):
		return Armory._spec("rapier",1,0.157,0.938,0.009,1.04)
	if s.contains("great sword") or s.contains("triple sword") or s.contains("巨剑") or s.contains("三重剑"):
		return Armory._spec("greatsword",1,0.346,1.21,0.014,1.22)
	if s.contains("falchion") or s.contains("scimitar") or s.contains("cleaver") or s.contains("弯刀") or s.contains("砍刀"):
		return Armory._spec("falchion",1,0.22,0.9,0.121,1.04)
	if s.contains("sword") or s.contains("blade") or s.contains("之刃") or s.contains("katana") or s.contains("剑") or s.contains("刀"):
		return Armory._spec("sword",1,0.22,0.958,0.024,1.06)
	# 长柄
	if s.contains("halberd") or s.contains("glaive") or s.contains("bardiche") or s.contains("长柄月斧") or s.contains("scythe") or s.contains("戟") or s.contains("镰"):
		return Armory._spec("halberd",1,0.607,1.14,0.136,1.18)
	if s.contains("spear") or s.contains("partisan") or s.contains("lance") or s.contains("矛") or s.contains("叉") or s.contains("枪"):
		return Armory._spec("spear",1,0.729,1.092,0.013,1.18)
	# 钝器/锤/镐
	if s.contains("great mace") or s.contains("dire flail") or s.contains("giant") or s.contains("maul") or s.contains("巨锤") or s.contains("巨棒"):
		return Armory._spec("maul",1,0.628,0.877,0.228,1.08)
	if s.contains("pick") or s.contains("镐"):
		return Armory._spec("warpick",1,0.475,0.699,0.18,1)
	if s.contains("mace") or s.contains("hammer") or s.contains("flail") or s.contains("morningstar") or s.contains("eveningstar") or s.contains("club") or s.contains("whip") or s.contains("scourge") or s.contains("锤") or s.contains("棒") or s.contains("鞭") or s.contains("链枷"):
		return Armory._spec("warhammer",1,0.498,0.693,0.213,1.04)
	# 远程弓弩
	if s.contains("crossbow") or s.contains("arbalest") or s.contains("cannon") or s.contains("orcbow") or s.contains("弩") or s.contains("炮"):
		return Armory._spec("crossbow",1,0.07,0.455,0,0.8,true)
	if is_ranged or s.contains("bow") or s.contains("sling") or s.contains("弓") or s.contains("投石"):
		return Armory._spec("bow",0.895,-0.25,0.49,0,0.8,true)
	# 法杖/木棍/魔杖
	if s.contains("quarterstaff") or s.contains("lajatang") or s.contains("双月战杖") or s.contains("长棍") or s.contains("棍"):
		return Armory._spec("qstaff",1,0.32,0.888,0,1.08)
	if cls == 9 or s.contains("staff") or s.contains("法杖") or s.contains("权杖"):
		var is_nat := s.contains("earth") or s.contains("poison") or s.contains("alchemy") or s.contains("summon") or s.contains("土") or s.contains("毒") or s.contains("召")
		return Armory._spec("dstaff" if is_nat else "astaff",1.,.608,1.01,.074,1.08)
	return Armory._spec("sword",1.,.22,.958,.024,1.06)


static func pick_shield_spec(sh_en: String, sh_zh: String = "") -> Dictionary:
	var s := (sh_en + " " + sh_zh).to_lower().strip_edges()
	if s == "" or s.contains("orb") or s.contains("宝珠"):
		return {"key": "none", "path": "", "scale": 1.0}
	if s.contains("tower") or s.contains("塔盾"):
		return {"key": "tower", "path": Armory.ROOT + "tower.glb", "scale": 0.64, "world_h": 0.94, "out_z": 0.135, "rot_y": 0.0}
	if s.contains("kite") or s.contains("鸢盾") or s.contains("风筝"):
		return {"key": "kite", "path": Armory.ROOT + "kite.glb", "scale": 0.78, "world_h": 0.72, "out_z": 0.130, "rot_y": 0.0}
	if s.contains("buckler") or s.contains("小圆盾") or s.contains("圆盾") or s.contains("shield") or s.contains("盾"):
		return {"key": "buckler", "path": Armory.ROOT + "buckler.glb", "scale": 0.72, "world_h": 0.52, "out_z": 0.140, "rot_y": 0.0}
	return {"key": "none", "path": "", "scale": 1.0}


static func _mspec(path: String, scl: float, y_off: float, h: float, r: float, ws: float, rs: float, mode: String, tint: Color = Color.WHITE, plant: bool = false, fly: bool = false) -> Dictionary:
	return {
		"path": path, "scale": scl, "y_off": y_off, "height": h, "radius": r,
		"walk_spd": ws, "run_spd": rs, "is_plant": plant, "is_fly": fly,
		"tint": tint, "move_mode": mode,
	}


# M_NO_THREAT flora in the bundled mon-data.h. P also includes acid spitters,
# spellcasters and other genuine threats. Unknown species stay targetable.
const PASSIVE_FLORA:={
	"植物":true,"灌木丛":true,"枯萎植物":true,"恶魔植物":true,"真菌":true,
	"毒蕈":true,"荆棘丛":true,"圣莲":true,"石化之花":true,
	"plant":true,"bush":true,"withered plant":true,"demonic plant":true,"fungus":true,
	"toadstool":true,"briar patch":true,"sacred lotus":true,"petrified flower":true
}
static func is_passive_flora(sym:String,zh:String)->bool:
	return sym=="P" and PASSIVE_FLORA.has(zh.to_lower())

static func is_wild_flora(sym:String,zh:String)->bool:
	if sym=="P":return not is_passive_flora(sym,zh)
	return zh in ["荆棘猎手","死帽菇","催眠菇","游荡蘑菇","thorn hunter","deathcap","sleepcap","wandering mushroom"] or zh.contains("树人") or zh.contains("藤妖") or zh.contains("曼德拉") or zh.contains("花妖") or zh.contains("漫游蘑菇") or zh.contains("红树")

static func pick_monster_spec(sym: String, zh: String) -> Dictionary:
	if zh.begins_with("狐火") or zh.to_lower()=="foxfire":
		return _mspec("",1.,0.,1.18,.29,0.,0.,"foxfire",Color.WHITE,false,true)
	var zl := zh.to_lower()
	# 0. 8 款 Blender 5.2 专属高模标志性怪物（法球/九头蛇/史莱姆/恶魔领主/冰魔/魔眼/巫妖/深渊星魔）
	if zl.contains("火焰法球") or zl.contains("orb of fire") or zl.contains("orb guardian") or zl.contains("佐特守护") or zl.contains("火焰漩涡") or zl.contains("fire vortex") or (zl.contains("法球") and not zl.contains("眼")):
		var ft := Color(1.0, 0.88, 0.78) if (zl.contains("火") or zl.contains("fire")) else Color(0.84, 0.74, 1.0)
		return _mspec(BASE_BEYOND_MON + "mon_orb_of_fire.glb", 0.92, 0.0, 1.92, 0.50, 0.82, 2.0, "orb_spin", ft, false, true)
	if zl.contains("九头蛇") or zl.contains("多头蛇") or zl.contains("hydra"):
		return _mspec(BASE_BEYOND_MON + "mon_hydra.glb", 0.96, 0.0, 2.04, 0.58, 0.86, 1.85, "hydra", Color.WHITE)
	if zl.contains("魔眼") or zl.contains("漂浮之眼") or zl.contains("闪耀之眼") or zl.contains("毁灭之眼") or zl.contains("黄金之眼") or zl.contains("巨眼") or zl.contains("floating eye") or zl.contains("shining eye") or zl.contains("eye of") or zl.contains("orb of eyes"):
		var et := Color(1.0, 0.90, 0.52) if (zl.contains("金") or zl.contains("gold")) else (Color(1.0, 0.58, 0.56) if (zl.contains("毁灭") or zl.contains("devast")) else Color.WHITE)
		return _mspec(BASE_BEYOND_MON + "mon_watcher_eye.glb", 0.96, 0.0, 1.78, 0.46, 0.78, 1.90, "orb_spin", et, false, true)
	if sym == "L" or zl.contains("巫妖") or zl.contains("lich") or zl.contains("诅咒头骨") or zl.contains("curse skull"):
		var lt := Color(0.96, 0.82, 1.0) if (zl.contains("古") or zl.contains("恐") or zl.contains("ancient") or zl.contains("dread")) else Color.WHITE
		return _mspec(BASE_BEYOND_MON + "mon_lich_king.glb", 0.94, 0.0, 2.24, 0.48, 0.72, 1.88, "lich_hover", lt, false, true)
	if zl.contains("冰魔") or zl.contains("寒霜恶魔") or zl.contains("暴雪魔") or zl.contains("冰霜恶魔") or zl.contains("ice fiend") or zl.contains("blizzard demon") or zl.contains("ice devil"):
		return _mspec(BASE_BEYOND_MON + "mon_ice_fiend.glb", 0.94, 0.0, 2.30, 0.54, 0.76, 1.92, "frost_hover", Color.WHITE, false, true)
	if sym in ["1", "2", "&"] or zl.contains("大恶魔") or zl.contains("恶魔领主") or zl.contains("炎魔") or zl.contains("巴洛") or zl.contains("硫磺魔") or zl.contains("地狱哨兵") or zl.contains("处刑魔") or zl.contains("混沌领主") or zl.contains("balrug") or zl.contains("brimstone fiend") or zl.contains("demon lord") or zl.contains("hell sentinel"):
		return _mspec(BASE_BEYOND_MON + "mon_demon_lord.glb", 0.94, 0.0, 2.40, 0.58, 0.78, 2.02, "demon_hover", Color.WHITE)
	if sym in ["J", "j"] or zl.contains("史莱姆") or zl.contains("软泥") or zl.contains("果冻") or zl.contains("皇家果冻") or zl.contains("酸液怪") or zl.contains("slime") or zl.contains("jelly") or zl.contains("acid blob"):
		var is_royal := zl.contains("皇") or zl.contains("royal") or zl.contains("巨") or zl.contains("titanic")
		var sl_t := Color(0.56, 0.88, 1.0) if (zl.contains("蔚蓝") or zl.contains("azure")) else (Color(1.0, 0.86, 0.46) if (zl.contains("闪") or zl.contains("金") or zl.contains("shining")) else Color.WHITE)
		return _mspec(BASE_BEYOND_MON + "mon_slime_royal.glb", 1.06 if is_royal else 0.78, 0.0, 1.48 if is_royal else 1.08, 0.54 if is_royal else 0.44, 0.64, 1.32, "slime_pulse", sl_t)
	if sym == "X" or zl.contains("深渊") or zl.contains("星魔") or zl.contains("星咒") or zl.contains("恶星") or zl.contains("触手巨怪") or zl.contains("畸变") or zl.contains("wretched star") or zl.contains("starcursed") or zl.contains("tentacled") or zl.contains("thrashing horror"):
		return _mspec(BASE_BEYOND_MON + "mon_abyss_star.glb", 0.94, 0.0, 1.92, 0.52, 0.78, 1.92, "orb_spin", Color.WHITE, false, true)
	# 1. 植物与花妖元素
	if is_wild_flora(sym,zh):
		return _mspec(BASE_CHARS + "char_bloom_elemental.glb", 0.86, -0.01, 1.72, 0.46, 0.56, 1.42, "biped")
	if is_passive_flora(sym,zh):
		return _mspec(BASE_ENV + "tree_gnarled_3d.glb", 0.45, 0.0, 1.15, 0.42, 0.0, 0.0, "static", Color.WHITE, true, false)

	# 2. 龙类与龙裔
	if sym in ["D", "d"] or zh.contains("龙裔") or zh.contains("龙人") or zh.contains("龙"):
		var is_big := (sym == "D" or zh.contains("巨龙") or zh.contains("火龙") or zh.contains("冰龙") or zh.contains("金龙") or zh.contains("暗影龙") or zh.contains("珍珠龙") or zh.contains("风暴龙"))
		var dt := Color(1.0, 0.56, 0.46) if (zh.contains("火") or zh.contains("红")) else (Color(0.76, 0.94, 1.0) if (zh.contains("冰") or zh.contains("白")) else (Color(1.0, 0.90, 0.48) if zh.contains("金") else (Color(0.56, 0.94, 0.60) if (zh.contains("毒") or zh.contains("绿") or zh.contains("酸")) else (Color(0.72, 0.62, 0.98) if (zh.contains("暗") or zh.contains("紫")) else Color(0.84, 0.88, 0.92)))))
		if sym == "D" and not zh.contains("龙裔") and not zh.contains("龙人"):
			return _mspec(BASE_CHARS + "char_dragonborn.glb", 1.16 if is_big else 0.94, -0.012, 2.30 if is_big else 1.88, 0.58 if is_big else 0.48, 0.72, 1.88, "biped", dt)
		return _mspec(BASE_CHARS + "char_dragonborn.glb", 0.92, -0.012, 1.84, 0.46, 0.76, 2.02, "biped", dt)

	# 3. 天界与天使
	if sym == "A" or zh.contains("天使") or zh.contains("炽天使") or zh.contains("提婆") or zh.contains("阿皮斯") or zh.contains("圣光"):
		return _mspec(BASE_CHARS + "char_angel.glb", 0.94, 0.24, 2.05, 0.46, 0.82, 2.15, "fly", Color.WHITE, false, true)

	# 4. 亡灵高阶（巫妖/木乃伊/骷髅/僵尸/吸血鬼/幽灵）
	if sym in ["L", "M"] or zh.contains("巫妖") or zh.contains("木乃伊") or zh.contains("法老"):
		var lt := Color(0.84, 0.72, 1.0) if (sym == "L" or zh.contains("巫妖")) else Color(0.96, 0.90, 0.74)
		return _mspec(BASE_CHARS + "char_morbex.glb", 0.92 if sym == "L" else 0.86, -0.01, 1.86, 0.45, 0.68, 1.82, "biped", lt)
	if sym == "V" or zh.contains("吸血鬼"):
		return _mspec(BASE_CHARS + "char_dark_knight.glb", 0.88, -0.012, 1.76, 0.44, 0.80, 2.12, "biped", Color(0.86, 0.78, 0.96))
	if sym in ["z", "Z"] or zh.contains("骷髅") or zh.contains("僵尸") or zh.contains("骸骨") or zh.contains("食尸鬼") or zh.contains("腐尸"):
		if zh.contains("骷髅") or zh.contains("骸骨") or zh.contains("骨"):
			return _mspec(BASE_CHARS + "mon_skeleton.glb", 0.92, -0.01, 1.65, 0.42, 0.88, 2.21, "biped")
		return _mspec(BASE_CHARS + "mon_zombie_fiend.glb", 0.56, -0.01, 1.68, 0.45, 0.71, 1.89, "biped", Color(0.84, 0.90, 0.82))
	if sym in ["G", "W"] or zh.contains("幽灵") or zh.contains("怨灵") or zh.contains("暗影") or zh.contains("幻影") or zh.contains("死灵"):
		return _mspec(BASE_CHARS + "mon_ghost.glb", 0.92, 0.08, 1.68, 0.42, 0.84, 2.20, "biped")

	# 5. 哥布林 / 地精 / 狗头人 / 兽人 / 食人魔 / 巨魔 / 巨人 / 牛头人
	if sym == "t" or zh.contains("牛头"):
		return _mspec(BASE_CHARS + "char_minotaur.glb", 0.80, -0.012, 2.08, 0.52, 0.78, 2.05, "biped")
	if sym == "g":
		if zh.contains("大") or zh.contains("狂") or zh.contains("豺狼") or zh.contains("大地精"):
			return _mspec(BASE_CHARS + "mon_goblin_berserker.glb", 0.96, -0.01, 1.38, 0.42, 0.59, 1.59, "biped", Color(0.98, 0.94, 0.88))
		return _mspec(BASE_CHARS + "mon_goblin.glb", 0.96, -0.01, 1.18, 0.38, 0.62, 1.70, "biped")
	if sym in ["K", "k"] or zh.contains("狗头人"):
		return _mspec(BASE_CHARS + "mon_kobold.glb", 0.74, -0.01, 1.22, 0.38, 0.56, 1.50, "biped")
	if sym == "o" or zh.contains("兽人"):
		if zh.contains("猎") or zh.contains("弓") or zh.contains("射手"):
			return _mspec(BASE_CHARS + "char_orc_hunter.glb", 0.84, -0.012, 1.68, 0.44, 0.74, 1.96, "biped")
		if zh.contains("战") or zh.contains("骑") or zh.contains("领") or zh.contains("祭") or zh.contains("巫"):
			return _mspec(BASE_CHARS + "mon_orc_warrior.glb", 0.86, -0.012, 1.72, 0.46, 0.83, 2.18, "biped")
		return _mspec(BASE_CHARS + "mon_orc_brute.glb", 1.02, -0.014, 1.52, 0.45, 0.60, 1.63, "biped")
	if sym == "C" or zh.contains("巨人") or zh.contains("独眼") or zh.contains("泰坦") or zh.contains("霜巨") or zh.contains("火巨"):
		var gt := Color(0.76, 0.90, 1.0) if zh.contains("霜") else (Color(1.0, 0.64, 0.46) if zh.contains("火") else Color(0.92, 0.86, 0.80))
		return _mspec(BASE_CHARS + "char_barbarian.glb", 1.16, -0.014, 2.30, 0.58, 0.72, 1.86, "biped", gt)
	if sym in ["O", "T"] or zh.contains("食人魔") or zh.contains("巨魔"):
		return _mspec(BASE_CHARS + "mon_troll.glb", 0.78, -0.012, 2.00, 0.52, 0.56, 1.60, "biped")

	# 6. 精灵 / 人类 / 半人马 / 天狗 / 人鱼 / 娜迦 / 构装体 / 守卫
	if sym == "e" or zh.contains("精灵"):
		return _mspec(BASE_CHARS + "char_elf_mage.glb", 0.92, -0.01, 1.62, 0.42, 0.76, 2.04, "biped")
	if sym == "c" or zh.contains("半人马") or zh.contains("牦牛人") or zh.contains("甲马") or zh.contains("猎手"):
		return _mspec(BASE_CHARS + "char_dryad.glb" if not zh.contains("牦") else BASE_CHARS + "char_orc_hunter.glb", 0.96, -0.01, 1.72, 0.46, 0.86, 2.28, "biped")
	if sym == "Q" or zh.contains("天狗") or zh.contains("鹰身") or zh.contains("鸟人") or zh.contains("狮鹫"):
		return _mspec(BASE_CHARS + "char_beak_priest.glb", 0.90, 0.04, 1.68, 0.44, 0.78, 2.08, "biped")
	if sym in ["m", "N", "n"] or zh.contains("人鱼") or zh.contains("娜迦") or zh.contains("海妖") or zh.contains("塞壬") or zh.contains("鱼人"):
		if sym == "m" and (zh.contains("蛞蝓") or zh.contains("虫")):
			return _mspec(BASE_CHARS + "mon_slug.glb", 0.155, 0.0, 0.44, 0.40, 0.60, 1.10, "crawl")
		return _mspec(BASE_CHARS + "char_sea_occultist.glb", 0.92, -0.01, 1.76, 0.45, 0.72, 1.92, "biped")
	if sym in ["8", "9"] or zh.contains("魔像") or zh.contains("石像鬼") or zh.contains("构装") or zh.contains("雕像") or zh.contains("守护者"):
		if zh.contains("石像鬼"):
			return _mspec(BASE_CHARS + "char_aurelian.glb", 0.84, 0.06, 1.66, 0.44, 0.72, 1.94, "biped", Color(0.74, 0.76, 0.80))
		return _mspec(BASE_CHARS + "char_forge_knight.glb", 0.92, -0.012, 2.02, 0.52, 0.64, 1.68, "biped")
	if sym in ["X", "v", "E"] or zh.contains("元素") or zh.contains("星") or zh.contains("佐特") or zh.contains("法球") or zh.contains("火焰球"):
		var et := Color(1.0, 0.54, 0.22) if (zh.contains("火") or zh.contains("佐特")) else (Color(0.62, 0.88, 1.0) if (zh.contains("冰") or zh.contains("风") or zh.contains("气")) else Color(0.84, 0.72, 1.0))
		return _mspec(BASE_CHARS + "char_starkeeper.glb", 0.92, 0.12, 1.88, 0.46, 0.76, 2.02, "biped", et)
	if sym == "@" or sym == "p" or zh.contains("人类") or zh.contains("骑士") or zh.contains("卫兵") or zh.contains("宝库") or zh.contains("刺客") or zh.contains("巫师") or zh.contains("法师") or zh.contains("牧师") or zh.contains("圣骑"):
		if zh.contains("死") or zh.contains("暗") or zh.contains("地狱") or zh.contains("黑") or zh.contains("刺"):
			return _mspec(BASE_CHARS + "char_dark_knight.glb", 0.90, -0.012, 1.78, 0.45, 0.76, 2.02, "biped")
		if zh.contains("法") or zh.contains("巫") or zh.contains("术") or zh.contains("魔导"):
			return _mspec(BASE_CHARS + "char_starkeeper.glb", 0.88, -0.01, 1.78, 0.44, 0.72, 1.92, "biped")
		if zh.contains("宝库") or zh.contains("圣") or zh.contains("金"):
			return _mspec(BASE_CHARS + "char_aurelian.glb", 0.92, -0.012, 1.82, 0.46, 0.76, 2.02, "biped")
		return _mspec(BASE_CHARS + "char_human_knight.glb", 0.94, -0.012, 1.69, 0.44, 0.74, 1.98, "biped")
	if sym in ["q", "x", "f", "U"] or zh.contains("丑") or zh.contains("畸") or zh.contains("恐") or zh.contains("地狱犬"):
		if zh.contains("犬") or zh.contains("狼") or zh.contains("猫") or zh.contains("虎"):
			return _mspec(BASE_CHARS + "mon_hound.glb", 1.18, 0.0, 1.00, 0.44, 0.42, 0.90, "quadruped", Color(1.0, 0.56, 0.44) if zh.contains("地狱") else Color.WHITE)
		return _mspec(BASE_CHARS + "char_deep_dweller.glb", 0.88, -0.01, 1.72, 0.45, 0.70, 1.84, "biped", Color(0.84, 0.74, 0.96))

	# 7. 野兽 / 爬虫 / 昆虫 / 软泥
	if sym == "r" or zh.contains("鼠") or zh.contains("袋鼠"):
		return _mspec(BASE_CHARS + "mon_rat.glb", 1.24, 0.0, 0.56, 0.38, 0.28, 0.56, "quadruped")
	if sym in ["b", "B"] or zh.contains("蝙蝠") or zh.contains("飞虫") or zh.contains("蜂") or zh.contains("蚊") or zh.contains("蝶"):
		return _mspec(BASE_CHARS + "mon_bat.glb", 1.48, 0.56, 1.15, 0.38, 0.80, 1.60, "fly", Color.WHITE, false, true)
	if sym in ["h", "u", "Y", "H"] or zh.contains("豺狼") or zh.contains("猎犬") or zh.contains("犬") or zh.contains("狼") or zh.contains("熊") or zh.contains("牦牛") or zh.contains("猪") or zh.contains("象"):
		if zh.contains("豺狼"):
			return _mspec(BASE_CHARS + "mon_goblin_berserker.glb", 0.98, -0.01, 1.46, 0.42, 0.62, 1.66, "biped", Color(0.96, 0.84, 0.68))
		var hs := 1.45 if (zh.contains("熊") or zh.contains("象") or zh.contains("牦牛")) else 1.12
		return _mspec(BASE_CHARS + "mon_hound.glb", hs, 0.0, 0.94 * (hs / 1.12), 0.46 if hs > 1.2 else 0.42, 0.40, 0.86, "quadruped")
	if sym == "S" or zh.contains("蛇") or zh.contains("蟒") or zh.contains("蝮") or zh.contains("九头蛇"):
		return _mspec(BASE_CHARS + "mon_cobra.glb", 1.55 if zh.contains("九头") else 1.22, 0.0, 1.15 if zh.contains("九头") else 0.84, 0.48 if zh.contains("九头") else 0.42, 0.96, 1.78, "slither")
	if sym == "l" or zh.contains("蜥") or zh.contains("壁虎") or zh.contains("鳄") or zh.contains("龟") or zh.contains("蝾螈"):
		return _mspec(BASE_CHARS + "mon_lizard.glb", 0.56 if zh.contains("鳄") else 0.44, 0.0, 0.56 if zh.contains("鳄") else 0.45, 0.44, 0.20, 0.55, "quadruped", Color(0.86, 0.96, 0.82))
	if sym in ["s", "a"] or zh.contains("蛛") or zh.contains("蟑螂") or zh.contains("蚁") or zh.contains("蝎") or zh.contains("甲虫"):
		return _mspec(BASE_CHARS + "mon_spider.glb", 3.20, 0.0, 0.54, 0.44, 0.65, 1.35, "quadruped")
	if sym == "F" or zh.contains("蛙") or zh.contains("蟾"):
		return _mspec(BASE_CHARS + "mon_frog.glb", 5.40, 0.0, 0.56, 0.40, 0.35, 1.08, "quadruped")
	if sym == "w" or zh.contains("蜈蚣") or zh.contains("蠕虫") or zh.contains("蚓"):
		return _mspec(BASE_CHARS + "char_centipede.glb", 1.12, 0.0, 0.44, 0.42, 0.58, 1.15, "crawl")
	if sym in ["m", "J", "j"] or zh.contains("蛞蝓") or zh.contains("软泥") or zh.contains("史莱姆") or zh.contains("内质") or zh.contains("果冻") or zh.contains("虫"):
		var st := Color(0.45, 0.95, 0.58) if (sym == "J" or zh.contains("软泥") or zh.contains("史莱姆") or zh.contains("果冻")) else Color.WHITE
		return _mspec(BASE_CHARS + "mon_slug.glb", 0.155, 0.0, 0.44, 0.40, 0.60, 1.10, "crawl", st)

	# 8. 恶魔（1-5 阶 + 领主 &）
	if sym in ["1", "2", "&"] or zh.contains("大恶魔") or zh.contains("恶魔领主") or zh.contains("巴洛") or zh.contains("炎魔") or zh.contains("混沌领主"):
		return _mspec(BASE_CHARS + "char_barbarian.glb", 1.18, -0.014, 2.34, 0.58, 0.78, 2.06, "biped", Color(1.0, 0.42, 0.34))
	if sym in ["3", "4", "5", "i"] or zh.contains("恶魔") or zh.contains("小魔") or zh.contains("魔鬼"):
		return _mspec(BASE_CHARS + "mon_swamp_imp.glb", 1.08 if sym in ["3", "4"] else 0.96, -0.01, 1.32 if sym in ["3", "4"] else 1.18, 0.42, 0.46, 1.29, "biped", Color(1.0, 0.68, 0.60) if (zh.contains("红") or zh.contains("绯") or sym in ["3", "4"]) else Color.WHITE)

	return _mspec(BASE_CHARS + "mon_imp_cultist.glb", 0.80, -0.01, 1.54, 0.42, 0.77, 2.05, "biped")

# Shared between a ground prop and the optional inventory turntable. Never
# ask Core for a real identity, value or brand to choose a display model.
static func display_spec(cls:int,public_name:String)->Dictionary:
	var style:=""
	var path:=""
	var factor:=1.
	var met:=.14
	var rough:=.63
	var flip:=false
	match cls:
		0,3,9:
			var info:=pick_weapon_spec(public_name,"",cls)
			style=info.key
			path=info.path
			factor=info.scale*.91 if cls==0 else (.72 if cls==9 else 1.15)
			flip=is_equal_approx(absf(info.rot_deg.z),180.)
			var wood:=Armory.mostly_wood(style)
			met=(.1 if wood else .37) if cls==0 else (.18 if cls==9 else .22)
			rough=(.57 if wood else .39) if cls==0 else (.54 if cls==9 else .4)
		6:
			style="amulet" if "amulet" in public_name.to_lower() or "护符" in public_name or "项链" in public_name or "护身符" in public_name else "ring"
			path=Armory.ROOT+style+".glb"
			factor=1.24
			met=.36
			rough=.33
		1:
			style=Armory.missile(public_name)
			path=Armory.ROOT+style+".glb"
			factor=1.27 if style=="stones" else 1.
			met=.04 if style=="stones" else .14
			rough=.73
		2:
			var info:=pick_shield_spec(public_name)
			style=info.key
			path=info.path
			if path=="":
				style=Armory.apparel(public_name)
				path=Armory.ROOT+style+".glb"
			factor=info.scale*.99
			var light:=style in ["robe","leather","boots","mantle","hat"]
			met=.04 if light else .34
			rough=.66 if light else .42
		_:return {}
	if path.is_empty() or not ResourceLoader.exists(path):return {}
	return {"key":style,"path":path,"scale":factor,"metal":met,"rough":rough,"flip":flip,"class":cls}
