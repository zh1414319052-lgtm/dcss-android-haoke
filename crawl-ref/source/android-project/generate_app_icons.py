#!/usr/bin/env python3
"""
Generate Android launcher icons (legacy mipmap, round mipmap, adaptive v26
foreground/background, and 512x512 drawable/icon.png) from the archived
1024x1024 dark-fantasy master icon artwork.
"""
from __future__ import annotations

import shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

SCRIPT_DIR = Path(__file__).resolve().parent
HD_SOURCES = SCRIPT_DIR / "hd_art_sources"
MASTER_PNG = HD_SOURCES / "app_icon_haoke_1024.png"
RES_DIR = SCRIPT_DIR / "app" / "src" / "main" / "res"

LEGACY_SIZES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

ADAPTIVE_FG_SIZES = {
    "mipmap-mdpi": 108,
    "mipmap-hdpi": 162,
    "mipmap-xhdpi": 216,
    "mipmap-xxhdpi": 324,
    "mipmap-xxxhdpi": 432,
}


def make_round_icon(src: Image.Image, size: int) -> Image.Image:
    # Supersample 4x for crisp antialiased circular crop
    hi = size * 4
    resized = src.resize((hi, hi), Image.Resampling.LANCZOS).convert("RGBA")
    mask = Image.new("L", (hi, hi), 0)
    draw = ImageDraw.Draw(mask)
    draw.ellipse((0, 0, hi - 1, hi - 1), fill=255)
    resized.putalpha(mask)
    return resized.resize((size, size), Image.Resampling.LANCZOS)


def make_adaptive_foreground(src: Image.Image) -> Image.Image:
    """
    Build a 1080x1080 adaptive icon foreground canvas where the 72dp (66.7%)
    safe viewport cleanly frames the sword, wolf shield, Orb of Zot, and
    cauldron without clipping, while smoothly blending into a dark dungeon
    stone perimeter so launcher parallax / bounce animations show no seams.
    """
    canvas_size = 1080
    base = Image.new("RGBA", (canvas_size, canvas_size), (11, 15, 23, 255))

    # Softly blurred outer bleed so any parallax shift stays stone-textured
    bleed = src.resize((canvas_size, canvas_size), Image.Resampling.LANCZOS).convert("RGBA")
    bleed = bleed.filter(ImageFilter.GaussianBlur(radius=18))
    darken = Image.new("RGBA", (canvas_size, canvas_size), (8, 12, 18, 145))
    bleed = Image.alpha_composite(bleed, darken)
    base = Image.alpha_composite(base, bleed)

    # Center artwork scaled to ~78% (842px) with feathered radial blend at its outer 10%
    inner_size = 842
    art = src.resize((inner_size, inner_size), Image.Resampling.LANCZOS).convert("RGBA")
    feather = Image.new("L", (inner_size, inner_size), 0)
    draw = ImageDraw.Draw(feather)
    pad = 42
    draw.rounded_rectangle(
        (pad, pad, inner_size - pad, inner_size - pad),
        radius=120,
        fill=255,
    )
    feather = feather.filter(ImageFilter.GaussianBlur(radius=28))
    art.putalpha(feather)

    offset = (canvas_size - inner_size) // 2
    base.alpha_composite(art, (offset, offset))
    return base


def write_xml_resources() -> None:
    drawable_dir = RES_DIR / "drawable"
    drawable_dir.mkdir(parents=True, exist_ok=True)
    (drawable_dir / "ic_launcher_background.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">\n'
        '    <gradient\n'
        '        android:type="radial"\n'
        '        android:gradientRadius="65%p"\n'
        '        android:startColor="#17202C"\n'
        '        android:endColor="#0A0E15" />\n'
        '</shape>\n',
        encoding="utf-8",
    )

    anydpi_dir = RES_DIR / "mipmap-anydpi-v26"
    anydpi_dir.mkdir(parents=True, exist_ok=True)
    adaptive_xml = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@drawable/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '</adaptive-icon>\n'
    )
    (anydpi_dir / "ic_launcher.xml").write_text(adaptive_xml, encoding="utf-8")
    (anydpi_dir / "ic_launcher_round.xml").write_text(adaptive_xml, encoding="utf-8")


def generate_icons(source_override: Path | None = None) -> None:
    HD_SOURCES.mkdir(parents=True, exist_ok=True)
    if source_override is not None and source_override.exists():
        img = Image.open(source_override).convert("RGBA")
        if img.size != (1024, 1024):
            img = img.resize((1024, 1024), Image.Resampling.LANCZOS)
        img.save(MASTER_PNG, format="PNG", optimize=True)
    if not MASTER_PNG.exists():
        raise FileNotFoundError(f"Master icon not found: {MASTER_PNG}")

    master = Image.open(MASTER_PNG).convert("RGBA")
    if master.size != (1024, 1024):
        master = master.resize((1024, 1024), Image.Resampling.LANCZOS)

    # 1) Legacy 512x512 drawable/icon.png
    drawable_dir = RES_DIR / "drawable"
    drawable_dir.mkdir(parents=True, exist_ok=True)
    master.resize((512, 512), Image.Resampling.LANCZOS).save(
        drawable_dir / "icon.png", format="PNG", optimize=True
    )

    # 2) Legacy mipmap densities (square + circular)
    for bucket, size in LEGACY_SIZES.items():
        out_dir = RES_DIR / bucket
        out_dir.mkdir(parents=True, exist_ok=True)
        master.resize((size, size), Image.Resampling.LANCZOS).save(
            out_dir / "ic_launcher.png", format="PNG", optimize=True
        )
        make_round_icon(master, size).save(
            out_dir / "ic_launcher_round.png", format="PNG", optimize=True
        )

    # 3) Adaptive foreground densities (108dp canvas)
    fg_master = make_adaptive_foreground(master)
    for bucket, size in ADAPTIVE_FG_SIZES.items():
        out_dir = RES_DIR / bucket
        out_dir.mkdir(parents=True, exist_ok=True)
        fg_master.resize((size, size), Image.Resampling.LANCZOS).save(
            out_dir / "ic_launcher_foreground.png", format="PNG", optimize=True
        )

    # 4) Adaptive icon XMLs
    write_xml_resources()
    print(f"Generated all Android launcher icons from {MASTER_PNG}")


if __name__ == "__main__":
    import sys

    override = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    generate_icons(override)
