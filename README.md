# 地牢爬行石汤 · 浩科优化版（Dungeon Crawl Stone Soup · Haoke Edition）

<!-- haoke-3d-latest:begin -->
## 最新安卓 3D 正式版（Android 3D · `0.34.1-3D.Haoke.4`）

- **软件详情与安装包下载主页**：[浩科工具站 · 地牢爬行石汤](https://www.haoke.org/software/089953175ea3b64a)
- **当前 3D 正式版**：[`0.34.1-3D.Haoke.4`](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/v0.34.1-3D.Haoke.4)（`versionCode = 64`，包名 `org.develz.crawl.haoke.slice3d`，源码位于 [`android-3d`](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/android-3d) 分支，提交 `98ff6d12ae69611f46dd63e80f020baf5a4bfb12`，Android 9+，`arm64-v8a` / `x86_64`）
- **正式安装包指纹**：`地牢爬行石汤_安卓3D正式版_0.34.1-3D.Haoke.4.apk` · `239,433,077` 字节（228.3 MB）· SHA-256 `b360f81d9ee19940f48916427ae62e399b642690f0734cd227e3097c587c7d96` · v3 签名证书 SHA-256 `1adb0f97d5e04f2c34bef6bf8b9d4b0a5407af24269438875e362ab0822b54b5`（含既有 API 28 轮换链，可覆盖升级旧 3D 正式版）
- **2026-12-26 重大更新**：全 37 分支 / 143+ 层 10 大 3D 实景圣境升级（新增铁砧战窟、寒霜镜狱、活体酸渊、佐特星穹及 ZotNexus 奇观）、8 款 Blender 5.2 专属高模标志怪物 + `MonsterRegalia` PBR 与 `BossHalo`、10 种独立攻击视觉特效、修复全角色右手持武弯曲与自建角色进图卡死、彩色 2D 药水与 1,400+ 词条汉化、手机触控弹窗替代键盘输入。完整构建指南与双语说明见 [`android-3d` 分支 README](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/v0.34.1-3D.Haoke.4) 与 [`android-3d/BUILDING.md`](https://github.com/zh1414319052-lgtm/dcss-android-haoke/blob/v0.34.1-3D.Haoke.4/android-3d/BUILDING.md)。
- **English Summary**: The latest Android 3D formal release is **`0.34.1-3D.Haoke.4`** (`versionCode = 64`, `org.develz.crawl.haoke.slice3d`, branch [`android-3d`](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/android-3d), tag [`v0.34.1-3D.Haoke.4`](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/v0.34.1-3D.Haoke.4)). Download official packages from [Haoke Tools](https://www.haoke.org/software/089953175ea3b64a). Verified on physical `PKG110` (Android 17, Adreno 750) with seamless `63 -> 64` in-place upgrade preserving saves, `529 ms` cold start, and locked `60.1 FPS`. The legacy 2.5D edition (`0.34.1-Haoke.1`) source remains preserved below on `main`.
<!-- haoke-3d-latest:end -->

本仓库为开源经典回合制 Roguelike 地牢游戏 **Dungeon Crawl Stone Soup（DCSS）** 的 **Android 浩科优化版** 对应源码，基于上游 [`crawl/crawl`](https://github.com/crawl/crawl) `stone_soup-0.34` 分支（提交 `fd259fc`）开发，遵循 **`GPL-2.0-or-later`** 开源协议。

- **软件详情与安装包下载主页**：[浩科工具站 · 地牢爬行石汤](https://www.haoke.org/software/089953175ea3b64a)
- **当前正式版本**：`0.34.1-Haoke.1`（`versionCode = 58`，包名 `org.develz.crawl.haoke`，与官方原版 `org.develz.crawl` 隔离共存）
- **支持架构**：`arm64-v8a`、`armeabi-v7a`、`x86_64`（Android 5.0+ / API 21+，目标 SDK 35）
- **正式安装包指纹**：大小 `95,939,688` 字节，APK SHA-256 `4f074640bb984aeaac1362654e81e87ef31067188d0c831ea1838537023d2560`，签名证书 SHA-256 `1adb0f97d5e04f2c34bef6bf8b9d4b0a5407af24269438875e362ab0822b54b5`
- **内置可商用中文字体**：`crawl-ref/source/contrib/fonts/NotoSansSC-Subset.ttf`（衍生自 Google Noto Sans SC，SIL Open Font License 1.1，见 `crawl-ref/docs/license/NotoSansSC-OFL.txt`）

## 核心优化内容（Android 浩科版 `0.34.1-Haoke.1`）

1. **全量简体中文汉化与双语自动切换**：覆盖 3,779 条图鉴描述（`dat/descript/zh/`）、1,715 条怪物/神明/神器台词与帮助库（`dat/database/zh/`）以及 8,039 条运行时词典与战斗模板（`dat/zh/*.tsv`）；严格按系统首选语言自动切换简体中文与英文，内置 Noto Sans SC 子集字体 0 缺字。
2. **2.5D 暗黑奇幻超清视觉与动态特效**：原生 256×256/格超清建筑砖墙、英雄与高频怪物图集，等距立体渲染与智能前墙剖切（Front-Wall Cutaway），壁灯体积火光、墙脚环境光遮蔽投影及 OpenGL ES Additive 流光剑气与法术特效。
3. **暗金精巧触控 HUD 与弹窗 0 遮挡**：8 向古铜罗盘摇杆、5 格快捷槽、拾取/探索/休息三联圆钮、全景地图与音效开关；打开任意游戏内弹窗（背包、技能、帮助、详情等）时自动隐藏战斗按钮，底边仅留极矮导航条实现 0 遮挡。
4. **11 种原创程序化地牢音效与环境音**：脚本合成免第三方版权 WAV 音效（近战挥斩、暴击、受击、格挡、施法、脚步、拾取、喝药、升级、UI 触感与无缝地牢环境音），支持右上角一键静音。
5. **全新 3A 暗黑奇幻应用图标与浩科签名版本更新通知（Android v1）**：仅在启动器前台或用户手动点击「检查浩科版更新」时向 `haoke.org` 获取 Ed25519 签名版本清单（不上传账号、存档、战局或设备标识，地牢游玩中绝不打断）。
6. **核心稳定性修复**：链接仓库自带 `libpcre.so` 修复 Android 15 中文正则闪退；修复 `?` 帮助文档缺失与 UTF-8 编辑器读写问题；已在 OnePlus Android 17 物理真机与 MuMu Android 15 模拟器实机验证运行正常。

## Haoke Edition Overview (English)

This repository publishes the corresponding **`GPL-2.0-or-later`** source code for **Dungeon Crawl Stone Soup (DCSS) Android Haoke Edition `0.34.1-Haoke.1`** (`versionCode = 58`, package `org.develz.crawl.haoke`), derived from upstream [`crawl/crawl`](https://github.com/crawl/crawl) `stone_soup-0.34` (`fd259fc`).

- **Project Page & Downloads**: [Haoke Tools – Dungeon Crawl Stone Soup](https://www.haoke.org/software/089953175ea3b64a)
- **ABIs & Platform**: `arm64-v8a`, `armeabi-v7a`, `x86_64` · Android 5.0+ (API 21–35)
- **Key Enhancements**: Full Simplified Chinese / English auto-switching with bundled Noto Sans SC subset (SIL OFL 1.1, 0 missing glyphs); 2.5D dark-fantasy HD isometric rendering with front-wall cutaway, AO shadows & additive combat VFX; compact dark-gold touch HUD with automatic zero-occlusion modal layout; 11 original procedural WAV SFX; new dark-fantasy launcher icon; Ed25519-signed foreground-only update notifications (`org.develz.crawl.haoke/stable`); PCRE regex crash fix on Android 15+.
- **Verification**: 33/33 release JUnit tests pass (`DCSSLauncherTest`, `LocaleHelperTest`, `HaokeUpdateTest`), `:app:lintVitalRelease` passes, `apksigner` v1+v2 signature verified, and runtime verified on physical OnePlus Android 17 hardware and MuMu Android 15 emulator.

### Build From Source (Windows / Linux)

1. Run `python crawl-ref/source/android-project/prepare_android_windows.py` on Windows (generates upstream headers, help docs, tiles, HD assets, launcher icons, and original WAV SFX).
2. With JDK 21, Android NDK `28.2.13676358`, and POSIX `cat`/`find` in `PATH`, run Gradle `:app:testReleaseUnitTest :app:assembleRelease` inside `crawl-ref/source/android-project` (supply your own signing keystore via `HAOKE_RELEASE_STORE_FILE`, `HAOKE_RELEASE_KEY_ALIAS`, `HAOKE_RELEASE_STORE_PASS`, `HAOKE_RELEASE_KEY_PASS`).

---

[![Build Status](https://github.com/crawl/crawl/workflows/Build/badge.svg)](https://github.com/crawl/crawl/actions/)

# Dungeon Crawl Stone Soup

Dungeon Crawl Stone Soup is a game of dungeon exploration, combat and magic, involving characters of diverse skills, worshipping deities of great power and caprice. To win, you'll need to be a master of tactics and strategy, and prevail against overwhelming odds.

## Contents

1. [How to Play](#how-to-play)
3. [Community](#community)
5. [How you can help](#how-you-can-help)
4. [License and history information](#license-and-history-information)

## How to Play

For information on how to install the game, please visit [the installation documentation](crawl-ref/INSTALL.md).

If you'd like to dive in immediately, we suggest one of:

* Start a game and pick a tutorial (select tutorial in the game menu),
* Read [quickstart.md](crawl-ref/docs/quickstart.md) (in the [docs/](crawl-ref/docs/) directory), or
* For the studious, [read Crawl's full manual](crawl-ref/docs/crawl_manual.rst).

There is also an ingame list of frequently asked questions which you can access by typing
`?Q`.

#### Internet Play

You can play Crawl online, competing with other players or watching them. Click "Play Online Now!" on [the Crawl homepage](https://crawl.develz.org/) to find your closest server. You can play in your browser or over SSH.

#### Offline Play

Both classical ASCII and tiles (GUI) versions of Crawl are available to [download for Linux, Windows and OS X](https://crawl.develz.org/download.htm).

## Community

* Our official homepage: [crawl.develz.org](https://crawl.develz.org/)
  * Online webtiles play
  * Offline downloads
  * Our community forum: [tavern.dcss.io](https://tavern.dcss.io/)
* [/r/roguelikes Discord](https://discord.gg/S5F2H32)
* The [/r/dcss subreddit](https://www.reddit.com/r/dcss/)
* IRC: #crawl on Libera (or #crawl-dev to chat development)

## How you can help

If you like the game and you want to help make it better, there are a number
of ways to do so. For a detailed guide to the crawl workflow, look at
the [contributor's guide](crawl-ref/docs/develop/contribution-process.md).

### Reporting bugs

At any time, there will be bugs -- finding and reporting them is a great help.
Many of the online servers host the regularly updated development version. Bugs
should be reported to [our github issue
tracker](https://github.com/crawl/crawl/issues). Thoughtful ideas on how to
improve interface or gameplay are welcome, but it's often best to
[discuss](#community) changes before opening an issue or pull request.

### Map making
Crawl creates levels by combining many hand-made (but often randomised) maps,
known as *vaults*. Making them is fun and easy. It's best to start with simple
entry vaults: see [simple.des](crawl-ref/source/dat/des/arrival/simple.des) for
examples. You can also read [the level-design manual](crawl-ref/docs/develop/levels/introduction.txt) for more help.

If you're ambitious, you can create new vaults for anywhere in the game. If
you've made some vaults, you can test them on your own system (no compiling
needed) and submit them via a github pull request. See the [contributor's guide](crawl-ref/docs/develop/contribution-process.md) for details.

### Monster Speech & Item Descriptions
Monster speech provides a lot of flavour. Just like vaults, varied speech depends
upon a large set of entries. Speech syntax is effective but unusual, so you may want to read [the formatting guide](crawl-ref/docs/develop/monster_speech.txt).

Current item descriptions can be read in-game with `?/` or out-of-game
them in [dat/descript/](crawl-ref/source/dat/descript/). The following conventions should be more or less obeyed:
* Descriptions ought to contain flavour text, ideally pointing out major weaknesses/strengths.
* No numbers, please.
* Citations are okay, but try to stay away from the most generic ones.

### Tiles
We're always open to improvements to existing tiles or variants of often-used
tiles (eg floor tiles). If you want to give this a shot, please [contact us](#community). In case you drew some tiles of your own, you can simply share
them with a developer or submit them via a github pull request. See the
[contributor's guide](crawl-ref/docs/develop/contribution-process.md) for
details.

### Patches
For developers (both existing & aspiring!), you can download/fork the source code and write patches. Bug fixes as well as new features are very much welcome.

For large changes, it's always a good idea to [talk with the dev team](#community) first, to see if any plans already exist and if your suggestion is likely to be accepted.

Please be sure to read [docs/develop/coding_conventions.md](crawl-ref/docs/develop/coding_conventions.md) too.

## License and history information

Crawl is licensed as GPLv2+. See [LICENSE](LICENSE) for the full text.

Crawl is a descendant of Linley's Dungeon Crawl. The final alpha of Linley's Dungeon Crawl (v4.1) was released by Brent Ross in 2005. Since 2006, the Dungeon Crawl Stone Soup team has continued development. [CREDITS.txt](crawl-ref/CREDITS.txt) contains a full list of contributors.

Crawl uses the following open source packages; thanks to their developers:

* The Lua scripting language, for in-game functionality and user macros ([license](crawl-ref/docs/license/lualicense.txt)).
* The PCRE library, for regular expressions ([license](crawl-ref/docs/license/pcre_license.txt)).
* The SQLite library, as a database engine ([license](https://www.sqlite.org/copyright.html)).
* The SDL and SDL_image libraries, for tiles display ([license](crawl-ref/docs/license/lgpl.txt)).
* The libpng library, for tiles image loading ([license](crawl-ref/docs/license/libpng-LICENSE.txt)).

Thank you, and have fun crawling!
