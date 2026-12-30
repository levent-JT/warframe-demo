# WARGAME  /  机动竞技场

Godot 4.4.1 · Windows x64（9800X3D + RTX 5080 高帧率基准）· Vulkan 1.4 Forward+ · 120 Hz 本地物理预测 / 面向 32-tick 云端权威服务器架构

双击 [启动试玩.bat](启动试玩.bat) 启动，首次运行会自动离线解压随仓库提供的便携版引擎。选一张地图并点击「开始混战」，或者选「自由训练场」练习。双击 [打开Godot编辑器.bat](打开Godot编辑器.bat) 查看工程；如需打包给他人试玩，双击 [构建发布包.bat](构建发布包.bat) 可导出约 `299 MB` 的独立 Windows Release 成品至 `dist/`。

> 开发者与 AI Agent 协作上下文、架构地图、布料不变量与调试规范请见 [AGENTS.md](AGENTS.md)。

## 主界面、自定义配装与角色

启动游戏后进入简洁的**四选项主菜单**（左侧操作栏 + 右侧实时 3D 角色展示棚，支持左键拖动旋转、滚轮缩放、双击复位、主/副武器切换预览与场景切换）：
- **离线模式**：快速切换当前出战配装，选择 **「01 蒙德城（原神 165 万面高清实景大地图）」** 开启 1v5 混战，或进入 **「00 自由训练场（靶场）」** 体验全部 12 把武器与跑酷。
- **配装（10 套持久化方案）**：支持自由自定义并保存 **10 套配装方案**（自动写入 `user://wargame_settings.json`），每套配装包含：
  - **出战角色**：原神（刻晴、纳西妲、芙宁娜、雷电将军、胡桃）与崩坏：星穹铁道（阿哈、流萤、卡芙卡、黄泉）共 9 名官方角色；
  - **角色属性**：机动性 `0.7–1.3×` 对应生命上限 `175–25 HP`（另加固定 `100` 护盾）；
  - **主武器与开放式武器皮肤**：9 把主武器任选，支持 Drop-In 武器皮肤切换（内置 `AWP · CF M200-幻影`、`M4 · 曜金战术` 与 `长匕首 · 绯莲` 示例，**任何协作者都可按 [武器皮肤开发指南](project/skins/weapons/README.md) 独立新建皮肤目录零冲突提 MR**）与 4 款三角洲行动一倍镜；
  - **副武器（手枪 / 近战二选一）**：3 把手枪（沙漠之鹰 / 弗里斯 / 格洛克）与可扩展近战武器（首发上线 **长匕首 `long_dagger` · 战术长刃**）共享副武器槽位——选近战时按 `E`、`2` 或滚轮均可出刃，选枪械副武器时按 `E` 自动使用手持枪械 **枪托近战**（固定 50 伤、半范围、双倍僵直、更短空中突进）；支持展示棚「主武器 / 副武器（或副·近战）」实时 3D 预览与完整皮肤切换。
- **配置**：统一收纳全部 **画面**（性能/满配画质、65°–120° 视野、一倍镜）、**灵敏度**（CS2 鼠标灵敏度、开镜倍率、自动冲刺）、**声音**（主音量、音效音量、静音与试听）与 **按键**（全键盘/鼠标侧键改键与清空）。
- **在线模式**：预留入口（当前版本暂未开放）。

外观不改变碰撞体、弹道或基础数值，第一人称沿用独立武器与战术手部模型，电脑对手固定使用战甲。

| 角色（作品） | 性能档三角面 | 满配档三角面 | 蒙皮关节 | 布料与头发物理拓扑 |
|---|---:|---:|---:|---|
| 刻晴（原神 · 默认） | 19,979 | 79,916 | 148 | `16×4` 百褶裙 + 统一 `3×5` 开放二维莲瓣披风 + 4 束分层双马尾 + 独立双侧 5 节腰带 |
| 纳西妲（原神） | 30,591 | 119,292 | 133 | 非对称前短后长 `16×4` 莲瓣钟形裙 + `5×5` 叶翼披风（16 气动面片）+ 6 节侧马尾 + 冠部防穿地与专属站姿 |
| 芙宁娜（原神） | 33,542 | 134,168 | 147 | `16×4` 礼服腰摆 + 独立双侧 `2×6` 枫丹燕尾 + 4 束分层 240 Hz XPBD 垂地长发 + 8 指握把 + 3D 校准 Face SDF |
| 雷电将军（原神） | 22,573 | 90,292 | 138 | `16×4` 和风裙摆 + 独立双侧 `2×6` 垂摆流苏 + 统一中央 7 节麻花辫（含发带）+ 双侧 4 节鬓发 + 8 指握把 + 3D 校准 Face SDF |
| 胡桃（原神） | 23,944 | 95,776 | 147 | `16×4` 往生堂衣摆 + 独立双侧 `2×6` 双燕尾衣摆 + 4 束独立壳体双马尾 + 8 指握把 + 3D 校准 Face SDF |
| 阿哈（崩铁 · 欢愉星神） | 57,941 | 231,764 | 179 | `16×4` 蓬蓬短裙 + 独立 `2×6` 左右燕尾 + `2×5` 后蓬 + 5 节双侧丝带 + 6 束分层长发 |
| 流萤（崩铁） | 37,117 | 148,468 | 143 | `16×4` 独立百褶短裙 + 胸骨锚定独立双侧 `2×5` 蝶翼后摆 + 4 束分层银发 + 8 指握把 + 3D 校准 Face SDF |
| 卡芙卡（崩铁） | 23,314 | 93,256 | 76 | `5×5` 披肩大衣内外层统一二维布片（16 气动面片）+ 4 束分层酒红长发 + 双侧长刘海 + 8 指握把 + 3D 校准 Face SDF |
| 黄泉（崩铁） | 40,318 | 161,272 | 147 | `16×4` 不对称腰裙 + 独立双侧 `2×6` 长衣摆（内外层同步）+ 4 束分层长紫发 + 8 指握把 + 3D 校准 Face SDF |

### 造型来源与布料物理

- **模型资产**：全部 9 名出战角色均为官方原版建模资产——刻晴与纳西妲取自项目内 [刻晴 GLB](project/assets/genshin/keqing/keqing.glb) 与 [纳西妲 FBX](project/assets/models/Avatar_Loli_Catalyst_Nahida.fbx)；阿哈由官方 PMX 重构并配专属 [hsr_aha_toon.gdshader](project/shaders/hsr_aha_toon.gdshader)；流萤、卡芙卡、黄泉、芙宁娜、雷电将军、胡桃由官方 MMD `.pmx` 离线烘焙为 `_play.res` / `_detail.res`（含 `CUSTOM0` 平滑描边法线、官方眨眼向量与校准 Face SDF），搭配通用 Forward+ 赛璐璐着色器 [official_toon.gdshader](project/shaders/official_toon.gdshader)。角色及贴图版权归 HoYoverse / miHoYo 所有，仅作学习与同人演示用途。
- **次世代头发与布料仿真**：全部九名官方角色的裙摆/下摆由 [16 列 × 4 行周期性 PBD 布料网格](project/scripts/characters/panel_solver.gd) 驱动，所有长发、飘带、燕尾与披风由 [240 Hz 动量守恒 XPBD 求解器](project/scripts/characters/xpbd_cloth.gd) 与 [fabric_motion.gd](project/scripts/characters/fabric_motion.gd) 驱动——支持根稳梢柔刚度/阻尼梯度、每束发丝与燕尾独立相移与风阻方差（多缕自然分束不粘板）、二倍频 Strouhal 涡街波、跑酷气浪脉冲与着陆径向绽放（子弹跳/二段跳/蹬墙/落地/Aim Glide 悬空上升气流）、蒙德城实时滚动微风场（[mondstadt_ambient.gd](project/scripts/world/maps/mondstadt_ambient.gd)）、外层披风与内层裙摆实时分离、子步无关布片法线平滑、以及全 9 角色静置零漂移休眠（`0.0000 mm`）。
- **GPU 高频微颤、贴体防穿插与次世代发丝/丝绸着色**：[顶点着色器](project/shaders/garment_fit.gdshaderinc) 通过全局 `cloth_flutter` 在碰撞投影前驱动主体/描边/边缘光三通道完全锁定的高频发梢与裙梢丝绸微颤，再结合 [贴墙检测](project/scripts/characters/garment_obstacles.gd) 对躯干、四肢、武器、地面和附近墙体做防穿插修正；全 9 名角色着色器（`official_toon` / `hsr_aha_toon` / `keqing_toon` / `toon_common`）实装实时形变发束切向双叶 Kajiya-Kay 天使环、阳光逆光发丝透光晕、掠角丝绒/缎面高光、深褶皱 AO 阴影与 GPU 微颤法线偏折。第一人称和对手战甲跳过该查询。

## 对局

默认使用第三人称肩后视角。离线混战有 1 名玩家和 5 名电脑对手，六方各自计分。每次淘汰得 1 分，先拿到 15 分获胜。采用 **100 生命 + 100 护盾** 战斗模型（标准 200 EHP，护盾优先承伤，脱战 5 秒后按 30/秒 匀速恢复；击杀目标立即将生命回满，护盾保持独立恢复节奏）。竞技对局中按 `1` / `2` 或滚轮在出战配装的**主武器 / 副武器**间切换；**阵亡后弹出自定义配装复活界面**，冷却 3 秒期间可随时挑选任意 10 套已保存配装，冷却结束点击按钮或按 `Space` 即刻以所选配装满状态复活（附 1.6 秒出生保护）。电脑对手会寻找目标、沿地面寻路、横移和射击。暂未接入网络联机。

按 `Esc` 查看得分和地图菜单。选其他地图并点击「结束本局并切图」会清空本局分数，按 `Esc` 直接返回当前对局。训练场保留五个训练区和十个角色靶。

| 地图 | 玩法与精度 |
|---|---|
| **00 自由训练场（靶场）** | 5 个标准跑酷与射击训练区 + 10 个固定/移动角色靶，全 12 把武器随时试枪与打断练习 |
| **01 蒙德城（高清复原版）** | **165 万三角面原神官方原版高清全城**（49 张 2K/1K VRAM 官方贴图 + 8 分区实心精准碰撞 + 7 座实时旋转风车 + 动态微风花草松树 + 喷泉/风神像水池与果酒湖水体 + 远景天空岛 Celestia 与提瓦特群山）：正门广场、果酒湖大桥、喷泉广场、炼金台与商业街、西风骑士团、风神像广场与西风大教堂全高程立体跑酷与 1v5 混战 |

## 操作

| 默认输入 | 动作 |
|---|---|
| `WASD` · `Shift` · `V` | 移动、冲刺、切换自动冲刺 |
| `Alt` · `C` | 按住蹲下 / 地面滑铲 / **空中滑铲（飞踢前冲，触地无缝转滑铲）**、切换蹲姿 |
| `Space` | 跳跃、二段跳。贴墙按住可连续蹬墙 |
| `蹲下/滑铲 + Space` | **子弹跳**（支持地面蹲下、地面滑铲及空中滑铲期间按跳触发，`0.45s` 内置重触发 CD 防贴地连刷）。地面子弹跳保留二段跳；普通起跳后空中二段跳与空中子弹跳共享 1 次空中跳名额；地面深度低头转为垂直起跳，空中低头沿准星俯冲 |
| `Ctrl` | **翻滚 / 后空翻 / 侧翻**（全翻滚享 75% 减伤并打断换弹与开镜；地面连滚无额外冷却，空中严格每滞空段 1 次并由二段跳/蹬墙/落地刷新）。地面 `右键 + S + 翻滚` 或空中 `S + 翻滚`（无需右键）触发带离地弧线的 **后空翻（Backspring）**；`右键 + A/D + 翻滚` 为 **侧翻（Sidespring）**；空中按住右键接翻滚为 **滑翔翻滚（Glide-Roll）**；翻滚尾段按蹲无缝转滑铲 |
| `F` · `Q` | 第一与第三人称切换、左右换肩 |
| `左键` · `右键` · `R` | 开火（瞬时打断近战）、瞄准、换弹（子弹跳不打断换弹但打断开镜；翻滚同时打断换弹与开镜）。空中右键 **Aim Glide 悬空滑翔（3.0s，平滑抑制上升初速并缓降，支持换弹期滑翔）** 与 **贴墙吸附（6.0s，共享滞空池）** |
| `E` | **近战 / 枪托近战**：副武器选 **长匕首** 时使用完整 Warframe 近战（软吸附三连斩、真滑铲/空滑 360° 旋风斩、**空中定向双段斩**并支持 Aim Glide 滑翔挥刀、**贴墙高速飞扑斩**、俯视 `<= -38°` 定向空中下砸与 0ms Slam Cancel）；副武器选 **手枪** 时自动使用当前手持枪械的 **枪托近战**（固定 `50` 伤、`0.5×` 范围、`2.0×` 僵直、空中与贴墙前进距离明显更短，不掏刀）；开火与地面开镜瞬时切回射击 |
| `1`–`9`、`0`、`-`、`=` · 滚轮 | 训练场选择全 12 把枪械；竞技场按 `1` / `2` 或滚轮在主武器与副武器（手枪或近战拔刀）间快速切换 |
| `Tab` · `Esc` | 移动、瞄准、一倍镜与自定义键位设置（含鼠标侧键，支持清空不绑定为空）、暂停与地图菜单 |
| `Backspace` | 在自由训练场返回出生点 |

**机动性**默认 `1.0`，在 `Tab` 的「移动与瞄准」页按 `0.1` 一档调整，范围 **`0.7–1.3`**。每提高 `0.1` 机动减少 `25` 生命上限，每降低 `0.1` 增加 `25` 生命上限（`0.7 → 175 HP` … `1.0 → 100 HP` … `1.3 → 25 HP`，另加固定 100 护盾）。机动比例对标 Warframe Conclave 设计：1:1 线性缩放子弹跳（基准 `21 m/s`）、地面/空中滑铲初速（`15.2 / 14.0 m/s`）、翻滚与蹬墙跳并反比缩放滑铲摩擦，基础奔跑温和缩放；起步推方向按 `Alt` 即可滑铲，空中按 `Alt` 触发飞踢空中滑铲并支持期间按 `Space` 衔接空中子弹跳或按 `E` 衔接空中旋风斩，子弹跳附带 3 m 气浪推力；靠近可站立台沿自动平滑翻越并支持撑台跳/撑台滚，对墙互蹬 0 ms 冷却且横向蹬墙随抬头仰角爬升。鼠标灵敏度采用 **CS2 标准**（`m_yaw = 0.022°/count`），垂直基准 FOV 支持 **`65°–120°`**（默认 `74°`）。设置保存到 `user://wargame_settings.json`（由启动脚本定位到 `tools/godot/appdata/`）。

近战命中停顿期间可以点按开火，恢复时会优先处理射击。下砸预览按角色胶囊扫掠，出招后锁定方向。重击与爆头使用不同提示，敌方枪声和弹着声按世界位置播放。按 `V` 切换自动冲刺也会保存设置。

## 武器

旧武器库已全部删除并重做为 **12 把固定数值平衡武器（9 主武器 + 3 副武器）**（暂不提供霰弹枪与激光武器）：
- **统一伤害与弹道**：伤害打盾与打血 1:1 不区分且无衰减失真；全默认武器参考《守望先锋》极低后坐力（仅 **格洛克** 三连发具备真实上跳后坐力）；全武器**腰射具有动态散射**（移动/滞空/连发扩张，下蹲 `0.78×`），**开镜必定精准（`0.0 rad` 零散射）**。
- **光学瞄具**：AWP 与巴雷特配备严格 `3.0×` 光学倍率狙击镜（AWP 支持切换经典 / CF M200-幻影皮肤）；M4 / AK / WSP / 拉特龙支持 4 款仿《三角洲行动》热门一倍镜（**全景红点 / 全息二型 / Osight 微型 / Cobra 准直**）。

| 键位 | 类别 | 武器 | 模式 | 射速 / 周期 | 单发伤害 | 弹匣 | 换弹 | 特色机制 |
|---|---|---|---|---|---:|---:|---:|---|
| `1` | 主 · 狙击 | **AWP** | 点射 | 拉栓 `0.5s`（120 RPM） | `175` | `5` | `3.0s` | 真 `3.0×` 瞄准镜，可选经典 / M200-幻影皮肤 |
| `2` | 主 · 狙击 | **巴雷特** | 点射 | 无拉栓 `210` RPM | `125` | `8` | `4.0s` | 真 `3.0×` 瞄准镜，半自动连发反器材狙击 |
| `3` | 主 · 步枪 | **M4**（默认） | 连射 | `600` RPM | `35` | `35` | `2.0s` | OW 极低后坐力主力步枪，可选 4 款 1× 瞄具 |
| `4` | 主 · 步枪 | **AK** | 连射 | `450` RPM | `45` | `30` | `2.0s` | 高单发重型步枪，可选 4 款 1× 瞄具 |
| `5` | 主 · 微冲 | **WSP** | 连射 | `800` RPM | `30` | `50` | `2.5s` | 大弹匣高射速战术微冲，可选 4 款 1× 瞄具 |
| `6` | 主 · 特殊步枪 | **圣装丧钟** | 点射→全自动 | `300` RPM（5.0 rps） | `45` | `1` | `2.0s` | 100% 复刻 WF：爆头触发 2.0s 丧钟（全自动 + 无限弹药 + 每层 +0.5× 爆头倍率，最高 3 层至 3.5×）+ `2.0×` 瞄具 |
| `7` | 主 · 特殊步枪 | **拉特龙** | 点射 | `250.2` RPM（4.17 rps） | `70` | `15` | `2.4s` | 100% 复刻 WF 数值（2.0× 爆头倍率、1.5× 精准倍率），可选 1× 瞄具 |
| `8` | 主 · 弓箭 | **复合战弓** | 蓄力释放 | 最长拉弓 `2.5s` | `50–300` | `10` | `1.5s` | 默认 `50` 伤，每拉 `0.5s` 增加 `50` 伤（`50/100/150/200/250/300`） |
| `9` | 主 · 自瞄 | **智慧手枪** | 点射 | `300` RPM | `10` | `25` | `3.0s` | 自动锁定并瞄准 `50m` 内相机视野中最近无遮挡敌人 |
| `0` | 副武器 | **沙漠之鹰** | 点射 | `260` RPM | `75` | `7` | `2.5s` | 高单发精准手枪 |
| `-` | 副武器 | **弗里斯** | 全自动 | `600` RPM | `20` | `50` | `2.0s` | 大容量全自动手枪 |
| `=` | 副武器 | **格洛克** | 三连发 | `540` RPM | `35` | `24` | `3.0s` | 唯一带真实上跳与横摆后坐力的三连发手枪 |
| `2` / `E` | 副 · 近战 | **长匕首**（首发） | 战术长刃 | 连段 `0.21–0.27s` | `55/65/95` | — | — | 占副武器位；滑铲旋风 `95` · 空中定向双斩 `70` · 贴墙飞扑斩 `115` · 定向下砸 `135`（`5.4–6.8m` 冲击波） |
| `E` | 副为手枪 | **枪托近战**（兜底） | 持枪砸击 | 连段 `0.42–0.54s` | 固定 `50` | — | — | 副武器带手枪时触发，不掏刀；全招式固定 `50` 伤、`0.5×` 范围（砸地 `2.7–3.4m`）、`2.0×` 硬直与更短空中位移 |

## 画质与 2K 高清地图材质包

在开局界面或 `Esc` 菜单可在两档画质间一键切换，选项随配置持久化保存（配置版本 `graphics_schema=2`，旧值 0/1 保持含义，2/3 迁移到满配）：

- **性能档**：`100%` 原生清晰渲染比例 + `FXAA`（关闭高开销的 MSAA / SSAO / SSIL / Bloom）、`2048` 2-split 阴影（`72 m`）、角色流畅网格（`*_play.res`）。借助下方 2K 高清 PBR 材质包内置的法线与烘焙 AO，关闭重度屏幕空间特效后依然保持清晰立体感与极高帧率。
- **满配档（默认）**：`133%` 超采样渲染 + `4× MSAA + FXAA`、`8192` 4-split 高精度柔影（`140 m`）、高质量 `SSAO` + `SSIL` 实时间接光、辉光 Bloom、角色高精网格（`*_detail.res`，最高 23 万面）、第一人称武器视口同步开启 `4× MSAA`。

HUD 始终保持窗口原生分辨率，第三人称自动停用独立武器视口。

**地图材质与合批**　场地使用 20 张 2K 颜色和 ARM 贴图、9 张 2K OpenGL 法线及 2 张 512×512 箭头贴图。Windows Forward+ 重导入目标为颜色、ARM 和箭头 BC7，法线 BC5，均使用 Mipmaps。各地图独立创建 `StandardMaterial3D`，多个材质槽共用同一张 ORM 贴图（R 为 AO，G 为粗糙度，B 为金属度），实际采样次数由渲染器决定。钢构件保留 AO 和法线，暗钢、钢、金属包边分别使用 0.38、0.35、0.32 的固定粗糙度。

[MeshBatcher](project/scripts/world/mesh_batcher.gd) 在建图时生成 UV 和正交切线。斜坡按真实坡长展开，圆柱侧面按弧长和高度展开，顶盖独立投影。训练场与十张竞技地图共享贴图资源，主题色仅调整当前地图的材质。

角色描边随距离和分辨率调整。发丝高光跟随头部转动，布料褶皱会改变缎面反光。太阳或展示棚主灯决定面部明暗，枪焰和场地灯的补光有总亮度上限。全息瞄具的中心点和外圈分别抗锯齿，深色衬边帮助辨认亮墙上的准星。远景战甲省略微表面纹理和屏幕深度采样。

## 第三人称动作和战甲

共享的 15 关节骨架负责动作求解，全部九名官方出战角色通过解析 2-Bone 腿部与手臂 IK 重定向（骨长零拉伸、全角色布料静置 `0.0000 mm` 零漂移）。全套移动与动作对标 **Warframe Parkour 2.0 + Conclave PvP** 逐帧重做：
- **地面奔跑与 3P 自由面向**：非瞄准/非开火时角色身体平滑朝向行进方向并随转弯动态向心压弯，开镜/开火瞬时锁定准星；采用真实运动学步频、三关节充分伸展蹬地、正向 Trendelenburg 骨盆/肩部反相平衡、高折腿抬膝步态、无死区 `Idle → 双持低姿跑 → 单手冲刺` 平滑过渡、起跑前倾/急停制动惯性与贴地零滑步蹲走。
- **全套跑酷逐帧动作**：地面与空中双子弹跳精准 `360°` 螺旋钻、紧凑抱膝二段跳前空翻、忍者跪滑滑铲与飞踢空中滑铲、45° 对角战术后滚/三段反弓滞空后空翻/纯横向桶滚侧翻、失重悬浮 Aim Glide、节奏蹬墙跳、左手真实撑台越顶的自动翻越 Mantle 与经典左手拍地三点跪姿重落地；所有动作与 3P 镜头支持连段无缝取消衔接。

战甲网格已随项目提供：近景 `runner.res`（72,666 面）、远景 `runner_far.res`（5,816 面，电脑对手 9 m 内切近景、超过 12 m 切远景）。内衬基于 [MakeHuman Community hm08](https://github.com/makehumancommunity/makehuman/blob/master/makehuman/data/3dobjs/base.obj) 的 `helper-tights`（[CC0](https://creativecommons.org/publicdomain/zero/1.0/)），外甲与程序化动作均为本项目独立制作。

## 开发与调试规范

- **无打扰无头调试**：日常脚本验证与调试默认仅使用 `Godot_v4.4.1-stable_win64_console.exe --path project --headless --audio-driver Dummy`，**不得擅自弹出可见的 Godot GUI / Vulkan 窗口**打断用户；确需图形设备的截图、GPU 探针或 FBX 重烘焙须提前征得用户同意。
- **纯净仓库与历史工具恢复**：仓库仅保留可直玩工程与核心文档，不提交预览图或一次性测试脚本。完整离线验证与烘焙脚本归档于轻量 Git 标签 `tools-archive` 的 `tools/` 目录，按需临时提取到系统临时目录运行并自动清理。详细指令与架构不变量见 [AGENTS.md](AGENTS.md)。

在设置中绑定已占用的键或鼠标按钮时，两个动作会自动互换，面板显示双方的新键位。支持鼠标侧键 4/5，点击 `[×]` 或监听时按 `Delete` 可清空为空（未绑定），按 Esc 取消，Tab 和滚轮保留给菜单与切枪。

### 开放式武器皮肤协作（零冲突 MR）

项目内置目录即插件（Drop-In）武器皮肤机制，覆盖全部 12 把枪械与近战武器，支持 **L1 纯 JSON 换色与枪焰/曳光/刀光配色**、**L2 自定义着色器与贴图**、**L3 自定义程序化网格或外部 GLB 模型**。新增皮肤只需在 `project/skins/weapons/<weapon_id>/<skin_id>/` 放入 `skin.json`（及可选资源），**不修改任何公共代码文件**即可自动出现在配装菜单并同步 1P/3P/展示棚。详细字段、坐标系规范、三档复制即用模板与无头自检命令见 **[project/skins/weapons/README.md](project/skins/weapons/README.md)**。

## 工程入口

```text
project/
├─ skins/weapons/             开放式 Drop-In 武器皮肤目录（<weapon_id>/<skin_id>/skin.json）与开发指南
├─ shaders/                   角色、武器、场地与子弹跳特效
└─ scripts/
   ├─ main.gd                 启动与场景协调
   ├─ core/audio/             波形合成与战术音效库
   ├─ presentation/           镜头预设与截图
   ├─ player/                 移动、输入、相机与战斗
   ├─ characters/             layouts/ 骨架、materials/ 材质、rig/ 姿态、cloth/ 布料
   ├─ weapons/                definitions/ 枪械与皮肤、geometry/ 几何、vfx/ 第一人称特效
   ├─ world/                  maps/ 高清蒙德城与环境动画、prefabs/ 预制件、geometry/ 表面、vfx/ 世界特效
   └─ ui/                     settings/ 配置分项、scopes/ 瞄具、telemetry/ 武器与机动读数
```

运行时共 149 个高内聚 GDScript、27 个独立 `.gdshader` 和 10 个 `.gdshaderinc` 公共头文件（核心模块围绕未来 **Linux 云端 32-tick 权威服务器 / 最多 12 人联机** 解耦拆分，详见 [AGENTS.md](AGENTS.md)）。[combat_feedback.gd](project/scripts/player/combat_feedback.gd) 按目标区分命中、重击、爆头与击杀。[spatial_audio_pool.gd](project/scripts/core/spatial_audio_pool.gd) 管理有距离衰减的三维声源。

- [main.gd](project/scripts/main.gd) — 组织场景、对局、角色预览与视口。[反馈路由](project/scripts/core/combat_feedback_router.gd) 随切图重新绑定，[镜头预设与截图](project/scripts/presentation/capture_director.gd) 独立处理。
- [health_shield_component.gd](project/scripts/core/health_shield_component.gd) / [settings_store.gd](project/scripts/core/settings_store.gd) / [player_input_frame.gd](project/scripts/player/player_input_frame.gd) — 全实体统一血盾组件、持久化存储与面向 32-tick 联机的可序列化输入指令帧。
- [characters/rig/](project/scripts/characters/rig/) 负责自由奔跑面向、核心姿态求解、下肢、持枪、可扩展近战动作库与展示动作。[characters/cloth/](project/scripts/characters/cloth/) 负责碰撞、旋转帧传递和轻量链条。[world/geometry/](project/scripts/world/geometry/) 负责斜坡构建和网格表面写入。
- [parkour_config.gd](project/scripts/core/parkour_config.gd) / [keybind_manager.gd](project/scripts/core/keybind_manager.gd) — 机动性、CS2 鼠标灵敏度与改键映射。
- [ground_slide_solver.gd](project/scripts/player/ground_slide_solver.gd) / [air_control_solver.gd](project/scripts/player/air_control_solver.gd) / [parkour_maneuvers.gd](project/scripts/player/parkour_maneuvers.gd) / [wall_parkour_solver.gd](project/scripts/player/wall_parkour_solver.gd) / [ledge_mantle_solver.gd](project/scripts/player/ledge_mantle_solver.gd) / [action_cancel_policy.gd](project/scripts/player/action_cancel_policy.gd) — 地面滑铲、空中滑翔、子弹跳、翻滚、贴墙蹬墙、非锁定自动翻越与统一动作打断策略。
- [circuit_maps.gd](project/scripts/world/circuit_maps.gd) / [offline_round.gd](project/scripts/world/offline_round.gd) — `MapSpec` 注册表（靶场 + 高清蒙德城）与离线 1v5 电脑对战。
- [avatar_layout.gd](project/scripts/characters/avatar_layout.gd) / [playable_avatar.gd](project/scripts/characters/playable_avatar.gd) / [avatar_shader_driver.gd](project/scripts/characters/avatar_shader_driver.gd) — 角色骨骼拓扑、单真源投影、动作重定向与 GPU 着色参数驱动。
- [fabric_motion.gd](project/scripts/characters/fabric_motion.gd) / [panel_solver.gd](project/scripts/characters/panel_solver.gd) / [xpbd_cloth.gd](project/scripts/characters/xpbd_cloth.gd) — 裙摆独立按 120 Hz 基准分片，240 Hz XPBD 子步插值采样全身与裙摆碰撞包络。
- [body_plan.gd](project/scripts/characters/body_plan.gd) / [parkour_pose.gd](project/scripts/characters/parkour_pose.gd) / [ground_stride.gd](project/scripts/characters/ground_stride.gd) / [runner_rig.gd](project/scripts/characters/runner_rig.gd) — 15 关节程序化步态、腾空转体与持枪姿势。
- [weapon_specs.gd](project/scripts/weapons/weapon_specs.gd) / [weapon_model_factory.gd](project/scripts/weapons/weapon_model_factory.gd) — 12 把重做武器参数、模型装配与皮肤管理。

### 随仓资产与离线直玩完整性

本仓库已包含**全部可直接下载即玩的资产、预导入贴图缓存与便携版引擎**（全部 215 处去重 `res://` 引用零缺失、`117/117` 预导入缓存零孤立冗余，零外部网络或本机环境依赖）：
- **便携引擎与启动器**：[启动试玩.bat](启动试玩.bat)、[打开Godot编辑器.bat](打开Godot编辑器.bat) 与 `tools/godot/Godot_v4.4.1-stable_win64.exe.zip`（含 GUI 与无头控制台双可执行文件，首次双击自动解压到工作区内）。
- **角色资产**：9 名全官方出战角色完整模型（18 个烘焙 `_play.res`/`_detail.res` + 纳西妲 FBX + 阿哈/刻晴 GLB + 9 名角色全套高清贴图与校准 Face SDF），以及电脑对手战甲（`runner.res` / `runner_far.res`）。
- **武器与第一人称装备**：12 把重做武器与近战刀完整数据/程序化几何，含第一/第三人称 9 个 GLB（M4、WSP、刀、双瞄具、PEQ-15、战术手部）与 12 张武器/手部 PBR 贴图，以及 AWP M200-幻影专属模型与着色器。
- **地图与渲染**：自由训练场（靶场）+ **165 万三角面高清蒙德城**（8 分区实心块 + 4 植被/水体带 + 7 官方风车 + 49 张官方 2K/1K VRAM 贴图 + 天空岛与提瓦特远景）、31 张 2K/512 靶场 PBR 贴图（已预导入 22 BC7 + 9 BC5）、27 个 Forward+ 着色器与 10 个公共着色器头文件。

### 近期演进

- **两档画质与 2K PBR 材质包（`1d8d00f`）**：收敛为「性能 / 满配」两档，引入 2K CC0 PBR 贴图包并去 Triplanar，升级世界坐标 UV/切线与斜坡合批。
- **第二轮批次一（`d5c8567`）**：拆分布料（`cloth/`）、战甲姿态（`rig/`）、场地几何（`world/geometry/`）、反馈路由与截图导演；修正纳西妲 RG 法线解码与双面判面、120 Hz 裙摆与 240 Hz 固定步长 XPBD 时钟、休眠静态反馈、命中停顿点按、连发不误打断近战、第一人称低顶防穿梁、四向斜坡 0% 拉伸与 22 份真 BC7 压缩（全 8 角色静置漂移均为 `0.0000 mm`）。
- **第二轮批次二（`ea70139`）**：面向未来扩容按内容拆分角色（`layouts/`、`tailoring/`、`materials/`）、武器（`definitions/`、`geometry/`）、地图与预制件（`maps/`、`prefabs/`）、特效与独立子弹跳着色器（`vfx/`、`active_slots.gd`）、无头可测固定种子音效合成（`core/audio/`）与 HUD（`scopes/`、`telemetry/`）；导航直接消费碰撞几何，新增狙击皮肤持久化、改键冲突自动互换与整组存档校验、速度线可见性门控，全量无头回归 0 失败且 22 次连续切图零节点泄漏。
