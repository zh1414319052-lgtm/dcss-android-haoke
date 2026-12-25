extends RefCounted
## Per-potion 2D vial renderer. Recolors only the glowing liquid inside the
## painted glass bulb of prots.png tile 30, preserving the wooden cork, twine,
## glass highlights and dark inset frame across every 2D list and detail view.
const Art = preload("res://scripts/ember_art.gd")
const Frame = preload("res://scripts/vault_gallery.gd")
const Armour = preload("res://assets/ember/prots.png")

# Order matters: match specific compounds (sapphire, ruby, coppery, amethyst,
# puce, emerald, inky, silvery) before shorter base colour words.
const UNID_COLOURS := [
	["sapphire", ["sapphire", "蓝宝石", "宝石蓝"], "2674ff", "74b8ff", false, false],
	["amethyst", ["amethyst", "紫水晶"], "a84eff", "d396ff", false, false],
	["emerald", ["emerald", "翡翠绿", "祖母绿", "翡翠"], "18cc66", "6ff5a8", false, false],
	["ruby", ["ruby", "红宝石", "宝石红"], "e81d3e", "ff7088", false, false],
	["coppery", ["coppery", "红铜色", "红铜", "铜色"], "cf6a34", "f2a072", false, false],
	["silvery", ["silvery", "银白色", "银色", "银白"], "ccd9e8", "e2edf8", false, true],
	["golden", ["golden", "镀金", "金色", "黄金", "琥珀色", "琥珀"], "f2b526", "ffd96e", false, false],
	["clear", ["clear", "清澈", "透明"], "cceeff", "9ce2ff", false, true],
	["inky", ["inky", "墨黑色", "墨黑", "墨色"], "1e2844", "7288c4", true, false],
	["puce", ["puce", "暗紫褐"], "7d3c56", "c77e9c", false, false],
	["dark", ["dark", "深暗", "暗色"], "2f2440", "927eb8", true, false],
	["black", ["black", "黑色"], "242936", "8392ad", true, false],
	["white", ["white", "白色", "乳白"], "edf4fb", "ffffff", false, true],
	["cyan", ["cyan", "青色"], "1cd6e8", "76f4ff", false, false],
	["purple", ["purple", "violet", "紫色", "紫罗兰"], "8e38db", "c68eff", false, false],
	["orange", ["orange", "橙色"], "ff7b20", "ffae6b", false, false],
	["yellow", ["yellow", "黄色"], "f5d428", "ffec78", false, false],
	["pink", ["pink", "粉色"], "ff6aa8", "ffa6cc", false, false],
	["green", ["green", "绿色"], "2eb846", "7ee890", false, false],
	["blue", ["blue", "蓝色"], "2e6ae8", "78abff", false, false],
	["brown", ["brown", "棕色", "褐色"], "9e5c2c", "d99968", false, false],
	["grey", ["grey", "gray", "灰色"], "8894a6", "bcc8d8", false, false],
	["red", ["red", "crimson", "红色", "绯红"], "e02a30", "ff7878", false, false],
]

# Identified DCSS 0.34.1 potion types keep distinct iconic liquid colours.
const ID_COLOURS := [
	["id_heal", ["heal wounds", "疗伤", "治疗伤势", "愈伤"], "f2244a", "ff7890", false, false],
	["id_curing", ["curing", "治愈", "治疗药水"], "24d8e8", "7af2ff", false, false],
	["id_berserk", ["berserk", "狂暴"], "ff3a1c", "ff8366", false, false],
	["id_haste", ["haste", "加速"], "ffe036", "fff08a", false, false],
	["id_might", ["might", "力量", "巨力"], "f05a24", "ff996e", false, false],
	["id_magic", ["magic", "魔力"], "286eff", "78adff", false, false],
	["id_brilliance", ["brilliance", "睿智", "聪慧"], "b25cff", "d8a3ff", false, false],
	["id_resistance", ["resistance", "抗性"], "1fd88a", "78f5be", false, false],
	["id_invis", ["invisibility", "隐身", "隐形"], "cfeaff", "e4f4ff", false, true],
	["id_cancel", ["cancellation", "净化", "取消"], "e0eaf5", "f4f8fc", false, true],
	["id_attract", ["attraction", "吸引", "诱引"], "ff44b8", "ff8fd6", false, false],
	["id_ambrosia", ["ambrosia", "琼浆", "神酒"], "f5b42e", "ffd97a", false, false],
	["id_moonshine", ["moonshine", "月光酒"], "b6d6f5", "d9ebff", false, true],
	["id_enlighten", ["enlightenment", "启迪", "启蒙"], "4ce8ff", "99f4ff", false, false],
	["id_mutation", ["mutation", "突变", "变异"], "92f026", "c4fa78", false, false],
	["id_lignify", ["lignification", "树化"], "4ea334", "8fd674", false, false],
	["id_exp", ["experience", "经验"], "ffe15c", "fff1a3", false, false],
]

static var _base_img: Image = null
static var _cache: Dictionary = {}


static func is_potion_label(label: String) -> bool:
	var s := label.to_lower()
	return "药水" in label or "月光酒" in label or "potion" in s or "moonshine" in s


static func _from_ansi(idx: int) -> Dictionary:
	if idx < 0:
		return {}
	match idx & 15:
		0, 8:
			return {"key": "ansi_dark", "col": Color("2a3040"), "accent": Color("8b98b0"), "dark": true, "clear": false}
		1:
			return {"key": "ansi_blue", "col": Color("2b66e8"), "accent": Color("76aaff"), "dark": false, "clear": false}
		2:
			return {"key": "ansi_green", "col": Color("28b848"), "accent": Color("76e88e"), "dark": false, "clear": false}
		3:
			return {"key": "ansi_cyan", "col": Color("1cc8d8"), "accent": Color("74eef8"), "dark": false, "clear": false}
		4:
			return {"key": "ansi_red", "col": Color("e0282e"), "accent": Color("ff7678"), "dark": false, "clear": false}
		5:
			return {"key": "ansi_purple", "col": Color("9a3ce0"), "accent": Color("cf8eff"), "dark": false, "clear": false}
		6:
			return {"key": "ansi_brown", "col": Color("b86a28"), "accent": Color("e6a66c"), "dark": false, "clear": false}
		7:
			return {"key": "ansi_silver", "col": Color("c4d0de"), "accent": Color("e0e8f2"), "dark": false, "clear": true}
		9:
			return {"key": "ansi_lblue", "col": Color("4c8eff"), "accent": Color("94c0ff"), "dark": false, "clear": false}
		10:
			return {"key": "ansi_lgreen", "col": Color("46e870"), "accent": Color("96f8b0"), "dark": false, "clear": false}
		11:
			return {"key": "ansi_lcyan", "col": Color("4ceeff"), "accent": Color("9cf6ff"), "dark": false, "clear": false}
		12:
			return {"key": "ansi_lred", "col": Color("ff584c"), "accent": Color("ff9c94"), "dark": false, "clear": false}
		13:
			return {"key": "ansi_pink", "col": Color("ff66cc"), "accent": Color("ffa8e2"), "dark": false, "clear": false}
		14:
			return {"key": "ansi_yellow", "col": Color("ffe038"), "accent": Color("fff08c"), "dark": false, "clear": false}
		_:
			return {"key": "ansi_white", "col": Color("eef4fa"), "accent": Color("ffffff"), "dark": false, "clear": true}


static func color_for(label: String, ansi_col: int = -1) -> Dictionary:
	var s := label.to_lower()
	for entry: Array in UNID_COLOURS:
		for kw: String in entry[1]:
			if kw in s or kw in label:
				return {
					"key": entry[0],
					"col": Color(entry[2]),
					"accent": Color(entry[3]),
					"dark": bool(entry[4]),
					"clear": bool(entry[5]),
				}
	for entry: Array in ID_COLOURS:
		for kw: String in entry[1]:
			if kw in s or kw in label:
				return {
					"key": entry[0],
					"col": Color(entry[2]),
					"accent": Color(entry[3]),
					"dark": bool(entry[4]),
					"clear": bool(entry[5]),
				}
	# Fallback: only trust ansi_col when it is not default menu lightgrey (7).
	if ansi_col >= 0 and (ansi_col & 15) != 7:
		return _from_ansi(ansi_col)
	return {"key": "default_red", "col": Color("e02a30"), "accent": Color("ff9e8e"), "dark": false, "clear": false}


static func accent_for(label: String, fallback: Color = Art.GOLD, ansi_col: int = -1) -> Color:
	if not is_potion_label(label):
		return fallback
	var spec := color_for(label, ansi_col)
	return spec.get("accent", fallback)


static func _ensure_base() -> Image:
	if _base_img != null:
		return _base_img
	var full := Armour.get_image()
	if full == null:
		return null
	if full.is_compressed():
		full.decompress()
	full.convert(Image.FORMAT_RGBA8)
	var tw := int(full.get_width() / 4)
	var th := int(full.get_height() / 4)
	# Tile 30 -> id % 16 = 14 -> col 2, row 3, inset by 5 px like Gear.icon
	var pad := 5
	var src := Rect2i(2 * tw + pad, 3 * th + pad, tw - pad * 2, th - pad * 2)
	var crop := full.get_region(src)
	crop.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	_base_img = crop
	return _base_img


static func texture_for(spec: Dictionary) -> Texture2D:
	var key := str(spec.get("key", "default_red"))
	if _cache.has(key):
		return _cache[key]
	var base := _ensure_base()
	if base == null:
		return null
	if key == "default_red":
		var tex0 := ImageTexture.create_from_image(base)
		_cache[key] = tex0
		return tex0

	var target: Color = spec.get("col", Color("e02a30"))
	var is_dark: bool = bool(spec.get("dark", false))
	var is_clear: bool = bool(spec.get("clear", false))
	var out := base.duplicate() as Image
	var w := out.get_width()
	var h := out.get_height()
	var inv_h := 1.0 / float(h)
	var hi_tint := target.lerp(Color.WHITE, 0.66)

	for y in range(int(h * 0.41), h):
		var ny := float(y) * inv_h
		var vy := clampf((ny - 0.42) / 0.06, 0.0, 1.0)
		if vy <= 0.001:
			continue
		for x in range(int(w * 0.14), int(w * 0.86)):
			var px := out.get_pixel(x, y)
			var red_excess := px.r - maxf(px.g, px.b)
			if red_excess <= 0.03:
				continue
			var chroma_mask := clampf((red_excess - 0.03) / 0.14, 0.0, 1.0)
			var mask := vy * chroma_mask
			var lum := clampf(px.r * 0.78 + px.g * 0.16 + px.b * 0.06, 0.0, 1.0)
			var sparkle := clampf((minf(px.g, px.b) - 0.10) / 0.65, 0.0, 1.0)
			var nr: float
			var ng: float
			var nb: float
			if is_dark:
				var gain := 0.24 + lum * 0.92
				var sheen := sparkle * 0.52
				var rim := target.lightened(0.45)
				nr = target.r * gain + rim.r * sheen
				ng = target.g * gain + rim.g * sheen
				nb = target.b * gain + rim.b * sheen
			elif is_clear:
				var gain := 0.30 + lum * 0.80
				var sheen := sparkle * 0.60
				nr = target.r * gain + sheen
				ng = target.g * gain + sheen
				nb = target.b * gain + sheen
			else:
				var val := pow(lum, 0.88) * 1.18
				var sheen := sparkle * 0.72
				nr = target.r * val + hi_tint.r * sheen
				ng = target.g * val + hi_tint.g * sheen
				nb = target.b * val + hi_tint.b * sheen
			var cr := lerpf(px.r, clampf(nr, 0.0, 1.0), mask)
			var cg := lerpf(px.g, clampf(ng, 0.0, 1.0), mask)
			var cb := lerpf(px.b, clampf(nb, 0.0, 1.0), mask)
			out.set_pixel(x, y, Color(cr, cg, cb, px.a))

	var tex := ImageTexture.create_from_image(out)
	_cache[key] = tex
	return tex


static func paint_icon(o: CanvasItem, label: String, r: Rect2, tint: Color = Art.GOLD, ansi_col: int = -1, force: bool = false) -> bool:
	if not force and not is_potion_label(label):
		return false
	var spec := color_for(label, ansi_col)
	var tex := texture_for(spec)
	if tex == null:
		return false
	var frame_col: Color = spec.get("accent", tint)
	Frame._metal(o, r.grow(2.0), 6.0, Color(frame_col, 0.92), Color(frame_col, 0.40))
	Frame._metal(o, r, 5.0, Art.NIGHT, Art.INK)
	o.draw_texture_rect(tex, r.grow(-2.0), false)
	return true
