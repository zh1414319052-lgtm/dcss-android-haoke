# 第三方开源与美术资产许可及署名声明（THIRD_PARTY）

## 安卓 3D 独立版 0.34.1-3D.Haoke.1

本版基于 Dungeon Crawl Stone Soup 0.34.1，使用 Godot 4.7.2 渲染。游戏内「关于 → 开源许可」提供[版权、许可和致谢](godot-mobile/assets/moonvault/credits.txt)。[资源清单](android-3d/content.csv) 列出本次发布的游戏输入文件及哈希。[历史台账](docs/game/ASSETS.csv) 包含不同阶段的素材、旧构建哈希和内部验收文件名，未随源码分发内部测试文件。

- 沿用原作许可证及作者署名。代码采用 GPL-2.0-or-later。Godot 引擎和第三方依赖、字体、音乐与模型保留各自许可。Godot 为 MIT，AndroidX 为 Apache-2.0，str4d 的 EdDSA-Java 0.3.0 为 CC0 1.0。
- Polyfork 模型使用 CC BY 4.0 可分发网格制作游戏用模型及肖像，调整材质、骨骼、动作、姿势、构图与装备。具体作品署名见下表及包内说明。未发布平台生成器或高清源资产包。
- 项目制作的角色分层、武器、魔杖、镜面、水波、熔岩、界面和音效由 Blender 与程序生成脚本提供。职业插画、怪物图鉴与部分贴图含 OpenAI 生成内容。拟音制作见 `assets/ember/silver.py`。历史环境与音效来源见下文。
- 本版仅使用安卓 3D 目标。下文的早期版号、2D 图集、Windows 导出和历史文件名用于保留来源记录。

## 早期制作与素材授权记录

本项目为 **Dungeon Crawl Stone Soup（地牢爬行石汤）** 浩科优化版（`0.34.1-Haoke.2`），遵循上游 `GPL-2.0-or-later` 协议，完整保留上游 `LICENSE` 与 `CREDITS.txt`。以下列出浩科版新增及替换使用的全部第三方开源字体、3D 模型（经 Blender 5.2 材质调校与 3渲2 离线烘焙为 2D 精灵与顶视/2.5D 地图图集）及粒子特效素材的来源、许可证与署名要求。

---

## 1. 上游游戏源码与原始美术

- **项目**：Dungeon Crawl Stone Soup (`https://github.com/crawl/crawl`)，上游基线 `0.34.1`（`stone_soup-0.34`）
- **许可证**：`GPL-2.0-or-later`（详见仓库根目录 `LICENSE` 与 `crawl-ref/docs/license/`）
- **说明**：保留完整原始经典像素图集（`dat/tiles_pixel/`）及全部上游作者署名（`CREDITS.txt`）。

---

## 2. 可商用字体资产

- **Noto Serif SC（思源宋体）**：Google / Adobe，许可证 `SIL Open Font License 1.1`（允许免费商用与子集嵌入）。由本机可变字体静态烘焙为 `NotoSerifSC-SemiBold.ttf`（wght=600）与 `NotoSerifSC-Bold.ttf`（wght=760），覆盖 7,229 个项目中文与符号码位。
- **Noto Sans SC（思源黑体，历史保留许可文件）**：Google / Adobe，许可证 `SIL Open Font License 1.1`（许可原文归档于 `crawl-ref/docs/license/NotoSansSC-OFL.txt`）。
- **DejaVu Sans / DejaVu Sans Mono**：DejaVu Fonts 项目，许可证 Bitstream Vera / Arev 自由开源许可。

---

## 3. 粒子与战斗特效贴图（CC0-1.0 / MIT）

- **vfx:rpicster-textures-256-alpha**：作者 Raffaele Picca (RPicster)（https://github.com/RPicster/Godot-particle-and-vfx-textures/tree/9bb6fe7cc50534e171d2093630f3288773c8c865/textures/256/alpha），许可证 `CC0-1.0`，归档于 `godot-mobile/assets/vfx/rpicster`。用于刀光星芒、法术核心与打击光晕特效。

## 3.5 实录游戏音效与环境拟音（CC0-1.0 / CC BY 3.0）

- **Fantozzi's Footsteps (Stone/Sand)**：作者 Fantozzi / qubodup（https://opengameart.org/content/fantozzis-footsteps-grasssand-stone），许可证 `CC0-1.0`，用于左右靴独立石板与涉水脚步声。
- **50 RPG Sound Effects (Kenney)**：作者 Kenney（https://opengameart.org/content/50-rpg-sound-effects），许可证 `CC0-1.0`，用于重靴脚步、厚木门开关、砍击与翻阅卷轴。
- **RPG Sound Pack**：作者 artisticdude（https://opengameart.org/content/rpg-sound-pack），许可证 `CC0-1.0`，用于兵器挥舞、金属盾牌格挡、施法、怪兽嘶吼、金币/药水/甲胄拾取与交互点击。
- **3 Melee Sounds**：OpenGameArt（https://opengameart.org/content/3-melee-sounds），许可证 `CC0-1.0`，用于利刃斩击、重锤闷击与野兽撕咬。
- **Dungeon Ambience**：OpenGameArt（https://opengameart.org/content/dungeon-ambience），许可证 `CC0-1.0`，用于地下石窟低沉环境底噪。
- **Fire Loop**：Fire Loop by Iwan Gabovitch (qubodup)（https://opengameart.org/content/fire-loop），许可证 `CC BY 3.0`，用于实体壁挂火把空间 3D 燃烧噼啪循环音。

---

## 4. Polyfork 3D 模型资产（共 90 项独立模型，CC BY 4.0）

- **来源平台**：Polyfork (`https://polyfork.dev`)
- **许可证**：`CC BY 4.0`（Creative Commons Attribution 4.0 International，Polyfork 免费双许可静态/绑定网格；遵循平台规定，仅分发离线烘焙产物，不二次分发 `.mjs` 生成器或 HD 源资产包）
- **改编与使用方式说明**：下列全部 3D 模型均通过 Blender 5.2（EEVEE + AgX 色彩管理 + 工作室环境反射球）进行了光照、骨骼动画帧提取、武器握持装配与顶视/2.5D 建筑拼接等二次改编，离线烘焙为 2D 角色 8 帧动作图集（`haoke_3d_heroes*.png`）、3D 武器/盾牌图集（`haoke_3d_weapons*.png`）、全分支 3D 顶视连续地牢地图图集（`haoke_cont_floors*.png` / `haoke_cont_walls*.png`）与 2.5D 图集（`iso_terrain_hd.png` / `iso_props_hd.png`）。完整下载哈希与规格台账见 [docs/game/ASSETS.csv](docs/game/ASSETS.csv)。

| # | 资产 ID | 署名（Attribution） | 许可证 | 原始来源 |
|---|---|---|---|---|
| 1 | `polyfork:minotaur-base` | Minotaur by Polyfork (https://polyfork.dev/asset/minotaur-base), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/minotaur-base |
| 2 | `polyfork:cathedral-angel-c97346` | Faceless Glass-Winged Angel by Polyfork (https://polyfork.dev/asset/cathedral-angel-c97346), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/cathedral-angel-c97346 |
| 3 | `polyfork:ashen-troll-312ae4` | Ember-Cracked Troll by Polyfork (https://polyfork.dev/asset/ashen-troll-312ae4), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/ashen-troll-312ae4 |
| 4 | `polyfork:orc-hunter-base` | Orc hunter by Polyfork (https://polyfork.dev/asset/orc-hunter-base), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/orc-hunter-base |
| 5 | `polyfork:human-knight-f544dd` | Human Knight by Polyfork (https://polyfork.dev/asset/human-knight-f544dd), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/human-knight-f544dd |
| 6 | `polyfork:elf-mage-de335e` | Elf Mage by Polyfork (https://polyfork.dev/asset/elf-mage-de335e), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/elf-mage-de335e |
| 7 | `polyfork:greatsword-a956f3` | Greatsword by Polyfork (https://polyfork.dev/asset/greatsword-a956f3), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/greatsword-a956f3 |
| 8 | `polyfork:double-bit-greataxe-d4f81b` | Double-Bit Greataxe by Polyfork (https://polyfork.dev/asset/double-bit-greataxe-d4f81b), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/double-bit-greataxe-d4f81b |
| 9 | `polyfork:arcane-staff-49d687` | Arcane Staff by Polyfork (https://polyfork.dev/asset/arcane-staff-49d687), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/arcane-staff-49d687 |
| 10 | `polyfork:tower-shield-09ff7d` | Tower Shield by Polyfork (https://polyfork.dev/asset/tower-shield-09ff7d), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/tower-shield-09ff7d |
| 11 | `polyfork:recurve-hunting-bow-2903c8` | Recurve Hunting Bow by Polyfork (https://polyfork.dev/asset/recurve-hunting-bow-2903c8), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/recurve-hunting-bow-2903c8 |
| 12 | `polyfork:stiletto-dagger-a3d1eb` | Stiletto Dagger by Polyfork (https://polyfork.dev/asset/stiletto-dagger-a3d1eb), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/stiletto-dagger-a3d1eb |
| 13 | `polyfork:dungeon-wall-module-a537b3` | Dungeon Wall Module by Polyfork (https://polyfork.dev/asset/dungeon-wall-module-a537b3), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/dungeon-wall-module-a537b3 |
| 14 | `polyfork:flagstone-floor-tile-2a04ea` | Flagstone Floor Tile by Polyfork (https://polyfork.dev/asset/flagstone-floor-tile-2a04ea), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/flagstone-floor-tile-2a04ea |
| 15 | `polyfork:iron-bound-door-e0e953` | Iron-Bound Door by Polyfork (https://polyfork.dev/asset/iron-bound-door-e0e953), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/iron-bound-door-e0e953 |
| 16 | `polyfork:stone-stair-flight-d621e2` | Stone Stair Flight by Polyfork (https://polyfork.dev/asset/stone-stair-flight-d621e2), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/stone-stair-flight-d621e2 |
| 17 | `polyfork:stone-altar-8f3a0a` | Stone Altar by Polyfork (https://polyfork.dev/asset/stone-altar-8f3a0a), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/stone-altar-8f3a0a |
| 18 | `polyfork:standing-brazier-c9e4ee` | Standing Brazier by Polyfork (https://polyfork.dev/asset/standing-brazier-c9e4ee), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/standing-brazier-c9e4ee |
| 19 | `polyfork:morbex-ddbc4a` | Morbex, the Embalmer King by Polyfork (https://polyfork.dev/asset/morbex-ddbc4a), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/morbex-ddbc4a |
| 20 | `polyfork:swamp-child-150d0e` | Five-Scaled Swamp Child by Polyfork (https://polyfork.dev/asset/swamp-child-150d0e), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/swamp-child-150d0e |
| 21 | `polyfork:aurelian-33f52c` | Aurelian, the Flawless Judge by Polyfork (https://polyfork.dev/asset/aurelian-33f52c), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/aurelian-33f52c |
| 22 | `polyfork:deep-dweller-1aedaf` | Fish-Eyed Deep Dweller by Polyfork (https://polyfork.dev/asset/deep-dweller-1aedaf), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/deep-dweller-1aedaf |
| 23 | `polyfork:beak-priest-688cf0` | Crow-Skull Priest by Polyfork (https://polyfork.dev/asset/beak-priest-688cf0), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/beak-priest-688cf0 |
| 24 | `polyfork:dryad-hunter-093b74` | Dryad Hunter by Polyfork (https://polyfork.dev/asset/dryad-hunter-093b74), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/dryad-hunter-093b74 |
| 25 | `polyfork:fire-cultist-05e52e` | Charcoal-Skinned Fire Cultist by Polyfork (https://polyfork.dev/asset/fire-cultist-05e52e), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/fire-cultist-05e52e |
| 26 | `polyfork:sea-occultist-36c1b7` | Tentacle-Faced Occultist by Polyfork (https://polyfork.dev/asset/sea-occultist-36c1b7), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/sea-occultist-36c1b7 |
| 27 | `polyfork:starkeeper-6c3760` | Starkeeper, the Star-Touched Astronomer by Polyfork (https://polyfork.dev/asset/starkeeper-6c3760), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/starkeeper-6c3760 |
| 28 | `polyfork:ember-dog-50b92d` | Ember-Cracked Hound by Polyfork (https://polyfork.dev/asset/ember-dog-50b92d), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/ember-dog-50b92d |
| 29 | `polyfork:knight-of-the-forge-7e2bee` | Slit-Helmed Forge Sealer by Polyfork (https://polyfork.dev/asset/knight-of-the-forge-7e2bee), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/knight-of-the-forge-7e2bee |
| 30 | `polyfork:bloom-elemental-bbe733` | Petal-Faced Vine Keeper by Polyfork (https://polyfork.dev/asset/bloom-elemental-bbe733), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/bloom-elemental-bbe733 |
| 31 | `polyfork:bog-fiend-cfd54c` | Toad-Headed Bog Fiend by Polyfork (https://polyfork.dev/asset/bog-fiend-cfd54c), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/bog-fiend-cfd54c |
| 32 | `polyfork:goblin-berserker-2b28c2` | Goblin Berserker by Polyfork (https://polyfork.dev/asset/goblin-berserker-2b28c2), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/goblin-berserker-2b28c2 |
| 33 | `polyfork:volcano-barbarian-31dd2e` | Bucket-Horned Scrap Barbarian by Polyfork (https://polyfork.dev/asset/volcano-barbarian-31dd2e), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/volcano-barbarian-31dd2e |
| 34 | `polyfork:sea-ghost-f9d362` | Mist-Bound Sea Ghost by Polyfork (https://polyfork.dev/asset/sea-ghost-f9d362), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/sea-ghost-f9d362 |
| 35 | `polyfork:goblin-2461c8` | Goblin by Polyfork (https://polyfork.dev/asset/goblin-2461c8), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/goblin-2461c8 |
| 36 | `polyfork:dark-knight-f2fe62` | Rotting Revenant Knight by Polyfork (https://polyfork.dev/asset/dark-knight-f2fe62), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/dark-knight-f2fe62 |
| 37 | `polyfork:orc-warrior-bffa73` | Orc Warrior by Polyfork (https://polyfork.dev/asset/orc-warrior-bffa73), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/orc-warrior-bffa73 |
| 38 | `polyfork:skeleton-warrior-8d22eb` | Wire-Bound Skeleton Warrior by Polyfork (https://polyfork.dev/asset/skeleton-warrior-8d22eb), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/skeleton-warrior-8d22eb |
| 39 | `polyfork:jewelled-dagger-38f556` | Jewelled Dagger by Polyfork (https://polyfork.dev/asset/jewelled-dagger-38f556), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/jewelled-dagger-38f556 |
| 40 | `polyfork:dungeon-rat-cbb03c` | Dungeon Rat by Polyfork (https://polyfork.dev/asset/dungeon-rat-cbb03c), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/dungeon-rat-cbb03c |
| 41 | `polyfork:bat-65af1a` | Pale-Eyed Crypt Bat by Polyfork (https://polyfork.dev/asset/bat-65af1a), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/bat-65af1a |
| 42 | `polyfork:rapier-d0c268` | Rapier by Polyfork (https://polyfork.dev/asset/rapier-d0c268), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/rapier-d0c268 |
| 43 | `polyfork:arming-sword-ab8738` | Arming Sword by Polyfork (https://polyfork.dev/asset/arming-sword-ab8738), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/arming-sword-ab8738 |
| 44 | `polyfork:falchion-cf01a7` | Falchion by Polyfork (https://polyfork.dev/asset/falchion-cf01a7), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/falchion-cf01a7 |
| 45 | `polyfork:orcish-cleaver-7117ab` | Orcish Cleaver by Polyfork (https://polyfork.dev/asset/orcish-cleaver-7117ab), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/orcish-cleaver-7117ab |
| 46 | `polyfork:lost-adventurer-sword-29493c` | Lost Adventurer Sword by Polyfork (https://polyfork.dev/asset/lost-adventurer-sword-29493c), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/lost-adventurer-sword-29493c |
| 47 | `polyfork:hand-axe-cee9e7` | Hand Axe by Polyfork (https://polyfork.dev/asset/hand-axe-cee9e7), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/hand-axe-cee9e7 |
| 48 | `polyfork:axe-b545d6` | Axe by Polyfork (https://polyfork.dev/asset/axe-b545d6), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/axe-b545d6 |
| 49 | `polyfork:war-hammer-656ffd` | War Hammer by Polyfork (https://polyfork.dev/asset/war-hammer-656ffd), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/war-hammer-656ffd |
| 50 | `polyfork:stone-headed-maul-27e8cf` | Stone-Headed Maul by Polyfork (https://polyfork.dev/asset/stone-headed-maul-27e8cf), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/stone-headed-maul-27e8cf |
| 51 | `polyfork:war-pick-4cd4eb` | War Pick by Polyfork (https://polyfork.dev/asset/war-pick-4cd4eb), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/war-pick-4cd4eb |
| 52 | `polyfork:spear-e9824e` | Spear by Polyfork (https://polyfork.dev/asset/spear-e9824e), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/spear-e9824e |
| 53 | `polyfork:polearm-d46232` | Polearm by Polyfork (https://polyfork.dev/asset/polearm-d46232), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/polearm-d46232 |
| 54 | `polyfork:ji-halberd-1257ef` | Ji Halberd by Polyfork (https://polyfork.dev/asset/ji-halberd-1257ef), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/ji-halberd-1257ef |
| 55 | `polyfork:mao-cavalry-lance-0453e0` | Mao Cavalry Lance by Polyfork (https://polyfork.dev/asset/mao-cavalry-lance-0453e0), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/mao-cavalry-lance-0453e0 |
| 56 | `polyfork:monk-s-quarterstaff-cbdadd` | Monk's Quarterstaff by Polyfork (https://polyfork.dev/asset/monk-s-quarterstaff-cbdadd), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/monk-s-quarterstaff-cbdadd |
| 57 | `polyfork:living-wood-druid-staff-fd83c1` | Living-Wood Druid Staff by Polyfork (https://polyfork.dev/asset/living-wood-druid-staff-fd83c1), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/living-wood-druid-staff-fd83c1 |
| 58 | `polyfork:hand-crossbow-77a4c7` | Hand Crossbow by Polyfork (https://polyfork.dev/asset/hand-crossbow-77a4c7), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/hand-crossbow-77a4c7 |
| 59 | `polyfork:magic-wand-83682a` | Magic Wand by Polyfork (https://polyfork.dev/asset/magic-wand-83682a), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/magic-wand-83682a |
| 60 | `polyfork:round-wooden-shield-b81fe3` | Round Wooden Shield by Polyfork (https://polyfork.dev/asset/round-wooden-shield-b81fe3), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/round-wooden-shield-b81fe3 |
| 61 | `polyfork:kite-shield-343e62` | Kite Shield by Polyfork (https://polyfork.dev/asset/kite-shield-343e62), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/kite-shield-343e62 |
| 62 | `polyfork:heater-shield-c51b76` | Heater Shield by Polyfork (https://polyfork.dev/asset/heater-shield-c51b76), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/heater-shield-c51b76 |
| 63 | `polyfork:crypt-flagstone-floor-b86b1a` | Crypt Flagstone Floor by Polyfork (https://polyfork.dev/asset/crypt-flagstone-floor-b86b1a), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/crypt-flagstone-floor-b86b1a |
| 64 | `polyfork:burial-niche-wall-1b937f` | Burial Niche Wall by Polyfork (https://polyfork.dev/asset/burial-niche-wall-1b937f), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/burial-niche-wall-1b937f |
| 65 | `polyfork:ruined-nave-wall-43d9a0` | Ruined Nave Wall by Polyfork (https://polyfork.dev/asset/ruined-nave-wall-43d9a0), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/ruined-nave-wall-43d9a0 |
| 66 | `polyfork:climbable-stone-wall-0052e0` | Climbable Stone Wall by Polyfork (https://polyfork.dev/asset/climbable-stone-wall-0052e0), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/climbable-stone-wall-0052e0 |
| 67 | `polyfork:barred-cell-door-571e9c` | Barred Cell Door by Polyfork (https://polyfork.dev/asset/barred-cell-door-571e9c), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/barred-cell-door-571e9c |
| 68 | `polyfork:barred-portcullis-2aa444` | Barred Portcullis by Polyfork (https://polyfork.dev/asset/barred-portcullis-2aa444), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/barred-portcullis-2aa444 |
| 69 | `polyfork:spiral-stair-shaft-80de26` | Spiral Stair Shaft by Polyfork (https://polyfork.dev/asset/spiral-stair-shaft-80de26), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/spiral-stair-shaft-80de26 |
| 70 | `polyfork:trapdoor-pit-8d9a78` | Trapdoor Pit by Polyfork (https://polyfork.dev/asset/trapdoor-pit-8d9a78), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/trapdoor-pit-8d9a78 |
| 71 | `polyfork:portal-60d5e6` | Portal by Polyfork (https://polyfork.dev/asset/portal-60d5e6), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/portal-60d5e6 |
| 72 | `polyfork:crypt-well-head-d368f3` | Crypt Well Head by Polyfork (https://polyfork.dev/asset/crypt-well-head-d368f3), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/crypt-well-head-d368f3 |
| 73 | `polyfork:standing-knight-statue-8bdcc9` | Standing Knight Statue by Polyfork (https://polyfork.dev/asset/standing-knight-statue-8bdcc9), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/standing-knight-statue-8bdcc9 |
| 74 | `polyfork:iron-banded-chest-64731f` | Iron-Banded Chest by Polyfork (https://polyfork.dev/asset/iron-banded-chest-64731f), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/iron-banded-chest-64731f |
| 75 | `polyfork:spilled-coin-pile-caccf6` | Spilled Coin Pile by Polyfork (https://polyfork.dev/asset/spilled-coin-pile-caccf6), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/spilled-coin-pile-caccf6 |
| 76 | `polyfork:potion-bottle-099ad7` | Potion Bottle by Polyfork (https://polyfork.dev/asset/potion-bottle-099ad7), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/potion-bottle-099ad7 |
| 77 | `polyfork:glowing-rune-stone-5a5558` | Glowing Rune Stone by Polyfork (https://polyfork.dev/asset/glowing-rune-stone-5a5558), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/glowing-rune-stone-5a5558 |
| 78 | `polyfork:moss-patch-3ecaf4` | Moss Patch by Polyfork (https://polyfork.dev/asset/moss-patch-3ecaf4), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/moss-patch-3ecaf4 |
| 79 | `polyfork:standing-water-pool-daafcb` | Standing Water Pool by Polyfork (https://polyfork.dev/asset/standing-water-pool-daafcb), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/standing-water-pool-daafcb |
| 80 | `polyfork:drain-grate-tile-5568d9` | Drain Grate Tile by Polyfork (https://polyfork.dev/asset/drain-grate-tile-5568d9), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/drain-grate-tile-5568d9 |
| 81 | `polyfork:wall-torch-bracket-f5ad14` | Wall Torch Bracket by Polyfork (https://polyfork.dev/asset/wall-torch-bracket-f5ad14), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/wall-torch-bracket-f5ad14 |
| 82 | `polyfork:rat-kobold-d2974f` | Rat-Snouted Kobold by Polyfork (https://polyfork.dev/asset/rat-kobold-d2974f), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/rat-kobold-d2974f |
| 83 | `polyfork:dragonborn-knight-9f16b1` | Dragonborn Knight by Polyfork (https://polyfork.dev/asset/dragonborn-knight-9f16b1), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/dragonborn-knight-9f16b1 |
| 84 | `polyfork:dwarf-knight-2fff64` | Dwarf Knight by Polyfork (https://polyfork.dev/asset/dwarf-knight-2fff64), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/dwarf-knight-2fff64 |
| 85 | `polyfork:king-cobra-base` | King cobra by Polyfork (https://polyfork.dev/asset/king-cobra-base), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/king-cobra-base |
| 86 | `polyfork:tarantula-base` | Tarantula by Polyfork (https://polyfork.dev/asset/tarantula-base), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/tarantula-base |
| 87 | `polyfork:crocodile-base` | Crocodile by Polyfork (https://polyfork.dev/asset/crocodile-base), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/crocodile-base |
| 88 | `polyfork:arthropleura-base` | Arthropleura by Polyfork (https://polyfork.dev/asset/arthropleura-base), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/arthropleura-base |
| 89 | `polyfork:leopard-slug-base` | Leopard slug by Polyfork (https://polyfork.dev/asset/leopard-slug-base), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/leopard-slug-base |
| 90 | `polyfork:frog-base` | Frog by Polyfork (https://polyfork.dev/asset/frog-base), CC BY 4.0 | `CC BY 4.0` | https://polyfork.dev/asset/frog-base |

## 安卓 3D 试玩版 · 月辉回廊（2026-12-19）

手机包内的 [credits.txt](godot-mobile/assets/moonvault/credits.txt) 列出模型和音效来源、引擎许可、字体及项目原有声明。[美术台账](docs/game/ASSETS.csv) 中以 `moonvault:` 开头的条目对应本轮 38 份游戏资源。建模、渲染、音频制作脚本见 [moonvault](assets/blender/moonvault/)。

- 20 张角色头像由项目已有 Polyfork 模型重新摆姿、配装、打光和构图渲染。原作者与模型链接在上面的台账和包内署名中列出，沿用 CC BY 4.0 署名。
- 脚步使用项目内 Fantozzi / qubodup、Kenney 的 CC0 录音，混入合成触地声和短反射。星盘回响由脚本合成。火把沿用 Iwan Gabovitch（qubodup）的 Fire Loop，CC BY 3.0。
- 中文界面使用 Noto Serif SC，© 2017–2023 Adobe，SIL Open Font License 1.1。保留原作、Godot 及其依赖的许可和署名。
