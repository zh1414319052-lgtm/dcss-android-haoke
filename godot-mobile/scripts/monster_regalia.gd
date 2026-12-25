extends RefCounted
class_name MonsterRegalia

## Physically calibrated PBR material specialization for ALL monsters (both the 8
## bespoke Blender 5.2 hero-tier GLBs and all 37+ existing Polyfork monsters).
## Strictly avoids flat shadow-washing emission so dark obsidian, crimson, glacial,
## and emerald surfaces keep deep sculpted AgX-calibrated contrast.

static func style_monster_shader(shm: ShaderMaterial, part: String, sym: String, zh: String, is_bespoke: bool) -> void:
	var low_p := part.to_lower()
	var low_z := zh.to_lower()
	var is_ring := low_p.contains("spinring") or low_p.contains("crown") or low_p.contains("halo")
	var is_metal_part := is_ring or low_p.contains("armour") or low_p.contains("armor") or low_p.contains("helmet") \
		or low_p.contains("breastplate") or low_p.contains("pauldron") or low_p.contains("shield") \
		or low_p.contains("sword") or low_p.contains("axe") or low_p.contains("blade") or low_p.contains("spear")
	var is_cloth_part := low_p.contains("robe") or low_p.contains("cape") or low_p.contains("cloak") or low_p.contains("sash") or low_p.contains("tabard")

	var hostile := 0.10 if is_bespoke else 0.18
	var steel := 0.0
	var enamel := 0.0
	var scales := 0.0
	var russet := 0.0
	var fabric := 0.0
	var rough := 0.52
	var metal := 0.12

	# 1. Glacial / Ice / Frost fiends & giants
	if low_z.contains("冰") or low_z.contains("霜") or low_z.contains("寒") or low_z.contains("雪") or low_z.contains("ice") or low_z.contains("frost") or low_z.contains("blizzard"):
		steel = 0.22 if is_metal_part else 0.06
		scales = 0.24
		enamel = 0.28
		rough = 0.34
		metal = 0.22
		hostile = 0.12 if is_bespoke else 0.22
	# 2. Arcane / Zot / Fire Orb / Lich / Watcher Eye / Abyss Star / Angel
	elif sym in ["L", "A", "X", "v", "E"] or low_z.contains("法球") or low_z.contains("佐特") or low_z.contains("巫妖") or low_z.contains("魔眼") or low_z.contains("之眼") or low_z.contains("星魔") or low_z.contains("深渊") or low_z.contains("天使") or low_z.contains("lich") or low_z.contains("orb") or low_z.contains("eye"):
		enamel = 0.42
		steel = 0.48 if is_ring else 0.08
		scales = 0.14 if (low_z.contains("眼") or low_z.contains("深渊") or low_z.contains("星")) else 0.0
		rough = 0.34 if is_ring else 0.44
		metal = 0.38 if is_ring else 0.18
		hostile = 0.10 if is_bespoke else 0.22
	# 3. Demonic / Balrug / Demon Lord / Hell / Imps
	elif sym in ["1", "2", "3", "4", "5", "&", "i"] or low_z.contains("恶魔") or low_z.contains("炎魔") or low_z.contains("巴洛") or low_z.contains("魔鬼") or low_z.contains("demon") or low_z.contains("balrug") or low_z.contains("fiend"):
		russet = 0.24
		enamel = 0.30
		steel = 0.28 if is_metal_part else 0.04
		rough = 0.46
		metal = 0.18
		hostile = 0.10 if is_bespoke else 0.24
	# 4. Caustic Slime / Royal Jelly / Acid / Slug
	elif sym in ["J", "j"] or low_z.contains("史莱姆") or low_z.contains("软泥") or low_z.contains("果冻") or low_z.contains("酸") or low_z.contains("蛞蝓") or low_z.contains("slime") or low_z.contains("jelly"):
		scales = 0.22
		enamel = 0.32
		rough = 0.28
		metal = 0.10
		hostile = 0.12 if is_bespoke else 0.22
	# 5. Scaled Reptiles / Dragons / Hydras / Nagas / Cobras / Lizards
	elif sym in ["D", "d", "S", "N", "n", "l"] or low_z.contains("龙") or low_z.contains("蛇") or low_z.contains("娜迦") or low_z.contains("蜥") or low_z.contains("鳄") or low_z.contains("hydra") or low_z.contains("dragon"):
		scales = 0.32
		enamel = 0.28
		rough = 0.40
		metal = 0.14
		hostile = 0.12 if is_bespoke else 0.22
	# 6. Spectral / Ghosts / Wraiths / Shadows
	elif sym in ["G", "W"] or low_z.contains("幽灵") or low_z.contains("怨灵") or low_z.contains("暗影") or low_z.contains("ghost") or low_z.contains("wraith"):
		scales = 0.42
		rough = 0.36
		metal = 0.10
		hostile = 0.26
	# 7. Constructs / Golems / Statues / Guardians / Armored Knights & Warriors
	elif sym in ["8", "9", "@", "p", "t"] or low_z.contains("魔像") or low_z.contains("石像") or low_z.contains("骑士") or low_z.contains("卫兵") or low_z.contains("战") or low_z.contains("牛头") or low_z.contains("宝库"):
		steel = 0.72 if is_metal_part else 0.26
		enamel = 0.52
		fabric = 0.56 if is_cloth_part else 0.0
		rough = 0.36 if is_metal_part else 0.50
		metal = 0.36 if is_metal_part else 0.18
		hostile = 0.20
	# 8. Beasts / Orcs / Goblins / Trolls / Ogres / Undead
	else:
		steel = 0.64 if is_metal_part else 0.0
		fabric = 0.52 if is_cloth_part else 0.0
		russet = 0.24 if (sym in ["o", "O", "T", "C", "g", "h", "r"] or low_z.contains("兽人") or low_z.contains("食人魔") or low_z.contains("巨魔")) else 0.12
		enamel = 0.28 if is_metal_part else 0.10
		rough = 0.38 if is_metal_part else 0.56
		metal = 0.30 if is_metal_part else 0.08
		hostile = 0.18

	shm.set_shader_parameter("bespoke", 1.0 if is_bespoke else 0.0)
	shm.set_shader_parameter("steel", steel)
	shm.set_shader_parameter("enamel", enamel)
	shm.set_shader_parameter("scales", scales)
	shm.set_shader_parameter("russet", russet)
	shm.set_shader_parameter("fabric", fabric)
	shm.set_shader_parameter("hostile", hostile)
	shm.set_shader_parameter("roughness_val", rough)
	shm.set_shader_parameter("metallic_val", metal)
