#!/usr/bin/env python3
"""
Prepare Dungeon Crawl Stone Soup Android build artifacts on Windows without WSL.
Generates all upstream headers/data/rltiles, compiles rltiles/tool/tilegen.exe via MSVC,
populates android-project/app/src/main/assets, creates NTFS junctions for jni/ symlinks,
and writes .android-cflags, .android-cxxflags, local.properties, and app/build.gradle.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
from pathlib import Path

ANDROID_VERSION_CODE = 58
CRAWL_VERSION_NAME = "0.34.1-Haoke.1"

PERL_EXE = Path(r"C:\Program Files\Git\usr\bin\perl.exe")
PYTHON_EXE = Path(sys.executable)
VCVARS64 = Path(r"C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat")
ANDROID_SDK = Path(os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT") or (Path(os.environ["LOCALAPPDATA"]) / "Android" / "Sdk"))
NDK_DIR = ANDROID_SDK / "ndk" / "28.2.13676358"
NDK_CLANGXX = NDK_DIR / "toolchains" / "llvm" / "prebuilt" / "windows-x86_64" / "bin" / "clang++.exe"

SCRIPT_DIR = Path(__file__).resolve().parent
SOURCE_DIR = SCRIPT_DIR.parent
CRAWL_REF_DIR = SOURCE_DIR.parent
RLTILES_DIR = SOURCE_DIR / "rltiles"
ASSETS_DIR = SCRIPT_DIR / "app" / "src" / "main" / "assets"
DRAWABLE_DIR = SCRIPT_DIR / "app" / "src" / "main" / "res" / "drawable"

JNI_LINKS = {
    "SDL2": "../../contrib/sdl2",
    "SDL2_image": "../../contrib/sdl2-image",
    "SDL2_mixer": "../../contrib/sdl2-mixer",
    "freetype": "../../contrib/freetype",
    "lua": "../../contrib/lua",
    "mikmod": "SDL2_mixer/external/libmikmod-3.1.12",
    "pcre": "../../contrib/pcre",
    "smpeg": "SDL2_mixer/external/smpeg2-2.0.0",
    "sqlite": "../../contrib/sqlite",
    "webp": "SDL2_image/external/libwebp-0.3.0",
    "zlib": "../../contrib/zlib",
}

RLTILE_GROUPS = ["main", "dngn", "floor", "wall", "feat", "player", "gui", "icons"]


def run(cmd: list[str], cwd: Path | None = None, shell: bool = False) -> None:
    print("+", " ".join(str(x) for x in cmd) if isinstance(cmd, list) else cmd, flush=True)
    res = subprocess.run(cmd, cwd=str(cwd) if cwd else None, shell=shell)
    if res.returncode != 0:
        raise RuntimeError(f"Command failed with exit code {res.returncode}: {cmd}")


def ensure_jni_junctions() -> None:
    jni_dir = SCRIPT_DIR / "jni"
    # Resolve base targets first (SDL2_mixer/SDL2_image must exist before mikmod/smpeg/webp)
    for name, rel_target in JNI_LINKS.items():
        link_path = jni_dir / name
        target_path = (jni_dir / rel_target).resolve()
        if not target_path.is_dir():
            raise RuntimeError(f"Missing contrib directory for jni/{name}: {target_path}")
        if link_path.is_dir():
            continue
        if link_path.exists() or link_path.is_symlink():
            link_path.unlink()
        run(["cmd", "/c", "mklink", "/J", str(link_path), str(target_path)])


def generate_sources() -> None:
    # Ensure util/release_ver exists for shallow clones
    rel_ver = SOURCE_DIR / "util" / "release_ver"
    rel_ver.write_text(f"{CRAWL_VERSION_NAME}\n", encoding="utf-8")

    # Python generators
    run([str(PYTHON_EXE), "util/mon-gen.py", "dat/mons/", "util/mon-gen/", "mon-data.h"], cwd=SOURCE_DIR)
    run([str(PYTHON_EXE), "util/form-gen.py", "dat/forms/", "util/form-gen/", "transformation.h", "form-data.h"], cwd=SOURCE_DIR)
    run([
        str(PYTHON_EXE), "util/species-gen.py",
        "dat/species/", "util/species-gen/",
        "species-data.h", "aptitudes.h", "species-groups.h", "species-type.h"
    ], cwd=SOURCE_DIR)
    run([
        str(PYTHON_EXE), "util/job-gen.py",
        "dat/jobs/", "util/job-gen/",
        "job-data.h", "job-groups.h", "job-type.h"
    ], cwd=SOURCE_DIR)
    run([str(PYTHON_EXE), "util/status-icon-sizes-gen.py", "rltiles/icon-sizes.txt"], cwd=SOURCE_DIR)

    # Perl generators
    run([str(PERL_EXE), "util/art-data.pl"], cwd=SOURCE_DIR)
    run([str(PERL_EXE), "util/gen-mst.pl"], cwd=SOURCE_DIR)
    run([str(PERL_EXE), "util/cmd-name.pl"], cwd=SOURCE_DIR)
    run([str(PERL_EXE), "util/gen-luatags.pl"], cwd=SOURCE_DIR)
    run([str(PERL_EXE), "util/gen-mi-enum"], cwd=SOURCE_DIR)
    run([str(PERL_EXE), "util/gen_ver.pl", "build.h", "", "NUL"], cwd=SOURCE_DIR)

    # Write Android cflags / cxxflags & compflag.h
    cflags = (
        '-O2 -DUSE_TILE -DUSE_TILE_LOCAL -DUSE_SDL -DUSE_GL -DUSE_GLES -DUSE_FT -DUSE_SOUND '
        '-DCLUA_BINDINGS -DREGEX_PCRE '
        '-DPROPORTIONAL_FONT=\\"dat/tiles/DejaVuSans.ttf\\" '
        '-DMONOSPACED_FONT=\\"dat/tiles/DejaVuSansMono.ttf\\" '
        '-Wall -Wformat-security -Wundef -Wno-parentheses -Wwrite-strings '
        '-Wshadow -Wno-type-limits -Wno-uninitialized -Wno-unused-parameter'
    )
    cxxflags = f"-std=c++11 {cflags}"
    (SOURCE_DIR / ".android-cflags").write_text(cflags + "\n", encoding="utf-8")
    (SOURCE_DIR / ".android-cxxflags").write_text(cxxflags + "\n", encoding="utf-8")

    escaped_cxx = cxxflags.replace('\\"', '"').replace('"', '\\"')
    (SOURCE_DIR / "compflag.h").write_text(
        "#ifndef __included_crawl_compile_flags_h\n"
        "#define __included_crawl_compile_flags_h\n\n"
        f'#define CRAWL_CFLAGS "{escaped_cxx}"\n'
        '#define CRAWL_LDFLAGS ""\n'
        '#define CRAWL_HOST "android"\n'
        '#define CRAWL_ARCH "android"\n\n'
        "#endif\n",
        encoding="utf-8",
    )

    # config.h via NDK clang++
    if NDK_CLANGXX.exists():
        clang_posix = f"{NDK_CLANGXX.as_posix()} --target=aarch64-linux-android21"
        run([str(PYTHON_EXE), "util/configure.py", clang_posix], cwd=SOURCE_DIR)
    else:
        (SOURCE_DIR / "config.h").write_text(
            "#define CRAWL_HAVE_FDATASYNC\n"
            "#define CRAWL_HAVE_STRLCPY\n"
            "#define CRAWL_HAVE_MKSTEMP\n"
            "#define CRAWL_HAVE_USLEEP\n"
            "#define CRAWL_HAVE_SNPRINTF\n",
            encoding="utf-8",
        )


def build_and_run_tilegen() -> None:
    tilegen_exe = RLTILES_DIR / "tool" / "tilegen.exe"
    build_tmp = RLTILES_DIR / "tool" / "_msvc_obj"
    build_tmp.mkdir(parents=True, exist_ok=True)

    zlib_dir = SOURCE_DIR / "contrib" / "zlib"
    png_dir = SOURCE_DIR / "contrib" / "libpng"
    tool_dir = RLTILES_DIR / "tool"

    zlib_srcs = [
        "adler32.c", "compress.c", "crc32.c", "deflate.c", "infback.c",
        "inffast.c", "inflate.c", "inftrees.c", "trees.c", "uncompr.c", "zutil.c"
    ]
    png_srcs = [
        "png.c", "pngerror.c", "pngget.c", "pngmem.c", "pngpread.c",
        "pngread.c", "pngrio.c", "pngrtran.c", "pngrutil.c", "pngset.c",
        "pngtrans.c", "pngwio.c", "pngwrite.c", "pngwtran.c", "pngwutil.c"
    ]
    tool_srcs = [
        "tile_colour.cc", "tile.cc", "tile_page.cc", "tile_list_processor.cc", "main.cc"
    ]

    if not tilegen_exe.exists():
        bat = build_tmp / "build_tilegen.bat"
        c_files = " ".join(f'"..\\contrib\\zlib\\{f}"' for f in zlib_srcs) + " " + " ".join(f'"..\\contrib\\libpng\\{f}"' for f in png_srcs)
        cc_files = " ".join(f'"tool\\{f}"' for f in tool_srcs)
        bat_content = f"""@echo off
call "{VCVARS64}" >nul
if errorlevel 1 exit /b 1
cl /nologo /O2 /MD /c /Fotool\\_msvc_obj\\ /I..\\contrib\\zlib /I..\\contrib\\libpng /D_CRT_SECURE_NO_WARNINGS /DPNG_ARM_NEON_OPT=0 {c_files}
if errorlevel 1 exit /b 1
cl /nologo /O2 /MD /EHsc /std:c++14 /c /Fotool\\_msvc_obj\\ /I..\\contrib\\zlib /I..\\contrib\\libpng /I.. /DUSE_TILE /D_CRT_SECURE_NO_WARNINGS {cc_files}
if errorlevel 1 exit /b 1
link /nologo /OUT:tool\\tilegen.exe tool\\_msvc_obj\\*.obj
if errorlevel 1 exit /b 1
"""
        bat.write_text(bat_content, encoding="utf-8")
        run(["cmd", "/c", "tool\\_msvc_obj\\build_tilegen.bat"], cwd=RLTILES_DIR)

    # Run tilegen for all groups
    for group in RLTILE_GROUPS:
        dc_file = f"dc-{group}.txt"
        run([str(tilegen_exe), "-i", dc_file], cwd=RLTILES_DIR)
        run([str(tilegen_exe), "-c", dc_file], cwd=RLTILES_DIR)

    # Copy generated PNGs to dat/tiles/
    dat_tiles = SOURCE_DIR / "dat" / "tiles"
    dat_tiles.mkdir(parents=True, exist_ok=True)
    for group in RLTILE_GROUPS:
        png = RLTILES_DIR / f"{group}.png"
        if png.exists():
            shutil.copy2(png, dat_tiles / png.name)


def copy_tree_contents(src: Path, dst: Path) -> None:
    dst.mkdir(parents=True, exist_ok=True)
    for item in src.iterdir():
        target = dst / item.name
        if item.is_dir():
            shutil.copytree(item, target, dirs_exist_ok=True)
        else:
            shutil.copy2(item, target)


def stage_assets_and_gradle() -> None:
    if ASSETS_DIR.exists():
        shutil.rmtree(ASSETS_DIR)
    ASSETS_DIR.mkdir(parents=True, exist_ok=True)

    # dat subdirectories
    for sub in ["des", "dlua", "clua", "database", "defaults", "descript", "dist_bones", "zh"]:
        src_sub = SOURCE_DIR / "dat" / sub
        if src_sub.exists():
            copy_tree_contents(src_sub, ASSETS_DIR / "dat" / sub)

    # Autogenerated loadmaps.lua
    des_files = sorted(
        p.relative_to(SOURCE_DIR / "dat").as_posix()
        for p in (SOURCE_DIR / "dat").rglob("*.des")
    )
    loadmaps_lines = ["-- Autogenerated list of maps to load and compile:"] + [
        f"dgn.load_des_file('{rel}')" for rel in des_files
    ]
    (ASSETS_DIR / "dat" / "dlua" / "loadmaps.lua").write_text(
        "\n".join(loadmaps_lines) + "\n", encoding="utf-8"
    )

    # Generate upstream runtime help documents (required by '?' help menu)
    docs_src = CRAWL_REF_DIR / "docs"
    run(
        [
            PERL,
            str(SOURCE_DIR / "util" / "gen-apt.pl"),
            str(docs_src / "aptitudes.txt"),
            str(docs_src / "template" / "apt-tmpl.txt"),
            str(SOURCE_DIR / "species-data.h"),
            str(SOURCE_DIR / "aptitudes.h"),
        ],
        cwd=SOURCE_DIR,
    )
    run(
        [
            PERL,
            str(SOURCE_DIR / "util" / "gen-apt.pl"),
            str(docs_src / "aptitudes-wide.txt"),
            str(docs_src / "template" / "apt-tmpl-wide.txt"),
            str(SOURCE_DIR / "species-data.h"),
            str(SOURCE_DIR / "aptitudes.h"),
        ],
        cwd=SOURCE_DIR,
    )
    shutil.copy2(docs_src / "quickstart.md", docs_src / "quickstart.txt")
    with open(docs_src / "crawl_manual.rst", "rb") as fin, open(docs_src / "crawl_manual.txt", "wb") as fout:
        subprocess.run([PERL, str(SOURCE_DIR / "util" / "unrest.pl")], stdin=fin, stdout=fout, check=True, cwd=SOURCE_DIR)
    for gen_doc in ("aptitudes.txt", "aptitudes-wide.txt", "quickstart.txt", "crawl_manual.txt"):
        p = docs_src / gen_doc
        p.write_bytes(p.read_bytes().replace(b"\r\n", b"\n"))

    # docs & settings
    docs_dst = ASSETS_DIR / "docs"
    docs_dst.mkdir(parents=True, exist_ok=True)
    for ext in ("*.txt", "*.md"):
        for f in docs_src.glob(ext):
            shutil.copy2(f, docs_dst / f.name)
    for sub in ["develop", "develop/levels", "license"]:
        sub_src = docs_src / sub
        sub_dst = docs_dst / sub
        sub_dst.mkdir(parents=True, exist_ok=True)
        for f in sub_src.glob("*.txt"):
            shutil.copy2(f, sub_dst / f.name)
    credits_file = CRAWL_REF_DIR / "CREDITS.txt"
    if credits_file.exists():
        shutil.copy2(credits_file, docs_dst / "CREDITS.txt")

    copy_tree_contents(CRAWL_REF_DIR / "settings", ASSETS_DIR / "settings")

    # Tiles PNGs + Fonts (DejaVu + commercial-safe Noto Sans SC subset)
    tiles_dst = ASSETS_DIR / "dat" / "tiles"
    tiles_dst.mkdir(parents=True, exist_ok=True)
    for png in (SOURCE_DIR / "dat" / "tiles").glob("*.png"):
        shutil.copy2(png, tiles_dst / png.name)
    for font_name in ["DejaVuSans.ttf", "DejaVuSansMono.ttf", "NotoSansSC-Subset.ttf"]:
        font_src = SOURCE_DIR / "contrib" / "fonts" / font_name
        if not font_src.exists():
            raise RuntimeError(f"Required font missing: {font_src}")
        shutil.copy2(font_src, tiles_dst / font_name)

    # Launcher drawable logo & icon
    DRAWABLE_DIR.mkdir(parents=True, exist_ok=True)
    shutil.copy2(SOURCE_DIR / "dat" / "tiles" / "logo.png", DRAWABLE_DIR / "logo.png")
    icon_script = SCRIPT_DIR / "generate_app_icons.py"
    if icon_script.exists() and (SCRIPT_DIR / "hd_art_sources" / "app_icon_haoke_1024.png").exists():
        run([sys.executable, str(icon_script)], cwd=SCRIPT_DIR)
    else:
        shutil.copy2(SOURCE_DIR / "dat" / "tiles" / "stone_soup_icon-512x512.png", DRAWABLE_DIR / "icon.png")

    # app/build.gradle from app/build.gradle.in
    nproc = max(1, os.cpu_count() or 4)
    gradle_in = (SCRIPT_DIR / "app" / "build.gradle.in").read_text(encoding="utf-8")
    gradle_out = (
        gradle_in
        .replace("@ANDROID_VERSION@", str(ANDROID_VERSION_CODE))
        .replace("@CRAWL_VERSION@", CRAWL_VERSION_NAME)
        .replace("@NPROC@", str(nproc))
    )
    (SCRIPT_DIR / "app" / "build.gradle").write_text(gradle_out, encoding="utf-8")

    # local.properties
    sdk_escaped = str(ANDROID_SDK).replace("\\", "\\\\")
    (SCRIPT_DIR / "local.properties").write_text(f"sdk.dir={sdk_escaped}\n", encoding="utf-8")


def main() -> None:
    print(f"Preparing DCSS Android build ({CRAWL_VERSION_NAME}, code {ANDROID_VERSION_CODE})...")
    ensure_jni_junctions()
    generate_sources()
    build_and_run_tilegen()
    stage_assets_and_gradle()
    upgrade_script = SCRIPT_DIR / "upgrade_hd_assets.py"
    if upgrade_script.exists():
        run([sys.executable, str(upgrade_script)], cwd=SCRIPT_DIR)
    sfx_script = SCRIPT_DIR / "generate_sfx.py"
    if sfx_script.exists():
        run([sys.executable, str(sfx_script)], cwd=SCRIPT_DIR)
    print("Android build preparation complete!")


if __name__ == "__main__":
    main()
