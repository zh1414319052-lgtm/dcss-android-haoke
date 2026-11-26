#!/usr/bin/env python3
"""
Upgrade DCSS Android visual assets to Route 1 HD Dark-Fantasy Hand-Painted style (v2):
  1. Slice 6 bespoke dark-fantasy UI icons + hero portrait into res/drawable-xxhdpi/
  2. Upscale all tile atlases (2x for floor/wall/feat/main/gui, 1.5x for player so every
     texture stays strictly <= 4096 px for 100% Android GLES compatibility) with crisp
     painterly enhancement.
  3. Inject 24 bespoke hand-painted dark-fantasy tiles & sprites:
       - Seamless edge-blended stone & mossy floors with organic rotation/tone variants
       - Mossy/cracked/torch brick walls, carved gothic stone walls, riveted iron bulkheads
       - Closed & open wooden dungeon doors, iron-grated trapdoors, up/down stairs,
         glowing turquoise fountains, rune stone altars, gothic stone columns
       - Gleaming gold coin & gem piles (main.png)
       - Armored warrior hero & 7 iconic early-dungeon hand-painted monsters (player.png)
"""
import re
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

ANDROID_DIR = Path(__file__).resolve().parent
SOURCE_DIR = ANDROID_DIR.parent
RLTILES_DIR = SOURCE_DIR / "rltiles"
DAT_TILES_DIR = SOURCE_DIR / "dat" / "tiles"
ASSETS_TILES_DIR = ANDROID_DIR / "app" / "src" / "main" / "assets" / "dat" / "tiles"
DRAWABLE_DIR = ANDROID_DIR / "app" / "src" / "main" / "res" / "drawable-xxhdpi"
ART_DIR = ANDROID_DIR / "hd_art_sources"


def remove_black_bg(im: Image.Image, soft_low: int = 12, soft_high: int = 38,
                    pad: int = 6, bottom_align: bool = False) -> Image.Image:
    """Flood-fill outer pitch-black background into crisp transparent alpha without eating dark outlines."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    visited = [[False] * w for _ in range(h)]
    stack = []
    for x in range(w):
        stack.append((x, 0))
        stack.append((x, h - 1))
    for y in range(h):
        stack.append((0, y))
        stack.append((w - 1, y))

    while stack:
        x, y = stack.pop()
        if x < 0 or x >= w or y < 0 or y >= h or visited[y][x]:
            continue
        r, g, b, a = pix[x, y]
        lum = max(r, g, b)
        if lum <= soft_high:
            visited[y][x] = True
            if lum <= soft_low:
                pix[x, y] = (0, 0, 0, 0)
            else:
                new_a = int(255 * (lum - soft_low) / (soft_high - soft_low))
                pix[x, y] = (r, g, b, min(a, new_a))
            if lum <= soft_high - 4:
                stack.append((x + 1, y))
                stack.append((x - 1, y))
                stack.append((x, y + 1))
                stack.append((x, y - 1))

    # Slightly feather alpha edge by 0.6px to remove black fringe on dark sprites
    r_ch, g_ch, b_ch, a_ch = rgba.split()
    a_soft = a_ch.filter(ImageFilter.GaussianBlur(0.55))
    a_ch = ImageChops.darker(a_ch, a_soft)
    rgba = Image.merge("RGBA", (r_ch, g_ch, b_ch, a_ch))

    bbox = rgba.getbbox()
    if bbox:
        x0 = max(0, bbox[0] - pad)
        y0 = max(0, bbox[1] - pad)
        x1 = min(w, bbox[2] + pad)
        y1 = min(h, bbox[3] + pad)
        cropped = rgba.crop((x0, y0, x1, y1))
        side = max(cropped.size)
        square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        ox = (side - cropped.width) // 2
        oy = (side - cropped.height) if bottom_align else (side - cropped.height) // 2
        square.paste(cropped, (ox, oy))
        return square
    return rgba


def remove_white_bg(im: Image.Image, white_low: int = 224, white_high: int = 246,
                    pad: int = 4, bottom_align: bool = True) -> Image.Image:
    """Flood-fill outer pure-white background into crisp alpha and defringe white halos on dark outlines."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    visited = [[False] * w for _ in range(h)]
    stack = []
    for x in range(w):
        stack.append((x, 0))
        stack.append((x, h - 1))
    for y in range(h):
        stack.append((0, y))
        stack.append((w - 1, y))

    while stack:
        x, y = stack.pop()
        if x < 0 or x >= w or y < 0 or y >= h or visited[y][x]:
            continue
        r, g, b, a = pix[x, y]
        mn = min(r, g, b)
        sat = max(r, g, b) - mn
        if mn >= white_low and sat <= 28:
            visited[y][x] = True
            if mn >= white_high:
                pix[x, y] = (0, 0, 0, 0)
            else:
                # Defringe bright semi-transparent edge pixels toward dark outline
                new_a = int(255 * (white_high - mn) / max(1, (white_high - white_low)))
                pix[x, y] = (int(r * 0.45), int(g * 0.45), int(b * 0.45), min(a, new_a))
            if mn >= white_low + 4:
                stack.append((x + 1, y))
                stack.append((x - 1, y))
                stack.append((x, y + 1))
                stack.append((x, y - 1))

    # Slightly erode & smooth alpha by 0.6px to completely eliminate any white halo on dark dungeon floors
    r_ch, g_ch, b_ch, a_ch = rgba.split()
    a_eroded = a_ch.filter(ImageFilter.MinFilter(3))
    a_blend = Image.blend(a_ch, a_eroded, 0.55)
    a_ch = ImageChops.darker(a_ch, a_blend.filter(ImageFilter.GaussianBlur(0.45)))
    rgba = Image.merge("RGBA", (r_ch, g_ch, b_ch, a_ch))

    bbox = rgba.getbbox()
    if bbox:
        x0 = max(0, bbox[0] - pad)
        y0 = max(0, bbox[1] - pad)
        x1 = min(w, bbox[2] + pad)
        y1 = min(h, bbox[3] + pad)
        cropped = rgba.crop((x0, y0, x1, y1))
        side = max(cropped.size)
        square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
        ox = (side - cropped.width) // 2
        oy = (side - cropped.height) if bottom_align else (side - cropped.height) // 2
        square.paste(cropped, (ox, oy))
        return square
    return rgba


def slice_wave1_black_creatures(sheet_path: Path) -> list:
    """Slice 8 monsters cleanly from pure-black 4x2 sheet using connected-component clustering
    so overhanging weapons (like the orc battleaxe) stay with their owner and never bleed into neighbors."""
    im = Image.open(sheet_path).convert("RGBA")
    w, h = im.size
    sw, sh = w // 4, h // 4
    small = im.convert("RGB").resize((sw, sh), Image.BILINEAR)
    spix = small.load()
    vis = [[False] * sw for _ in range(sh)]
    # Connected components of non-black pixels
    comps = []
    for y in range(sh):
        for x in range(sw):
            r, g, b = spix[x, y]
            if vis[y][x] or max(r, g, b) <= 22:
                continue
            q = [(x, y)]
            vis[y][x] = True
            pixels = []
            x0 = x1 = x
            y0 = y1 = y
            while q:
                cx, cy = q.pop()
                pixels.append((cx, cy))
                if cx < x0: x0 = cx
                if cx > x1: x1 = cx
                if cy < y0: y0 = cy
                if cy > y1: y1 = cy
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < sw and 0 <= ny < sh and not vis[ny][nx]:
                        nr, ng, nb = spix[nx, ny]
                        if max(nr, ng, nb) > 22:
                            vis[ny][nx] = True
                            q.append((nx, ny))
            if len(pixels) >= 50:
                # Centroid determines which of the 4x2 grid slots owns this component
                avg_x = sum(p[0] for p in pixels) / float(len(pixels))
                avg_y = sum(p[1] for p in pixels) / float(len(pixels))
                row = 0 if avg_y < sh * 0.50 else 1
                col = min(3, max(0, int(avg_x / (sw / 4.0))))
                comps.append((row, col, len(pixels), x0 * 4, y0 * 4, min(w, (x1 + 1) * 4), min(h, (y1 + 1) * 4), pixels))

    # Build per-slot masks so neighboring overhanging parts (like orc axe inside snake cell) are masked out!
    result = []
    pad = 8
    for r in range(2):
        for c in range(4):
            own = [cp for cp in comps if cp[0] == r and cp[1] == c]
            if not own:
                cell_im = _crop_grid_cell(im, 4, 2, c, r, 6, 6, False)
                result.append(remove_black_bg(cell_im, soft_low=5, soft_high=18, pad=4, bottom_align=True))
                continue
            bx0 = max(0, min(cp[3] for cp in own) - pad)
            by0 = max(0, min(cp[4] for cp in own) - pad)
            bx1 = min(w, max(cp[5] for cp in own) + pad)
            by1 = min(h, max(cp[6] for cp in own) + pad)
            # Create an exact ownership mask at 1/4 res dilated slightly, then upscaled to crop size
            smask = Image.new("L", (sw, sh), 0)
            mpix = smask.load()
            for cp in own:
                for px, py in cp[7]:
                    mpix[px, py] = 255
            smask = smask.filter(ImageFilter.MaxFilter(5))
            full_mask = smask.resize((w, h), Image.BILINEAR)
            crop = im.crop((bx0, by0, bx1, by1)).copy()
            cmask = full_mask.crop((bx0, by0, bx1, by1))
            # Zero out pixels outside this character's dilated component mask so neighbor fragments vanish
            black_bg = Image.new("RGBA", crop.size, (0, 0, 0, 255))
            isolated = Image.composite(crop, black_bg, cmask)
            result.append(remove_black_bg(isolated, soft_low=5, soft_high=18, pad=4, bottom_align=True))
    return result


def slice_wave2_white_creatures(sheet_path: Path) -> list:
    """Slice 8 monsters cleanly from pure-white 4x2 sheet using connected-component clustering so wide wings never clip."""
    im = Image.open(sheet_path).convert("RGBA")
    w, h = im.size
    # Clean full sheet white background first
    cleaned = remove_white_bg(im, white_low=222, white_high=245, pad=0, bottom_align=False)
    # Use the original full canvas dimensions for accurate 4x2 cluster assignment
    full = im.convert("RGBA")
    pix = full.load()
    visited = [[False] * w for _ in range(h)]
    # Downsample mask 4x for ultra-fast connected-component labeling
    sw, sh = w // 4, h // 4
    small = im.convert("L").resize((sw, sh), Image.BILINEAR)
    spix = small.load()
    vis = [[False] * sw for _ in range(sh)]
    boxes = []
    for y in range(sh):
        for x in range(sw):
            if vis[y][x] or spix[x, y] >= 242:
                continue
            q = [(x, y)]
            vis[y][x] = True
            x0 = x1 = x
            y0 = y1 = y
            area = 0
            while q:
                cx, cy = q.pop()
                area += 1
                if cx < x0: x0 = cx
                if cx > x1: x1 = cx
                if cy < y0: y0 = cy
                if cy > y1: y1 = cy
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < sw and 0 <= ny < sh and not vis[ny][nx] and spix[nx, ny] < 242:
                        vis[ny][nx] = True
                        q.append((nx, ny))
            if area >= 60:
                boxes.append((x0 * 4, y0 * 4, min(w, (x1 + 1) * 4), min(h, (y1 + 1) * 4)))

    # Merge nearby droplets (e.g. slime drops beneath the jelly) into the 8 main monster clusters (4 cols x 2 rows)
    clusters = [[None] * 4 for _ in range(2)]
    for bx0, by0, bx1, by1 in boxes:
        cx = (bx0 + bx1) * 0.5
        cy = (by0 + by1) * 0.5
        row = 0 if cy < h * 0.48 else 1
        col = min(3, max(0, int(cx / (w / 4.0))))
        if clusters[row][col] is None:
            clusters[row][col] = [bx0, by0, bx1, by1]
        else:
            c = clusters[row][col]
            c[0] = min(c[0], bx0)
            c[1] = min(c[1], by0)
            c[2] = max(c[2], bx1)
            c[3] = max(c[3], by1)

    result = []
    pad = 10
    for r in range(2):
        for c in range(4):
            box = clusters[r][c]
            if box is None:
                cw, ch = w // 4, h // 2
                crop = im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            else:
                crop = im.crop((max(0, box[0] - pad), max(0, box[1] - pad),
                                min(w, box[2] + pad), min(h, box[3] + pad)))
            result.append(remove_white_bg(crop, white_low=222, white_high=245, pad=4, bottom_align=True))
    return result


def make_circular_avatar(im: Image.Image, out_size: int = 256) -> Image.Image:
    im = im.convert("RGBA")
    side = min(im.size)
    left = (im.width - side) // 2
    top = (im.height - side) // 2
    crop = im.crop((left, top, left + side, top + side)).resize((out_size, out_size), Image.LANCZOS)
    mask = Image.new("L", (out_size, out_size), 0)
    draw = ImageDraw.Draw(mask)
    draw.ellipse((4, 4, out_size - 5, out_size - 5), fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(1.2))
    out = Image.new("RGBA", (out_size, out_size), (0, 0, 0, 0))
    out.paste(crop, (0, 0), mask)
    return out


def slice_ui_icons() -> None:
    sheet_path = ART_DIR / "dcss_ui_icons_sheet.jpg"
    if not sheet_path.exists():
        raise FileNotFoundError(f"Missing UI icon sheet: {sheet_path}")
    DRAWABLE_DIR.mkdir(parents=True, exist_ok=True)
    sheet = Image.open(sheet_path).convert("RGBA")
    cw = sheet.width // 3
    ch = sheet.height // 2

    def cell(col: int, row: int, inset: int = 14) -> Image.Image:
        return sheet.crop((col * cw + inset, row * ch + inset,
                           (col + 1) * cw - inset, (row + 1) * ch - inset))

    avatar = make_circular_avatar(cell(0, 0, inset=8), 256)
    avatar.save(DRAWABLE_DIR / "hud_hero_avatar.png")

    icons = [
        ("hud_ic_sword.png", 1, 0),
        ("hud_ic_shield.png", 2, 0),
        ("hud_ic_potion.png", 0, 1),
        ("hud_ic_scroll.png", 1, 1),
        ("hud_ic_bag.png", 2, 1),
    ]
    for fname, c, r in icons:
        cleaned = remove_black_bg(cell(c, r, inset=10), soft_low=12, soft_high=36)
        cleaned = cleaned.resize((192, 192), Image.LANCZOS)
        cleaned.save(DRAWABLE_DIR / fname)
        print(f"UI_ICON_OK={fname}")
    print("UI_ICON_OK=hud_hero_avatar.png")


def parse_tiledef(name: str):
    """Parse tiledef-<name>.h & .cc -> dict[enum_name] = (sx, sy, ex, ey)."""
    h_text = (RLTILES_DIR / f"tiledef-{name}.h").read_text(encoding="utf-8", errors="ignore")
    cc_text = (RLTILES_DIR / f"tiledef-{name}.cc").read_text(encoding="utf-8", errors="ignore")

    infos = [
        tuple(int(x) for x in m)
        for m in re.findall(
            r"tile_info\(\s*(\d+),\s*(\d+),\s*(-?\d+),\s*(-?\d+),\s*(\d+),\s*(\d+),\s*(\d+),\s*(\d+)\s*\)",
            cc_text,
        )
    ]

    enums = {}
    val = 0
    in_enum = False
    for line in h_text.splitlines():
        if "enum " in line:
            in_enum = True
        if in_enum:
            m = re.match(r"\s*(TILE[A-Z]*_[A-Z0-9_]+)\s*(?:=\s*([^,\s]+))?", line)
            if m:
                k, v = m.group(1), m.group(2)
                if v is not None:
                    if v.isdigit():
                        val = int(v)
                    elif v in enums:
                        val = enums[v]
                enums[k] = val
                val += 1

    base = min(enums.values()) if enums else 0
    mapping = {}
    for k, v in enums.items():
        idx = v - base
        if 0 <= idx < len(infos):
            _, _, _, _, sx, sy, ex, ey = infos[idx]
            mapping[k] = (sx, sy, ex, ey)
    return mapping


def enhance_atlas(src_png: Path, scale: float, smooth_sprites: bool = False) -> Image.Image:
    """Upscale an RGBA tile atlas with dark-fantasy painterly clarity while preserving crisp alpha."""
    im = Image.open(src_png).convert("RGBA")
    new_w = int(round(im.width * scale))
    new_h = int(round(im.height * scale))
    if new_w > 4096 or new_h > 4096:
        raise ValueError(f"{src_png.name} scaled to {new_w}x{new_h} exceeds 4096 limit")

    rgb = im.convert("RGB").resize((new_w, new_h), Image.LANCZOS)
    alpha = im.split()[3].resize((new_w, new_h), Image.LANCZOS)

    if smooth_sprites:
        # Soften harsh 32px stair-stepping before re-sharpening edges for a painterly finish
        rgb = rgb.filter(ImageFilter.SMOOTH)
        rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.25, percent=155, threshold=2))
        rgb = ImageEnhance.Contrast(rgb).enhance(1.12)
        rgb = ImageEnhance.Color(rgb).enhance(1.12)
    else:
        rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.1, percent=135, threshold=3))
        rgb = ImageEnhance.Contrast(rgb).enhance(1.10)
        rgb = ImageEnhance.Color(rgb).enhance(1.08)

    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def make_seamless_floor(im: Image.Image) -> Image.Image:
    """Soften dark outer seam borders on a hand-painted floor tile to eliminate checkerboard grid lines."""
    rgb = im.convert("RGB")
    # Crop slightly tighter to discard any dark framing edge from the tilesheet cell
    w, h = rgb.size
    m = max(6, int(w * 0.085))
    inner = rgb.crop((m, m, w - m, h - m)).resize((w, h), Image.LANCZOS)
    # Gently lift overly dark borders toward the tile's ambient average stone tone
    avg = inner.resize((1, 1), Image.BILINEAR).getpixel((0, 0))
    fill = Image.new("RGB", (w, h), avg)
    # Border-only subtle feather mask (only 12% outer rim blended at 28% strength)
    mask = Image.new("L", (w, h), 68)
    draw = ImageDraw.Draw(mask)
    rim = max(4, int(w * 0.10))
    draw.rectangle((rim, rim, w - rim, h - rim), fill=0)
    mask = mask.filter(ImageFilter.GaussianBlur(rim * 0.65))
    blended = Image.composite(fill, inner, mask)
    return blended.convert("RGBA")


def _crop_grid_cell(sheet: Image.Image, cols: int, rows: int, col: int, row: int,
                    inset_x: int = 10, inset_y: int = 10, make_square: bool = True) -> Image.Image:
    cw = sheet.width / float(cols)
    ch = sheet.height / float(rows)
    x0 = int(round(col * cw)) + inset_x
    y0 = int(round(row * ch)) + inset_y
    x1 = int(round((col + 1) * cw)) - inset_x
    y1 = int(round((row + 1) * ch)) - inset_y
    crop = sheet.crop((x0, y0, x1, y1))
    if make_square:
        side = min(crop.size)
        lx = (crop.width - side) // 2
        ly = (crop.height - side) // 2
        crop = crop.crop((lx, ly, lx + side, ly + side))
    return crop


def slice_all_hd_art() -> dict:
    art = {}

    # 1. Core dungeon tileset (4x2)
    base_path = ART_DIR / "dungeon_tileset_4x2.jpg"
    if not base_path.exists():
        raise FileNotFoundError(f"Missing {base_path}")
    s1 = Image.open(base_path).convert("RGBA")
    art["wall_moss"] = _crop_grid_cell(s1, 4, 2, 0, 0, 12, 12)
    art["wall_crack"] = _crop_grid_cell(s1, 4, 2, 1, 0, 12, 12)
    art["wall_torch"] = _crop_grid_cell(s1, 4, 2, 2, 0, 12, 12)
    art["door_wood"] = _crop_grid_cell(s1, 4, 2, 3, 0, 12, 10)
    art["floor_stone"] = make_seamless_floor(_crop_grid_cell(s1, 4, 2, 0, 1, 14, 14))
    art["floor_moss"] = make_seamless_floor(_crop_grid_cell(s1, 4, 2, 1, 1, 14, 14))
    art["stairs_down"] = _crop_grid_cell(s1, 4, 2, 2, 1, 12, 12)
    art["stairs_up"] = _crop_grid_cell(s1, 4, 2, 3, 1, 12, 12)

    # 2. Dungeon props & extended walls (4x2)
    props_path = ART_DIR / "dungeon_props_4x2.jpg"
    if props_path.exists():
        s2 = Image.open(props_path).convert("RGBA")
        art["wall_gothic_stone"] = _crop_grid_cell(s2, 4, 2, 0, 0, 10, 10)
        art["wall_metal_iron"] = _crop_grid_cell(s2, 4, 2, 1, 0, 10, 10)
        art["door_open_wood"] = _crop_grid_cell(s2, 4, 2, 2, 0, 10, 10)
        art["hatch_down"] = _crop_grid_cell(s2, 4, 2, 3, 0, 10, 10)
        art["prop_gold"] = remove_black_bg(_crop_grid_cell(s2, 4, 2, 0, 1, 8, 8, False),
                                           soft_low=10, soft_high=32, pad=8, bottom_align=True)
        art["prop_pillar"] = remove_black_bg(_crop_grid_cell(s2, 4, 2, 1, 1, 8, 8, False),
                                             soft_low=10, soft_high=32, pad=4, bottom_align=True)
        art["prop_fountain"] = remove_black_bg(_crop_grid_cell(s2, 4, 2, 2, 1, 8, 8, False),
                                               soft_low=10, soft_high=32, pad=6, bottom_align=True)
        art["prop_altar"] = remove_black_bg(_crop_grid_cell(s2, 4, 2, 3, 1, 8, 8, False),
                                            soft_low=10, soft_high=32, pad=6, bottom_align=True)
        print("PROPS_ART_LOADED=8")

    # 3. Hero & iconic dungeon creatures (4x2, pure black bg -> connected-component crisp alpha sprites)
    creatures_path = ART_DIR / "dungeon_creatures_4x2.jpg"
    if creatures_path.exists():
        w1 = slice_wave1_black_creatures(creatures_path)
        creature_keys = [
            "hero_warrior", "mon_goblin", "mon_hobgoblin", "mon_quokka",
            "mon_orc", "mon_adder", "mon_jackal", "mon_skeleton",
        ]
        for key, sp in zip(creature_keys, w1):
            art[key] = sp
        print(f"CREATURES_ART_LOADED={len(w1)}")

    return art


def paste_hd_tile(atlas: Image.Image, rect, tile_im: Image.Image, scale: float,
                  brightness: float = 1.0, flip_x: bool = False, rot_deg: int = 0,
                  clear_dst: bool = False, fill_ratio: float = 1.0,
                  bottom_align: bool = False) -> None:
    sx, sy, ex, ey = rect
    dst_x0 = int(round(sx * scale))
    dst_y0 = int(round(sy * scale))
    dst_w = int(round((ex - sx) * scale))
    dst_h = int(round((ey - sy) * scale))
    if dst_w <= 0 or dst_h <= 0:
        return

    t = tile_im.convert("RGBA")
    if flip_x:
        t = t.transpose(Image.FLIP_LEFT_RIGHT)
    if rot_deg in (90, 180, 270):
        t = t.rotate(rot_deg, expand=False)
    if abs(brightness - 1.0) > 1e-3:
        r, g, b, a = t.split()
        rgb = ImageEnhance.Brightness(Image.merge("RGB", (r, g, b))).enhance(brightness)
        t = rgb.convert("RGBA")
        t.putalpha(a)

    if clear_dst:
        empty = Image.new("RGBA", (dst_w, dst_h), (0, 0, 0, 0))
        atlas.paste(empty, (dst_x0, dst_y0))

    if fill_ratio < 0.999:
        tw = max(4, int(round(dst_w * fill_ratio)))
        th = max(4, int(round(dst_h * fill_ratio)))
        t = t.resize((tw, th), Image.LANCZOS)
        ox = dst_x0 + (dst_w - tw) // 2
        oy = dst_y0 + (dst_h - th - max(1, dst_h // 24)) if bottom_align else dst_y0 + (dst_h - th) // 2
        atlas.paste(t, (ox, oy), t if clear_dst else None)
    else:
        t = t.resize((dst_w, dst_h), Image.LANCZOS)
        atlas.paste(t, (dst_x0, dst_y0), t if clear_dst else None)


def upgrade_atlases() -> None:
    ASSETS_TILES_DIR.mkdir(parents=True, exist_ok=True)
    art = slice_all_hd_art()

    plan = [
        ("floor.png", 2.0, False),
        ("wall.png", 2.0, False),
        ("feat.png", 2.0, False),
        ("main.png", 2.0, True),
        ("gui.png", 2.0, False),
        ("player.png", 1.5, True),
    ]

    for name, scale, smooth_sprites in plan:
        src = DAT_TILES_DIR / name
        if not src.exists():
            print(f"SKIP missing {src}")
            continue
        atlas = enhance_atlas(src, scale, smooth_sprites=smooth_sprites)

        if name == "floor.png":
            fmap = parse_tiledef("floor")
            floor_prefixes = (
                "TILE_FLOOR_NORMAL", "TILE_FLOOR_GREY_DIRT",
                "TILE_FLOOR_COBBLESTONE", "TILE_FLOOR_PEBBLE",
                "TILE_FLOOR_LIMESTONE", "TILE_FLOOR_SANDSTONE",
                "TILE_FLOOR_CRYPT", "TILE_FLOOR_ORC",
                "TILE_FLOOR_VAULT", "TILE_FLOOR_ROUGH",
            )
            floor_targets = [k for k in fmap if k.startswith(floor_prefixes)]
            rots = (0, 90, 180, 270)
            for i, k in enumerate(sorted(floor_targets)):
                base_tile = art["floor_moss"] if (i % 5 == 2) else art["floor_stone"]
                bright = 0.90 + (i % 4) * 0.038
                paste_hd_tile(
                    atlas, fmap[k], base_tile, scale,
                    brightness=bright, flip_x=(i % 2 == 1), rot_deg=rots[i % 4]
                )
            moss_count = 0
            for i, k in enumerate(sorted(fmap)):
                if k.startswith(("TILE_FLOOR_MOSS", "TILE_FLOOR_VINES")):
                    paste_hd_tile(
                        atlas, fmap[k], art["floor_moss"], scale,
                        brightness=0.92 + (i % 3) * 0.04, rot_deg=rots[i % 4]
                    )
                    moss_count += 1
            print(f"INJECTED_FLOOR_TILES={len(floor_targets) + moss_count}")

        elif name == "wall.png":
            wmap = parse_tiledef("wall")
            injected_walls = 0
            for i, k in enumerate(sorted(wmap)):
                rect = wmap[k]
                if "TORCH" in k and k.startswith(("TILE_WALL_", "TILE_DNGN_")):
                    paste_hd_tile(atlas, rect, art["wall_torch"], scale, brightness=1.02)
                    injected_walls += 1
                elif k.startswith(("TILE_DNGN_STONE_WALL", "TILE_STONE_WALL_", "TILE_DNGN_STONE_DARK")) and "wall_gothic_stone" in art:
                    # Replace legacy striped stone wall with hand-painted carved gothic stone wall!
                    mod = i % 9
                    if mod == 5:
                        tile_im = art["wall_torch"]
                    elif mod in (2, 7):
                        tile_im = art["wall_crack"]
                    else:
                        tile_im = art["wall_gothic_stone"]
                    paste_hd_tile(atlas, rect, tile_im, scale,
                                  brightness=0.93 + (i % 3) * 0.04, flip_x=(i % 2 == 1))
                    injected_walls += 1
                elif k.startswith(("TILE_DNGN_METAL", "TILE_METAL_WALL")) and "wall_metal_iron" in art:
                    paste_hd_tile(atlas, rect, art["wall_metal_iron"], scale,
                                  brightness=0.94 + (i % 3) * 0.04, flip_x=(i % 2 == 1))
                    injected_walls += 1
                elif k.startswith(("TILE_WALL_NORMAL", "TILE_WALL_BRICK_DARK",
                                   "TILE_WALL_BRICK_GRAY", "TILE_WALL_STONE_DARK",
                                   "TILE_WALL_CATACOMBS", "TILE_ROCK_WALL_")):
                    mod = i % 8
                    if mod == 4:
                        tile_im = art["wall_torch"]
                    elif mod in (1, 5):
                        tile_im = art["wall_crack"]
                    elif mod == 6 and "wall_gothic_stone" in art:
                        tile_im = art["wall_gothic_stone"]
                    else:
                        tile_im = art["wall_moss"]
                    paste_hd_tile(atlas, rect, tile_im, scale,
                                  brightness=0.93 + (i % 3) * 0.04, flip_x=(mod in (2, 5)))
                    injected_walls += 1
            print(f"INJECTED_WALL_TILES={injected_walls}")

        elif name == "feat.png":
            ftmap = parse_tiledef("feat")
            injected = 0
            for k, rect in ftmap.items():
                if k.startswith("TILE_DNGN_STONE_STAIRS_DOWN"):
                    paste_hd_tile(atlas, rect, art["stairs_down"], scale)
                    injected += 1
                elif k.startswith(("TILE_DNGN_STONE_STAIRS_UP", "TILE_DNGN_EXIT_DUNGEON")):
                    paste_hd_tile(atlas, rect, art["stairs_up"], scale)
                    injected += 1
                elif k == "TILE_DNGN_ESCAPE_HATCH_DOWN" and "hatch_down" in art:
                    paste_hd_tile(atlas, rect, art["hatch_down"], scale)
                    injected += 1
                elif k.startswith(("TILE_DNGN_CLOSED_DOOR", "TILE_DNGN_GATE_CLOSED_", "TILE_DNGN_VGATE_CLOSED_")):
                    paste_hd_tile(atlas, rect, art["door_wood"], scale)
                    injected += 1
                elif k.startswith(("TILE_DNGN_OPEN_DOOR", "TILE_DNGN_GATE_OPEN_", "TILE_DNGN_VGATE_OPEN_")) and "door_open_wood" in art:
                    paste_hd_tile(atlas, rect, art["door_open_wood"], scale)
                    injected += 1
                elif k.startswith(("TILE_DNGN_SPARKLING_FOUNTAIN", "TILE_DNGN_BLUE_FOUNTAIN", "TILE_DNGN_FOUNTAIN")) and "prop_fountain" in art:
                    paste_hd_tile(atlas, rect, art["prop_fountain"], scale, clear_dst=True, fill_ratio=0.94, bottom_align=True)
                    injected += 1
                elif k.startswith("TILE_DNGN_ALTAR_") and "prop_altar" in art:
                    paste_hd_tile(atlas, rect, art["prop_altar"], scale, clear_dst=True, fill_ratio=0.94, bottom_align=True)
                    injected += 1
                elif k.startswith(("TILE_DNGN_GRANITE_STATUE", "TILE_DEPTHS_COLUMN", "TILE_DNGN_CRUMBLED_COLUMN")) and "prop_pillar" in art:
                    paste_hd_tile(atlas, rect, art["prop_pillar"], scale, clear_dst=True, fill_ratio=0.95, bottom_align=True)
                    injected += 1
            print(f"INJECTED_FEAT_TILES={injected}")

        elif name == "main.png" and "prop_gold" in art:
            mmap = parse_tiledef("main")
            gold_count = 0
            for k, rect in mmap.items():
                if k.startswith("TILE_GOLD"):
                    # Smaller gold piles slightly smaller, larger piles fill cell richly
                    ratio = 0.78 if k in ("TILE_GOLD01", "TILE_GOLD02", "TILE_GOLD03", "TILE_GOLD04") else 0.94
                    paste_hd_tile(atlas, rect, art["prop_gold"], scale, clear_dst=True, fill_ratio=ratio, bottom_align=True)
                    gold_count += 1
            print(f"INJECTED_MAIN_GOLD={gold_count}")

        elif name == "player.png" and "hero_warrior" in art:
            pmap = parse_tiledef("player")
            creature_map = [
                # Dedicated HD Hero slot (used by tiledgnbuf.cc pack_player on Android)
                (("TILEP_BASE_HUMAN",), "hero_warrior", 1.00, 0.98),
                # Iconic early-dungeon monsters
                (("TILEP_MONS_GOBLIN", "TILEP_MONS_GOBLIN_RIDER", "TILEP_MONS_GOBLIN_RIDER_GOOD_SPEAR",
                  "TILEP_MONS_GOBLIN_RIDER_SPEARLESS"), "mon_goblin", 1.00, 0.94),
                (("TILEP_MONS_HOBGOBLIN",), "mon_hobgoblin", 1.00, 0.96),
                (("TILEP_MONS_QUOKKA",), "mon_quokka", 1.00, 0.90),
                (("TILEP_MONS_ORC",), "mon_orc", 0.95, 0.95),
                (("TILEP_MONS_ORC_WARRIOR", "TILEP_MONS_ORC_KNIGHT", "TILEP_MONS_ORC_WARLORD"),
                 "mon_orc", 1.08, 0.98),
                (("TILEP_MONS_ADDER",), "mon_adder", 1.00, 0.92),
                (("TILEP_MONS_BALL_PYTHON",), "mon_adder", 0.88, 0.94),
                (("TILEP_MONS_JACKAL", "TILEP_MONS_HOUND"), "mon_jackal", 1.00, 0.94),
                (("TILEP_MONS_DRAUGR_MEDIUM", "TILEP_MONS_DRAUGR_SMALL", "TILEP_MONS_DRAUGR_LARGE",
                  "TILEP_MONS_WIGHT"), "mon_skeleton", 1.00, 0.96),
            ]
            injected_p = 0
            for keys, art_key, bright, ratio in creature_map:
                if art_key not in art:
                    continue
                for k in keys:
                    if k in pmap:
                        paste_hd_tile(
                            atlas, pmap[k], art[art_key], scale,
                            brightness=bright, clear_dst=True,
                            fill_ratio=ratio, bottom_align=True
                        )
                        injected_p += 1
            print(f"INJECTED_PLAYER_SPRITES={injected_p}")

        dst = ASSETS_TILES_DIR / name
        atlas.save(dst, optimize=True)
        print(f"ATLAS_HD_OK={name} -> {atlas.size[0]}x{atlas.size[1]} ({dst.stat().st_size} bytes)")


    # Also export native 256x256/cell crisp RGBA sprite & terrain sheets for the 2.5D Isometric OpenGL renderer!
    # 1. 4x4 = 16 creatures (1024x1024, 256x256/cell): Wave 1 (rows 0-1) + Wave 2 (rows 2-3)
    if "hero_warrior" in art:
        csheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
        c_order = [
            ("hero_warrior", 0, 0), ("mon_goblin", 1, 0), ("mon_hobgoblin", 2, 0), ("mon_quokka", 3, 0),
            ("mon_orc", 0, 1), ("mon_adder", 1, 1), ("mon_jackal", 2, 1), ("mon_skeleton", 3, 1),
        ]
        for key, col, row in c_order:
            im = art[key].convert("RGBA").resize((244, 244), Image.LANCZOS)
            csheet.paste(im, (col * 256 + 6, row * 256 + 8), im)

        wave2_path = ART_DIR / "dungeon_creatures_wave2_4x2.jpg"
        if wave2_path.exists():
            w2 = slice_wave2_white_creatures(wave2_path)
            # Row 2: rat, frilled_lizard, bat, kobold; Row 3: jelly, zombie, python, imp
            for idx, im in enumerate(w2):
                col = idx % 4
                row = 2 + idx // 4
                im = im.convert("RGBA").resize((242, 242), Image.LANCZOS)
                csheet.paste(im, (col * 256 + 7, row * 256 + 10), im)
            print(f"WAVE2_CREATURES_SLICED={len(w2)}")

        out_c = ASSETS_TILES_DIR / "iso_creatures_hd.png"
        csheet.save(out_c, optimize=True)
        print(f"ISO_SHEET_OK={out_c.name} -> {csheet.size} ({out_c.stat().st_size} bytes)")

    # 2. 4x1 = 4 props (1024x256, 256x256/cell): gold, pillar, fountain, altar
    if "prop_gold" in art:
        psheet = Image.new("RGBA", (1024, 256), (0, 0, 0, 0))
        p_order = [
            ("prop_gold", 0), ("prop_pillar", 1), ("prop_fountain", 2), ("prop_altar", 3),
        ]
        for key, col in p_order:
            im = art[key].convert("RGBA").resize((244, 244), Image.LANCZOS)
            psheet.paste(im, (col * 256 + 6, 8), im)
        out_p = ASSETS_TILES_DIR / "iso_props_hd.png"
        psheet.save(out_p, optimize=True)
        print(f"ISO_SHEET_OK={out_p.name} -> {psheet.size} ({out_p.stat().st_size} bytes)")

    # 3. 4x4 = 16 ultra-crisp 256x256 2.5D architectural terrain textures (1024x1024)
    #    16x sharper than stretching legacy 64x64 floor.png / wall.png tiles onto 3D walls!
    terrain_v2_path = ART_DIR / "iso_terrain_v2_4x4.jpg"
    if terrain_v2_path.exists():
        tsrc = Image.open(terrain_v2_path).convert("RGBA")
        tsheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 255))
        for r in range(4):
            for c in range(4):
                cell = _crop_grid_cell(tsrc, 4, 4, c, r, inset_x=4, inset_y=4, make_square=True)
                if r == 0:
                    # Gently soften outer seam on floor tiles so flagstones tile organically
                    cell = make_seamless_floor(cell)
                cell = cell.resize((256, 256), Image.LANCZOS)
                tsheet.paste(cell, (c * 256, r * 256))
        out_t = ASSETS_TILES_DIR / "iso_terrain_hd.png"
        tsheet.save(out_t, optimize=True)
        print(f"ISO_SHEET_OK={out_t.name} -> {tsheet.size} ({out_t.stat().st_size} bytes)")


def main() -> None:
    slice_ui_icons()
    upgrade_atlases()


if __name__ == "__main__":
    main()
