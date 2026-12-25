# 地牢爬行石汤 3D · 余烬远征

**Android 0.34.1-3D.Haoke.4** · versionCode 64 · `org.develz.crawl.haoke.slice3d` · ARM64 / x86_64 · Android 9+

本分支提供浩科 3D 版的对应源码。原作是 Linley Henzell、DCSS 开发团队及贡献者的 [Dungeon Crawl Stone Soup](https://github.com/crawl/crawl)，基线为 0.34.1。本版保留原作回合制核心和存档格式，提供 Godot 4.7.2 全 3D 实景地牢、全 37 分支 10 大圣境、专属高模怪物、10 种独立攻击特效、彩色 2D 药水与全量中文触屏交互，以及可跳过的第一层指引。此为社区修改版，非官方原版。

- **软件详情与安装包下载主页**：[浩科工具站 · 地牢爬行石汤](https://www.haoke.org/software/089953175ea3b64a)
- **本版源码标签**：[`v0.34.1-3D.Haoke.4`](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/v0.34.1-3D.Haoke.4) · [上游项目](https://crawl.develz.org/) · [许可与署名](godot-mobile/assets/moonvault/credits.txt)
- **正式安装包指纹**：`地牢爬行石汤_安卓3D正式版_0.34.1-3D.Haoke.4.apk`，大小 `239,433,077` 字节（228.3 MB），SHA-256 `b360f81d9ee19940f48916427ae62e399b642690f0734cd227e3097c587c7d96`，v3 签名证书 SHA-256 `1adb0f97d5e04f2c34bef6bf8b9d4b0a5407af24269438875e362ab0822b54b5`（含既有 API 28 签名轮换链，可覆盖升级旧 3D 正式版）

## 2026 年 12 月 26 日更新（0.34.1-3D.Haoke.4 / versionCode 64）

- **全 37 分支 / 143+ 固定层与万神殿 100% 3D 圣境升级（共 10 大圣境）**：在原有 6 大圣境基础上新增 **铁砧战窟**（Orc/Bailey/Gauntlet/Arena）、**寒霜镜狱**（Coc/IceCv/Desolation）、**活体酸渊**（Slime/Crucible）与 **佐特星穹**（Zot/Abyss/Pan/WizLab/Zig/Necropolis，含浮空三轴天体枢纽 **ZotNexus** 奇观）；所有新建筑与踩踏动态地景均由 Blender 5.2 程序化脚本（`godot-mobile/assets/blender/beyond/build_beyond_assets.py`）原创生成，设置面板「画面·声音·操作」支持实时切换预览全部 10 境。
- **8 款 Blender 专属高模标志怪物 + 全怪物 PBR 升级与 Boss 王冠光环**：独立建模火焰法球、五头九头蛇、皇家果冻、蝠翼炎魔领主、寒霜冰魔、触手魔眼、双颅巫妖与虚空星魔（自带纯本地动态枢轴与活体动作）；新增 `MonsterRegalia` 8 族群 PBR 材质校准并升级 Boss 旋转金冠 `BossHalo`。
- **10 种几何完全独立的战斗攻击视觉特效**：覆盖利爪三道撕裂、獠牙合咬、穿刺突进与马赫环、重砸震地裂纹、巨斧月牙重劈、酸液飞溅腐蚀、寒霜六芒冰裂、秘法符文星阵、徒手气劲双波与龙息扇形吐息，合批槽位零额外透明 Draw Call。
- **核心交互与表现修复**：修复全角色右手持武弯曲变形与手腕反向拉肘；根治「自由创建」建角进图卡死与中途返回死锁；背包与饮用列表 2D 药水按真实液色显示（23 种未鉴定 + 17 种已鉴定色）；补全 1,400+ 药水/卷轴词条汉化与空格清理；全面以手机触控弹窗替代键盘输入（含第一层褪色/常规祭坛祈祷、确认弹窗与系统输入法兜底）。
- **真机验收与性能实测**：已在 OnePlus/OPPO `PKG110`（Android 17，Adreno 750 OpenGL ES 3.2）完成从 build 63 到 build 64 真实覆盖升级，首次安装时间与全部 3 份既有存档完整保留；冷启动 `TotalTime = 529 ms`，实机 3D 场景 `SurfaceFlinger --latency` 实测稳定 `60.1 FPS`（`avg = 16.63 ms`，`p50/p95/p99/max = 16.63 ms`，0 掉帧），`logcat` 全程零脚本/着色器错误与零崩溃；并完成 Blender 5.2 Cycles AgX 量化色准校准（60/60 通过）。

## 给玩家

- 正式安装包请统一前往 [浩科工具站 · 地牢爬行石汤详情页](https://www.haoke.org/software/089953175ea3b64a) 获取。
- 旧 3D 正式版（build 60 / 62 / 63）可直接覆盖安装本版。安装前建议先在右上角菜单选「存档退出」，安装后从大厅点「继续」或「存档」。遇到签名冲突请停止，卸载和清除数据会丢失本地存档。
- 早期非 3D 浩科版（`org.develz.crawl.haoke`）为独立应用，安装、存档与更新身份分开，请勿与本 3D 版混用覆盖。
- 游戏支持完全离线游玩，存档仅保存在本机。本 3D 客户端已内置浩科签名更新模块（当前保持 `SIGNED_CHANNEL_BOUND=false`，不请求不兼容的旧非 3D 通道，不自动上传游戏或设备数据）。大厅「关于」可查看本机存档 SHA-256 校验与完整开源许可。
- 此仓库只分发对应源码和构建材料，不直接托管 APK 二进制。自行编译的包没有发行方私钥签名，切勿卸载已有存档的版本来安装自签包。

## 给开发者

[构建指南](android-3d/BUILDING.md) 说明如何编译原作核心、安装 Godot 4.7.2 模板和导出无签名 APK。四个直接编译的 C 依赖已随树提供，新增深渊圣境与怪物模型的可复现 Blender 5.2 生成脚本位于 `godot-mobile/assets/blender/beyond/build_beyond_assets.py`。素材与字体许可请查阅 [第三方说明](THIRD_PARTY.md)、[美术台账](docs/game/ASSETS.csv) 和 [本版资源清单](android-3d/content.csv)。发布分支不携带开发者证书、密码、设备数据或玩家存档。

本分支包含安卓 3D 目标所需的完整源码与资产；早期 2.5D 安卓应用源码保留在 [`main`](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/main)。

## Source and Licensing (English)

This branch publishes the corresponding **`GPL-2.0-or-later`** source code for Haoke's Android 3D edition of **Dungeon Crawl Stone Soup 0.34.1** (**`0.34.1-3D.Haoke.4`**, `versionCode = 64`, `org.develz.crawl.haoke.slice3d`, `arm64-v8a` + `x86_64`, Android 9+, targetSdk 36).

- **Project Page & Downloads**: [Haoke Tools – Dungeon Crawl Stone Soup](https://www.haoke.org/software/089953175ea3b64a)
- **Verified Release APK**: `239,433,077` bytes · SHA-256 `b360f81d9ee19940f48916427ae62e399b642690f0734cd227e3097c587c7d96` · v3 signing cert SHA-256 `1adb0f97d5e04f2c34bef6bf8b9d4b0a5407af24269438875e362ab0822b54b5` (API 28 rotation lineage preserved)
- **What's New (2026-12-26)**: 10 full 3D realms covering all 37 DCSS branches and 143+ floors (adding War-Forge, Glacial Cathedral, Living Slime, Zot Sanctum + ZotNexus centerpiece), 8 bespoke procedural Blender 5.2 hero-tier monsters + `MonsterRegalia` PBR + `BossHalo`, 10 distinct geometric combat VFX archetypes (`strike_rings.gdshader`), straight right-arm weapon grip fix across all heroes, custom-character entry/return deadlock fixes, true-color 2D potion icons, full 1,400+ potion/scroll Chinese localization, and touch modal dialogs replacing keyboard prompts.
- **Verification**: Verified in-place upgrade `63 -> 64` on physical `PKG110` (Android 17, Adreno 750) preserving install timestamp and existing saves, `529 ms` cold start, locked `60.1 FPS` (`avg/p50/p95/p99/max = 16.63 ms`, 0 jank frames > 20 ms), 0 logcat script/shader errors, 16 KB ELF page alignment, and 60/60 Blender Cycles AgX fidelity calibration pass. Known scope note: deep late-game floors (`Zot:5`/`Slime:5`/`Coc:7`) bespoke monster rendering was verified in desktop Godot 4.7.2 + Cycles AgX calibration and packaged into the APK, while physical-device verification exercised all 4 new realm shaders/architecture in live D:1 switching plus migrated save loading.

See the [build guide](android-3d/BUILDING.md) and [asset notices](godot-mobile/assets/moonvault/credits.txt). No signing keys, passwords, or player data are distributed.

Dungeon Crawl Stone Soup © 1997–2025 Linley Henzell, the development team and contributors. See [CREDITS](crawl-ref/CREDITS.txt). Code is distributed under [GPL-2.0-or-later](LICENSE), with components and art under their respective licenses. This software is provided **as is, without warranty**.
