# WARGAME  /  机动竞技场

Godot 4.4.1 · Windows x64 · Vulkan 1.4 Forward+ · 120 Hz 物理更新

双击 [启动试玩.bat](启动试玩.bat) 启动，首次运行会自动离线解压随仓库提供的便携版引擎。选一张地图并点击「开始混战」，或者选「自由训练场」练习。双击 [打开Godot编辑器.bat](打开Godot编辑器.bat) 查看工程；如需打包给他人试玩，双击 [构建发布包.bat](构建发布包.bat) 可导出约 `299 MB` 的独立 Windows Release 成品至 `dist/`。

> 开发者与 AI Agent 协作上下文、架构地图、布料不变量与调试规范请见 [AGENTS.md](AGENTS.md)。

## 选择角色

在开局界面的「出战角色」（3×3 全官方阵容）里选择 **原神（刻晴、纳西妲、芙宁娜、雷电将军、胡桃）** 或 **崩坏：星穹铁道（阿哈、流萤、卡芙卡、黄泉）** 共 9 名官方角色。初始角色是刻晴，选择随已有设置保存。右侧预览支持按住鼠标左键横向旋转、滚轮缩放和双击复位，可在展示棚和地图间切换，点击「自动旋转」环视造型，再点击或拖动暂停。点击预览上方的左右箭头可切换开局武器（选中狙击枪时可切换「CF M200-幻影 / 极光·经典」皮肤、步枪/微冲可切换 4 款三角洲行动一倍镜并自动保存），显示当前绑定和弹匣容量。对局中按 `Esc` 也可以更换角色，下次回到第三人称时可见。外观不改变碰撞体、跑速、弹道或生命值，第一人称沿用独立武器与战术手部模型。电脑对手固定使用战甲。

| 角色（作品） | 性能档三角面 | 满配档三角面 | 蒙皮关节 | 布料与头发物理拓扑 |
|---|---:|---:|---:|---|
| 刻晴（原神 · 默认） | 19,979 | 79,916 | 148 | `16×4` 百褶裙 + 统一 `3×5` 开放二维莲瓣披风 + 4 束分层双马尾 + 独立双侧 5 节腰带 |
| 纳西妲（原神） | 30,591 | 119,292 | 133 | 非对称前短后长 `16×4` 莲瓣钟形裙 + `5×5` 叶翼披风（16 气动面片）+ 6 节侧马尾 |
| 芙宁娜（原神） | 33,542 | 134,168 | 123 | `16×4` 燕尾短摆 + 4 束分层 240 Hz XPBD 后发 + 侧刘海 + 官方真实眨眼变形 |
| 雷电将军（原神） | 22,573 | 90,292 | 123 | `16×4` 和风裙摆 + 4 束分层 240 Hz XPBD 长辫 + 侧发 + 官方真实眨眼变形 |
| 胡桃（原神） | 23,944 | 95,776 | 123 | `16×4` 燕尾衣摆 + 4 束分层 240 Hz XPBD 双马尾 + 侧发 + 官方真实眨眼变形 |
| 阿哈（崩铁 · 欢愉星神） | 57,941 | 231,764 | 179 | `16×4` 蓬蓬短裙 + 独立 `2×6` 左右燕尾 + `2×5` 后蓬 + 5 节双侧丝带 + 6 束分层长发 |
| 流萤（崩铁） | 37,117 | 148,468 | 123 | `16×4` 层叠短裙 + 4 束分层 240 Hz XPBD 银发 + 侧刘海 + 官方真实眨眼变形 |
| 卡芙卡（崩铁） | 23,314 | 93,256 | 123 | `16×4` 披肩大衣下摆 + 4 束分层 240 Hz XPBD 酒红长发 + 侧刘海 + 官方真实眨眼变形 |
| 黄泉（崩铁） | 40,318 | 161,272 | 123 | `16×4` 腰带长摆 + 4 束分层 240 Hz XPBD 紫发 + 侧刘海 + 官方真实眨眼变形 |

### 造型来源与布料物理

- **模型资产**：全部 9 名出战角色均为官方原版建模资产——刻晴与纳西妲取自项目内 [刻晴 GLB](project/assets/genshin/keqing/keqing.glb) 与 [纳西妲 FBX](project/assets/models/Avatar_Loli_Catalyst_Nahida.fbx)；阿哈由官方 PMX 重构并配专属 [hsr_aha_toon.gdshader](project/shaders/hsr_aha_toon.gdshader)；流萤、卡芙卡、黄泉、芙宁娜、雷电将军、胡桃由官方 MMD `.pmx` 离线烘焙为 `_play.res` / `_detail.res`（含 `CUSTOM0` 平滑描边法线、官方眨眼向量与校准 Face SDF），搭配通用 Forward+ 赛璐璐着色器 [official_toon.gdshader](project/shaders/official_toon.gdshader)。角色及贴图版权归 HoYoverse / miHoYo 所有，仅作学习与同人演示用途。
- **解耦布料仿真**：全部九名官方角色的裙摆/下摆均由 [16 列 × 4 行周期性 PBD 布料网格](project/scripts/characters/panel_solver.gd) 驱动，所有长发、飘带、燕尾与披风则由 [240 Hz 动量守恒 XPBD 求解器](project/scripts/characters/xpbd_cloth.gd) 与 [fabric_motion.gd](project/scripts/characters/fabric_motion.gd) 驱动——支持真实拉格朗日乘子收敛、最短弧平行传输防翻转、外层披风与内层裙摆实时分离、双对角线气动面片、经纬向接触摩擦、静置零漂移休眠（`0.00000 mm`）、以及有符号曲率褶皱着色。
- **贴体与贴墙防穿插**：[贴墙检测](project/scripts/characters/garment_obstacles.gd) 为第三人称玩家采集附近最多四个世界轴对齐静态盒体侧面，[顶点着色器](project/shaders/garment_fit.gdshaderinc) 再按躯干、四肢、武器、地面和附近墙体对活动布料顶点做二次防穿插修正。第一人称和对手战甲跳过该查询。

## 对局

默认使用第三人称肩后视角。离线混战有 1 名玩家和 5 名电脑对手，六方各自计分。每次淘汰得 1 分，先拿到 15 分获胜。采用 **100 生命 + 100 护盾** 战斗模型（标准 200 EHP，护盾优先承伤，脱战 5 秒后按 30/秒 匀速恢复；击杀目标立即将生命回满，护盾保持独立恢复节奏），阵亡 3 秒后会在远离存活对手的出生点重新部署，出生保护持续 1.6 秒。电脑对手会寻找目标、沿地面寻路、横移和射击。暂未接入网络联机。

按 `Esc` 查看得分和地图菜单。选其他地图并点击「结束本局并切图」会清空本局分数，按 `Esc` 直接返回当前对局。训练场保留五个训练区和十个角色靶。

| 地图 | 玩法 |
|---|---|
| 01 日冕环站 | 中央对坡、双侧高台与中桥下的穿行路线 |
| 02 双轨货港 | 交错货箱和跨线栈桥 |
| 03 潮汐泵房 | 四座泵塔、双侧斜坡与水渠 |
| 04 悬空回廊 | 高低十字桥和桥下的通道 |
| 05 霜脊阵列 | 高低错落的石柱、连续蹬墙和侧坡 |
| 06 风洞列车 | 纵向射界与低矮滑铲门 |
| 07 熔炉工坊 | 环形中庭、大型遮挡物和近战绕后路线 |
| 08 折光庭院 | 折角外廊、双侧狙击位 |
| 09 引力天井 | 环绕中柱的螺旋跳台 |
| 10 零点中枢 | 双入口、多层核心据点 |
| **11 蒙德城** | **原神实景大地图（170×232 m）**：正门广场、果酒湖大桥、喷泉广场、旋转风车、西风骑士团、风神像广场与西风大教堂立体跑酷与 6 人混战，附 360° 官方提瓦特环湖群山远景与实时地标提示 |

## 操作

| 默认输入 | 动作 |
|---|---|
| `WASD` · `Shift` · `V` | 移动、冲刺、切换自动冲刺 |
| `Alt` · `C` | 按住蹲下 / 地面滑铲 / **空中滑铲（飞踢前冲，触地无缝转滑铲）**、切换蹲姿 |
| `Space` | 跳跃、二段跳。贴墙按住可连续蹬墙 |
| `蹲下/滑铲 + Space` | **子弹跳**（支持地面蹲下、地面滑铲及空中滑铲期间按跳触发；先跳后按 `Alt` 触发空中滑铲不误抢拍）。地面浅角度低头向前跃起，深度低头转为垂直起跳 |
| `Ctrl` | 翻滚（地面 / 空中 0 延迟，期间享 75% 减伤，会打断换弹与开镜）。空中按住右键接翻滚为 **滑翔翻滚（Glide-Roll）**；地面按住右键配合 `S/A/D` 为 **后空翻 / 侧翻**；翻滚中按蹲触地无缝转滑铲 |
| `F` · `Q` | 第一与第三人称切换、左右换肩 |
| `左键` · `右键` · `R` | 开火（瞬时打断近战）、瞄准、换弹（子弹跳不打断换弹但会打断开镜；翻滚同时打断换弹与开镜）。空中右键滑翔（支持反拉方向强力空中急停），贴墙右键吸附（可随时离墙子弹跳） |
| `E` | 近战连斩、滑铲旋风斩、空中定向斩。空中俯视地面下砸后可瞬间用翻滚/子弹跳取消硬直（Slam Cancel） |
| `1`–`9`、`0`、`-` · 滚轮 | 选择武器、循环切枪 |
| `Tab` · `Esc` | 移动、瞄准、一倍镜与自定义键位设置（含鼠标侧键，支持清空不绑定为空）、暂停与地图菜单 |
| `Backspace` | 在自由训练场返回出生点 |

**机动性**默认 `1.0`，在 `Tab` 的「移动与瞄准」页按 `0.1` 一档调整，范围 **`0.7–1.3`**。每提高 `0.1` 机动减少 `25` 生命上限，每降低 `0.1` 增加 `25` 生命上限（`0.7 → 175 HP` … `1.0 → 100 HP` … `1.3 → 25 HP`，另加固定 100 护盾）。机动比例对标 Warframe Conclave 设计：1:1 线性缩放子弹跳（基准 `21 m/s`）、地面/空中滑铲初速（`15.2 / 14.0 m/s`）、翻滚与蹬墙跳并反比缩放滑铲摩擦，基础奔跑温和缩放；起步推方向按 `Alt` 即可滑铲，空中按 `Alt` 触发飞踢空中滑铲并支持期间按 `Space` 衔接空中子弹跳或按 `E` 衔接空中旋风斩，子弹跳附带 3 m 气浪推力；靠近可站立台沿自动平滑翻越并支持撑台跳/撑台滚，对墙互蹬 0 ms 冷却且横向蹬墙随抬头仰角爬升。鼠标灵敏度采用 **CS2 标准**（`m_yaw = 0.022°/count`），垂直基准 FOV 支持 **`65°–120°`**（默认 `74°`）。设置保存到 `user://wargame_settings.json`（由启动脚本定位到 `tools/godot/appdata/`）。

近战命中停顿期间可以点按开火，恢复时会优先处理射击。下砸预览按角色胶囊扫掠，出招后锁定方向。重击与爆头使用不同提示，敌方枪声和弹着声按世界位置播放。按 `V` 切换自动冲刺也会保存设置。

## 武器

全武器围绕标准 `200 EHP`（100 血 + 100 盾）重新平衡，实装**距离伤害衰减**与**腰射扩散惩罚**（首枪/移动/滞空/连发动态扩张，下蹲稳定 `0.78×`，满开镜消除腰射惩罚）。步枪与微冲（MK-18 / CAR-9 / 守望 / 鸣弦 / 游隼）支持在开局界面及 `Tab` 设置中切换 4 款仿《三角洲行动》热门一倍镜：**全景红点（默认）/ 全息二型 / Osight 微型 / Cobra 准直**，同步适配第三人称开镜光学窗与第一人称 3D 视差全息着色器。

| 键位 | 武器 | 弹匣 | 特点 |
|---|---|---:|---|
| 1 | MK-18 卡宾枪 | 30 | 全自动中距主力（24–52 m 衰减至 62%），可选 4 款 1× 瞄具 |
| 2 | M870 霰弹枪 | 8 | 泵动 9 弹丸（9–24 m 衰减至 30%），近战爆发强 |
| 3 | CAR-9 冲锋枪 | 34 | 920 发/分（14–34 m 衰减至 50%），近距 TTK 优异，可选 1× 瞄具 |
| 4 | 守望 | 14 | 半自动精确步枪（36–72 m 衰减至 72%），近中距两枪爆头击杀，可选 1× 瞄具 |
| 5 | 暮钟 | 1 | 高倍率爆头决斗重手枪（20–46 m 衰减至 55%），20 m 内一枪爆头秒杀 200 EHP 并触发 2.4 秒连射 |
| 6 | M200-幻影 / 极光 | 5 | 高倍率狙击枪（55–110 m 衰减至 85%），爆头可一枪击杀满坦 275 EHP，默认配 CF M200-幻影涂装 |
| 7 | 游隼 | 44 | 1100 发/分高机动冲锋枪（11–28 m 衰减至 45%），可选 1× 瞄具 |
| 8 | 鸣弦 | 27 | 三连发中距步枪（28–58 m 衰减至 68%），组内 1080 发/分，可选 1× 瞄具 |
| 9 | 破晓 | 2 | 双管霰弹枪，单次 9 弹丸（7–20 m 衰减至 25%），贴脸毁灭性双发 |
| 0 | 涡轮 | 64 | 加速机枪，持续射击由 420 加速至 920 发/分（22–48 m 衰减至 58%） |
| - | 裂帛 | 6 | 水平扇形五针弩（26–54 m 衰减至 60%），瞄准时收束成点射 |

## 画质与 2K 高清地图材质包

在开局界面或 `Esc` 菜单可在两档画质间一键切换，选项随配置持久化保存（配置版本 `graphics_schema=2`，旧值 0/1 保持含义，2/3 迁移到满配）：

- **性能档**：`100%` 原生清晰渲染比例 + `FXAA`（关闭高开销的 MSAA / SSAO / SSIL / Bloom）、`2048` 2-split 阴影（`72 m`）、角色流畅网格（`*_play.res`）。借助下方 2K 高清 PBR 材质包内置的法线与烘焙 AO，关闭重度屏幕空间特效后依然保持清晰立体感与极高帧率。
- **满配档（默认）**：`133%` 超采样渲染 + `4× MSAA + FXAA`、`8192` 4-split 高精度柔影（`140 m`）、高质量 `SSAO` + `SSIL` 实时间接光、辉光 Bloom、角色高精网格（`*_detail.res`，最高 23 万面）、第一人称武器视口同步开启 `4× MSAA`。

HUD 始终保持窗口原生分辨率，第三人称自动停用独立武器视口。

**地图材质与合批**　场地使用 20 张 2K 颜色和 ARM 贴图、9 张 2K OpenGL 法线及 2 张 512×512 箭头贴图。Windows Forward+ 重导入目标为颜色、ARM 和箭头 BC7，法线 BC5，均使用 Mipmaps。各地图独立创建 `StandardMaterial3D`，多个材质槽共用同一张 ORM 贴图（R 为 AO，G 为粗糙度，B 为金属度），实际采样次数由渲染器决定。钢构件保留 AO 和法线，暗钢、钢、金属包边分别使用 0.38、0.35、0.32 的固定粗糙度。

[MeshBatcher](project/scripts/world/mesh_batcher.gd) 在建图时生成 UV 和正交切线。斜坡按真实坡长展开，圆柱侧面按弧长和高度展开，顶盖独立投影。训练场与十张竞技地图共享贴图资源，主题色仅调整当前地图的材质。

角色描边随距离和分辨率调整。发丝高光跟随头部转动，布料褶皱会改变缎面反光。太阳或展示棚主灯决定面部明暗，枪焰和场地灯的补光有总亮度上限。全息瞄具的中心点和外圈分别抗锯齿，深色衬边帮助辨认亮墙上的准星。远景战甲省略微表面纹理和屏幕深度采样。

## 第三人称动作和战甲

共享的 15 关节骨架负责动作求解。电脑对手战甲直接使用这套骨架，全部九名官方出战角色通过各自蒙皮骨架重定向。玩家动作在每秒 120 次的物理更新中求解，渲染时插值相机位置。奔跑实装全身联动动力学链（骨盆三轴波浪起伏与横向重心转移 + 180° 反相肩盆倾角平衡 + 胸盆对称反扭 + 头部自然微动稳定 + 严格对侧相锁摆臂）：常规奔跑为双手斜跨低姿八字韵律小跑（双持 0 脱手），冲刺切入单手带惯性摆枪与左臂完整 70°–108° 摆臂，瞄准或开火瞬时举枪，脚步声跟随支撑脚着地，脚底按地面高度和坡度修正。

子弹跳、二段跳、空中瞄准滑翔、蹬墙跳与翻滚按 Warframe 跑酷 2.0 节拍手工调校，支持动作间无缝取消衔接。战甲网格已随项目提供：近景 `runner.res`（72,666 面）、远景 `runner_far.res`（5,816 面，电脑对手 9 m 内切近景、超过 12 m 切远景）。内衬基于 [MakeHuman Community hm08](https://github.com/makehumancommunity/makehuman/blob/master/makehuman/data/3dobjs/base.obj) 的 `helper-tights`（[CC0](https://creativecommons.org/publicdomain/zero/1.0/)），外甲与程序化动作均为本项目独立制作。

## 开发与调试规范

- **无打扰无头调试**：日常脚本验证与调试默认仅使用 `Godot_v4.4.1-stable_win64_console.exe --path project --headless --audio-driver Dummy`，**不得擅自弹出可见的 Godot GUI / Vulkan 窗口**打断用户；确需图形设备的截图、GPU 探针或 FBX 重烘焙须提前征得用户同意。
- **纯净仓库与历史工具恢复**：仓库仅保留可直玩工程与核心文档，不提交预览图或一次性测试脚本。完整离线验证与烘焙脚本归档于轻量 Git 标签 `tools-archive` 的 `tools/` 目录，按需临时提取到系统临时目录运行并自动清理。详细指令与架构不变量见 [AGENTS.md](AGENTS.md)。

在设置中绑定已占用的键或鼠标按钮时，两个动作会自动互换，面板显示双方的新键位。支持鼠标侧键 4/5，点击 `[×]` 或监听时按 `Delete` 可清空为空（未绑定），按 Esc 取消，Tab 和滚轮保留给菜单与切枪。

## 工程入口

```text
project/
├─ shaders/                   角色、武器、场地与子弹跳特效
└─ scripts/
   ├─ main.gd                 启动与场景协调
   ├─ core/audio/             波形合成与战术音效库
   ├─ presentation/           镜头预设与截图
   ├─ player/                 移动、输入、相机与战斗
   ├─ characters/             layouts/ 骨架、materials/ 材质、rig/ 姿态、cloth/ 布料
   ├─ weapons/                definitions/ 枪械与皮肤、geometry/ 几何、vfx/ 第一人称特效
   ├─ world/                  maps/ 场馆与十张地图、prefabs/ 预制件、geometry/ 表面、vfx/ 世界特效
   └─ ui/                     scopes/ 瞄具、telemetry/ 武器与机动读数
```

运行时共 133 个 GDScript、23 个独立 `.gdshader` 和 10 个 `.gdshaderinc` 公共头文件。[combat_feedback.gd](project/scripts/player/combat_feedback.gd) 按目标区分命中、重击、爆头与击杀。[spatial_audio_pool.gd](project/scripts/core/spatial_audio_pool.gd) 管理有距离衰减的三维声源。

- [main.gd](project/scripts/main.gd) — 组织场景、对局、角色预览与视口。[反馈路由](project/scripts/core/combat_feedback_router.gd) 随切图重新绑定，[镜头预设与截图](project/scripts/presentation/capture_director.gd) 独立处理。
- [characters/rig/](project/scripts/characters/rig/) 负责下肢、持枪和展示动作。[characters/cloth/](project/scripts/characters/cloth/) 负责碰撞、旋转帧传递和轻量链条。[world/geometry/](project/scripts/world/geometry/) 负责斜坡构建和网格表面写入。
- [parkour_config.gd](project/scripts/core/parkour_config.gd) / [keybind_manager.gd](project/scripts/core/keybind_manager.gd) — 机动性、CS2 鼠标灵敏度与持久化改键。
- [parkour_maneuvers.gd](project/scripts/player/parkour_maneuvers.gd) / [wall_parkour_solver.gd](project/scripts/player/wall_parkour_solver.gd) / [ledge_mantle_solver.gd](project/scripts/player/ledge_mantle_solver.gd) — 子弹跳、滑铲、滑翔翻滚、后空翻/侧翻、贴墙蹬墙与非锁定自动翻越。
- [circuit_maps.gd](project/scripts/world/circuit_maps.gd) / [offline_round.gd](project/scripts/world/offline_round.gd) — 十张混战地图、训练场与 1v5 电脑对战。
- [avatar_layout.gd](project/scripts/characters/avatar_layout.gd) / [playable_avatar.gd](project/scripts/characters/playable_avatar.gd) — 角色骨骼拓扑、单真源投影与动作重定向。
- [fabric_motion.gd](project/scripts/characters/fabric_motion.gd) / [panel_solver.gd](project/scripts/characters/panel_solver.gd) / [xpbd_cloth.gd](project/scripts/characters/xpbd_cloth.gd) — 裙摆独立按 120 Hz 基准分片，240 Hz XPBD 子步插值采样全身与裙摆碰撞包络。
- [body_plan.gd](project/scripts/characters/body_plan.gd) / [parkour_pose.gd](project/scripts/characters/parkour_pose.gd) / [ground_stride.gd](project/scripts/characters/ground_stride.gd) / [runner_rig.gd](project/scripts/characters/runner_rig.gd) — 15 关节程序化步态、腾空转体与持枪姿势。
- [weapon_specs.gd](project/scripts/weapons/weapon_specs.gd) / [weapon_model_factory.gd](project/scripts/weapons/weapon_model_factory.gd) — 11 把武器参数与 M200-幻影等模型装配。

### 随仓资产与离线直玩完整性

本仓库已包含**全部可直接下载即玩的资产、预导入贴图缓存与便携版引擎**（全部 329 处 `res://` 引用零缺失、`114/114` 预导入缓存零孤立冗余，零外部网络或本机环境依赖）：
- **便携引擎与启动器**：[启动试玩.bat](启动试玩.bat)、[打开Godot编辑器.bat](打开Godot编辑器.bat) 与 `tools/godot/Godot_v4.4.1-stable_win64.exe.zip`（含 GUI 与无头控制台双可执行文件，首次双击自动解压到工作区内）。
- **角色资产**：9 名全官方出战角色完整模型（18 个烘焙 `_play.res`/`_detail.res` + 纳西妲 FBX + 阿哈/刻晴 GLB + 9 名角色全套高清贴图与校准 Face SDF），以及电脑对手战甲（`runner.res` / `runner_far.res`）。
- **武器与第一人称装备**：11 把武器与近战刀完整数据/几何，含第一/第三人称 11 个 GLB（MK-18、M870、CAR-9、刀、双瞄具、PEQ-15、泵动护木、战术手部）与 12 张武器/手部 PBR 贴图，以及 M200-幻影专属模型与着色器。
- **地图与渲染**：训练场 + 10 张竞技场地图、31 张 2K/512 PBR 场地贴图（已预导入 22 BC7 + 9 BC5）、23 个 Forward+ 着色器与 10 个公共着色器头文件。

### 近期演进

- **两档画质与 2K PBR 材质包（`1d8d00f`）**：收敛为「性能 / 满配」两档，引入 2K CC0 PBR 贴图包并去 Triplanar，升级世界坐标 UV/切线与斜坡合批。
- **第二轮批次一（`d5c8567`）**：拆分布料（`cloth/`）、战甲姿态（`rig/`）、场地几何（`world/geometry/`）、反馈路由与截图导演；修正纳西妲 RG 法线解码与双面判面、120 Hz 裙摆与 240 Hz 固定步长 XPBD 时钟、休眠静态反馈、命中停顿点按、连发不误打断近战、第一人称低顶防穿梁、四向斜坡 0% 拉伸与 22 份真 BC7 压缩（全 8 角色静置漂移均为 `0.0000 mm`）。
- **第二轮批次二（`ea70139`）**：面向未来扩容按内容拆分角色（`layouts/`、`tailoring/`、`materials/`）、武器（`definitions/`、`geometry/`）、地图与预制件（`maps/`、`prefabs/`）、特效与独立子弹跳着色器（`vfx/`、`active_slots.gd`）、无头可测固定种子音效合成（`core/audio/`）与 HUD（`scopes/`、`telemetry/`）；导航直接消费碰撞几何，新增狙击皮肤持久化、改键冲突自动互换与整组存档校验、速度线可见性门控，全量无头回归 0 失败且 22 次连续切图零节点泄漏。
