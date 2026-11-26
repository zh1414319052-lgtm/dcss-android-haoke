import glob, os, sys
from pathlib import Path
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.subset import Subsetter, Options

src_root = Path(r"D:\浩科软件优化\地牢爬行石汤_Dungeon Crawl Stone Soup\源码\crawl-ref\source")
out_font = src_root / "contrib" / "fonts" / "NotoSansSC-Subset.ttf"
vf_path = Path(r"C:\Windows\Fonts\NotoSansSC-VF.ttf")

chars = set()
# 1. All chars from game's Chinese database & descriptions & Android zh resources
for pattern in [
    str(src_root / "dat" / "descript" / "zh" / "*.txt"),
    str(src_root / "dat" / "database" / "zh" / "*.txt"),
]:
    for p in glob.glob(pattern):
        txt = Path(p).read_text(encoding="utf-8", errors="ignore")
        chars.update(txt)

# 2. Add full GB2312 level-1 & level-2 common simplified Chinese (6763 hanzi) + common CJK punctuation
for b1 in range(0xB0, 0xF8):
    for b2 in range(0xA1, 0xFF):
        try:
            ch = bytes([b1, b2]).decode("gb2312")
            chars.add(ch)
        except Exception:
            pass

# 3. Add ASCII + common CJK punctuation + fullwidth forms
for cp in range(0x20, 0x7F):
    chars.add(chr(cp))
for cp in range(0x3000, 0x303F):
    chars.add(chr(cp))
for cp in range(0xFF00, 0xFF60):
    chars.add(chr(cp))
for ch in "—…·‘’“”•※★☆○●◎◇◆□■△▲→←↑↓↔×÷±≠≤≥∞":
    chars.add(ch)

# Filter to printable unicode
unicodes = sorted(ord(c) for c in chars if ord(c) >= 0x20)
print(f"Target unique codepoints: {len(unicodes)}")

font = TTFont(str(vf_path))
# Instantiate Regular weight (wght=400) so FreeType renders crisp static outlines
static_font = instantiateVariableFont(font, {"wght": 400}, inplace=True)

opts = Options()
opts.layout_features = ["kern"]
opts.hinting = False
opts.desubroutinize = True
subsetter = Subsetter(options=opts)
subsetter.populate(unicodes=unicodes)
subsetter.subset(static_font)

out_font.parent.mkdir(parents=True, exist_ok=True)
static_font.save(str(out_font))
print(f"Saved: {out_font} ({out_font.stat().st_size:,} bytes)")