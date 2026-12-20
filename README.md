# 地牢爬行石汤 3D · 余烬远征

**Android 0.34.1-3D.Haoke.3** · versionCode 63 · `org.develz.crawl.haoke.slice3d` · ARM64 / x86_64 · Android 9+

本分支提供浩科 3D 版的对应源码。原作是 Linley Henzell、DCSS 开发团队及贡献者的 [Dungeon Crawl Stone Soup](https://github.com/crawl/crawl)，基线为 0.34.1。本版使用原作回合制核心和存档格式，增加 Godot 三维场景、中文触屏操作、装备外观、动作与音效，以及可跳过的第一层指引。此为社区修改版，非官方原版。

[浩科工具站](https://www.haoke.org) · [本版标签](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/v0.34.1-3D.Haoke.3) · [上游项目](https://crawl.develz.org/) · [许可与署名](godot-mobile/assets/moonvault/credits.txt)

## 2026 年 12 月 20 日更新

- 安卓桌面恢复双剑汤锅图标。打包时从项目原图生成普通图标和自适应图层，按安卓资源表绑定并核对导出资源，兼容 Gradle 缩短的资源路径。

- 点右上角小地图展开本层。双指缩放，放大后拖动画面。绿色双箭头表示下行楼梯，蓝色双箭头表示上行楼梯，橙门是通往地牢外的出口。
- 点「下行楼梯」切换已发现的目标，点「前往下行楼梯」沿已知道路移动。查看地图不消耗回合，行走正常消耗回合。走到楼梯后点「下层」再换层。楼梯上如果有物品，可以先拾取，也可以从「更多」下楼。
- 更新荒野游侠立绘，修复角色头像与职业不对应。保留原有存档和回合规则。

## 给玩家

- 旧 3D 快启版可直接安装同一发行方的正式更新。先在右上角菜单选「存档退出」。安装后从大厅点「继续」或「存档」。遇到签名冲突请停止，卸载和清除数据会丢失本地存档。
- 行动结束后，安卓端会在游戏等待下一条指令时自动保存。连续操作会合并写入，切到后台也会尝试保存。瞄准、结算或选择途中请先回到正常操作界面。重要进度和安装更新前请使用「存档退出」。
- 存档列表只在文件校验匹配时显示层数和回合。旧存档可按角色名和日期直接打开，读入进度以原游戏存档为准。旧版手记可能比存档更新，手记无法补回未写入的回合。
- 早期非 3D 浩科版是独立应用。两者的安装、存档和更新身份分开。不要将早期安装包当作本版更新。
- 第一层的移动、探索、迎战、背包和楼梯指引跟随实际操作。可随时跳过，也能在第一层菜单选「新手教程」重看。翻页本身不消耗回合。
- 游戏可离线游玩，进度保存在本机。本版通过同包名 APK 更新，旧应用的在线更新通道未启用。大厅「关于」可查看存档校验和开源许可。
- 此仓库只分发源码和构建材料。自行编译的包没有发行方的签名，切勿卸载已有存档的版本来安装自签包。

## 给开发者

[构建指南](android-3d/BUILDING.md) 说明如何编译原作核心、安装 Godot 模板和导出无签名 APK。四个直接编译的 C 依赖已随树提供。素材和字体请同时查阅 [第三方说明](THIRD_PARTY.md)、[美术台账](docs/game/ASSETS.csv) 和 [本版资源清单](android-3d/content.csv)。发布分支不携带开发者证书、设备数据或游戏存档。

本分支只包含安卓 3D 目标所需的代码与资源。早期安卓应用仍保留在 [main](https://github.com/zh1414319052-lgtm/dcss-android-haoke/tree/main)。

## Source and licensing

This is the corresponding source for Haoke's independent Android 3D edition of Dungeon Crawl Stone Soup 0.34.1. The Godot client talks to the DCSS core over loopback. See the [build guide](android-3d/BUILDING.md) and [asset notices](godot-mobile/assets/moonvault/credits.txt). No signing keys or player data are distributed.

Dungeon Crawl Stone Soup © 1997–2025 Linley Henzell, the development team and contributors. See [CREDITS](crawl-ref/CREDITS.txt). Code is distributed under [GPL-2.0-or-later](LICENSE), with components and art under their respective licenses. This software is provided **as is, without warranty**.
