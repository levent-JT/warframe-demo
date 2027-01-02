# WARGAME — 项目上下文与 Agent 协作手册

> 本文档是仓库的持久化工程上下文与协作规范。任何新会话或外部 Agent（Antigravity / Codex / Qoder / DSH 等）在改动代码、调试或推送前，均应先阅读本文档，并在重大变更后同步维护。

## 1. 协作与调试硬规则（最高优先级）

1. **窗口调试与清理**
   - 日常调试、脚本验证、回归测试、语法与资源检查默认使用无头静音模式。
     ```powershell
     & ".\tools\godot\Godot_v4.4.1-stable_win64_console.exe" --path project --headless --audio-driver Dummy ...
     ```
   - 项目已长期授权按需启动可见的 Godot GUI 和 Vulkan 窗口，无需逐次征得用户同意。图形调试默认使用 `--audio-driver Dummy`。
   - 视觉截图和录屏、GPU 碰撞探针 `--gpu-contacts`、贴墙像素检查、图形基准或读取 FBX 眼部 BlendShape 等均可直接使用真实图形设备。完成后关闭本次启动的窗口和进程，清理临时文件，保留用户原有会话。

2. **仓库洁净与零残留原则**
   - 本仓库定位为「克隆/下载后双击即玩」的干净工程。**严禁提交**预览截图或录屏（`.jpg`/`.png`/`.mjpg`/`.mp4`）、一次性排查/验证脚本、临时日志或中间产物。
   - 临时提取或编写的辅助脚本必须落盘在系统临时目录（`%TEMP%`），并在 `try { ... } finally { Remove-Item -Force }` 中用完即删。提交前确保 `git status --short` 仅包含预期变更。

3. **环境变量与便携引擎隔离红线**
   - 运行便携版 Godot 时，**仅重定向** `APPDATA` 与 `LOCALAPPDATA` 至工作区内的 `tools/godot/appdata` 与 `tools/godot/localappdata`（与 `启动试玩.bat` 保持一致）。
   - **严禁将 `USERPROFILE` 覆盖指向 `tools/godot`**，否则 Git/Shell 或其他本机工具会在 `tools/godot/` 下生成 `.bashrc`、`.git-ai`、`.copilot`、`.vscode` 等污染目录甚至拉起常驻进程。

4. **工作区边界与直玩完整性**
   - 所有下载的依赖、素材、模型、工具链必须严格限制在当前工作区目录内，便于整包清理或直接分发。
   - 保持根目录 [启动试玩.bat](启动试玩.bat)、[打开Godot编辑器.bat](打开Godot编辑器.bat) 与 `tools/godot/Godot_v4.4.1-stable_win64.exe.zip` 离线首次自动解压启动链路完整可用。

5. **上下文文档同步维护**
   - 每当发生架构调整、角色/布料拓扑升级、武器增删、核心键位/参数变更或新增协作约束时，必须同步更新本文件（`AGENTS.md`）与 [README.md](README.md) 并推送至远端 `origin/main`。

---

## 2. 项目定位、运行环境与核心手感基准

- **目标定位**：Warframe Parkour 2.0 机动体系（滑铲、子弹跳、二段跳、空中翻滚、空中瞄准滑翔、蹬墙跳/贴墙吸附、近战连斩/旋风斩/下砸及随时打断）结合干净明快的现代化竞技场画风（参考 THE FINALS / Fortnite）与二次元高精角色。
  - **客户端算力基准与零视觉降级红线**：目标客户端运行平台为高帧率 Windows x64 桌面端（**9800X3D + RTX 5080**），性能充裕；**严禁为省开销擅自降级任何角色/布料/贴图/阴影/着色器视觉表现**（如降 240 Hz XPBD、减发丝/描边/高光、降画质超采等），仅允许在视觉 100% 等价的前提下做纯代码设计级优化与解耦。
  - **云端联机架构设计根基（32-tick 权威服务器）**：联机版目标部署在 **Linux 云端权威服务器，固定仿真频率 `32 tick/s`（`31.25 ms/tick`），单局上限 `12` 人，大尺度地图、纯枪战 + 跑酷无复杂英雄技能**。一切核心移动、输入采样、命中/血盾状态与对局规则的模块边界，均需面向「客户端 240 Hz 本地预测/渲染表现 ↔ 云端 32-tick 权威仿真与状态回滚对账」进行解耦（见 §3.2）。
- **远程仓库**：`https://github.com/levent-JT/warframe-demo`（分支 `main`）。
- **引擎与渲染**：
  - Godot **4.4.1 Stable**（Windows x64 便携包内置），渲染后端 **`forward_plus`（Vulkan 1.4）**，主场景 `res://scenes/main.tscn`。
  - 客户端与服务端统一使用内置 `Jolt Physics`。客户端物理更新 **240 Hz**（`physics_ticks_per_second=240`，`physics_jitter_fix=0.0`，`max_physics_steps_per_frame=16`）；`physics_interpolation=false`，仅对相机位置插值，鼠标转镜保持渲染时钟 0 延迟。
  - 两档画质（`GraphicsQuality`）：
    - **`0` 性能**：100% 原生清晰 3D 渲染比例、FXAA（关闭 MSAA 与 SSAO/SSIL/Glow）、2048 2-split 柔影（72 m）、流畅档角色网格（`*_play.res`），依然全额启用 2K VRAM 压缩（BC7/BC5）高清 PBR 地图材质包（共用 ORM 贴图，保留烘焙 AO）。
    - **`1` 满配（默认）**：133% 超采样、4× MSAA + FXAA、8192 4-split 高级柔影（140 m）、高质量 SSAO + 中等 SSIL 实时全局间接光、Screen-Blend 辉光、高精档角色网格（`*_detail.res`）、第一人称武器视口 4× MSAA。
- **用户偏好与不可擅改的默认控制**：
  - `Alt`：按住蹲下 / 地面滑铲 / 空中滑铲（`C` 切换蹲姿）；在蹲下、地面滑铲或空中滑铲期间按 `Space` 触发子弹跳（先跳后按 `Alt` 触发空中滑铲，不抢拍误触发子弹跳）；
  - `Ctrl`：翻滚（地面 / 空中 0 ms 延迟）；
  - `Space`：跳跃 / 二段跳 / 贴墙按住连续蹬墙；`Right Click`：瞄准 / 空中滑翔 / 贴墙吸附；
  - `E`：副武器为近战（长匕首、武士刀、重剑、长枪、鞭子）时，按 `E` 触发完整近战连斩 / 真滑铲旋风斩 / 空中定向双段斩（支持 Aim Glide 滑翔挥刀与防无限飞天衰减）/ 贴墙高速飞扑斩（Wall Attack）/ 定向空中下砸（`-38°` 俯角 + 按武器蓄势 65–140ms + 0ms 翻滚/子弹跳取消），且竞技场按 `2` 或滚轮可直接切刀；副武器为手枪时，按 `E` 自动以当前手持枪械执行 **枪托近战（`gun_butt`）**（固定 `50` 伤、`0.5×` 范围、`2.0×` 僵直/恢复时长与更短空中位移，不掏刀）；开火与地面开镜可瞬时切回枪械；`F` 切第三/第一人称、`Q` 左右换肩、`V` 切换自动冲刺；
  - **CS2 标准鼠标灵敏度**：`m_yaw = 0.022°/count`，垂直基准 FOV 支持 `65°–120°`（默认 `74°`，对应 16:9 原生 `106.26°` HFOV），冲刺/子弹跳 FOV 动态加成不影响腰射转向比，开镜按 `(ads_vfov / base_vfov) * cs_zoom_ratio` 平滑缩放；
  - 所有键位与参数持久化于 `user://wargame_settings.json`（即 `tools/godot/appdata/` 下），支持全键盘键、鼠标侧键（MB4/MB5）改键以及清空不绑定（`type="none"`）。

---

## 3. 代码架构与目录地图

```text
wargame/
├─ AGENTS.md                           # 本文件：项目上下文与协作规范
├─ README.md                           # 面向玩家的试玩与特性说明
├─ 启动试玩.bat / 打开Godot编辑器.bat / 构建发布包.bat  # Windows 一键离线解压启动、编辑器与轻量 Release 导出入口
├─ 启动本地服务器.bat / 启动本地单挑服务器.bat  # 蒙德城混战或潮汐站单挑，限本机回环
├─ tools/godot/
│  └─ Godot_v4.4.1-stable_win64.exe.zip # 随仓分发的便携引擎压缩包（解压后 .exe 与 appdata 已 gitignore）
└─ project/
   ├─ project.godot                    # 引擎配置（Forward+, 240 Hz, 8192 阴影）
   ├─ scenes/                          # main.tscn 与 nahida.tscn
   ├─ materials/                       # 17 个纳西妲主材质、描边与边缘光 .tres
   ├─ skins/                           # characters/ 完整角色、weapons/ 既有武器整模、optics/ 独立瞄具，各目录有 README
   ├─ assets/
   │  ├─ models/                       # 18 个官方烘焙角色 *_play.res / *_detail.res + runner.res / runner_far.res + Nahida FBX
   │  ├─ world/mondstadt/              # 原神高清蒙德城 1.65M 三角面官方 3D 城池（8 分区实心块 + 4 植被水体带 + 7 座旋转风车 + 多高程寻路 + 47 张官方 VRAM WebP 贴图 + 提瓦特远景地形）
   │  ├─ hsr/ · genshin/               # 崩铁（阿哈/流萤/卡芙卡/黄泉）与原神（刻晴/芙宁娜/雷电将军/胡桃）官方贴图、SDF 与参考资产
   │  ├─ weapons/                      # 第一/第三人称枪械、瞄具、战术手部 8 个 GLB 与 15 张 PBR 贴图
   │  └─ textures/                     # 场地 2K CC0 PBR 贴图包（textures/arena/，31 张 BC7/BC5）与纳西妲/金属 MatCap 贴图（15 张）
   ├─ shaders/                         # 32 个 Forward+ 着色器与 12 个 .gdshaderinc 头文件
   └─ scripts/                         # 233 个运行时 GDScript，按职责组织为 8 个一级目录
      ├─ main.gd / face_direction_updater.gd
      ├─ network/    (server, server_runner, server_match, server_arsenal, server_ballistics, server_hit_pose,
      │               room_protocol, combat_events, online_room, client_match, prediction, remote_runner, aim_assist)
      ├─ core/       (parkour_config, keybind_manager, cosmetic_check, cosmetic_files, cosmetic_glb, settings_store, loadout_manager, health_shield_component,
      │               tactical_audio, spatial_audio_pool, graphics_quality, combat_feedback_router, active_slots)
      │  └─ audio/   (audio_synth, report_synth, tactical_sound_bank, movement_audio, wind_ambience, wind_cue)
      ├─ presentation/ (capture_director, showcase_camera_controller)
      ├─ player/     (player_controller, player_input_buffer, player_input_frame, action_cancel_policy,
      │               parkour_movement, maneuver_priority, ground_slide_solver, air_control_solver, parkour_maneuvers, wall_parkour_solver,
      │               ledge_mantle_solver, player_camera_rig, camera_boom, ads_transition, weapon_combat, weapon_trigger, weapon_reload, beam_cycle, loadout_inventory, bow_charge_controller,
      │               smart_lock_scanner, ballistics_solver, melee_combat, combat_feedback)
      ├─ characters/ (roster, character_skins, avatar_layout, body_plan, body_profiles, combat_hit_rig, playable_avatar, avatar_shader_driver, character_registry,
      │               character_visual_rig, avatar_material_library, first_person_arm_mesh, first_person_arms,
      │               fitting_stage, runner_rig, runner_ik, runner_pose_buffer,
      │               parkour_pose, ground_stride, character_animator, character_fx,
      │               armor_foundry, fabric_motion, panel_solver, cloth_topology, xpbd_cloth, garment_obstacles,
      │               arena_rival, target_bot, damage_popup_pool)
      │  ├─ cloth/   (cloth_collision, xpbd_constraints, cloth_frame_transport, secondary_chain_solver)
      │  ├─ rig/     (runner_facing, standing_pivot, locomotion_capture, ground_contact, avatar_grip_fit, runner_pose_solver, runner_weapon_pose, ground_weapon_pose, runner_weapon_display, melee_pose_library, melee_blend, slide_spin_pose, wall_stride, rotation_release, runner_lower_body, runner_showcase)
      │  ├─ layouts/ (aha_layout, keqing_layout, nahida_layout, official_layout)
      │  └─ materials/ (keqing_material_builder, aha_material_builder, official_material_builder)
      ├─ weapons/    (weapon_specs, weapon_skin_registry, weapon_skin_manifest, optic_registry, weapon_model_factory, weapon_materials, weapon_animator, weapon_handling, melee_motion,
      │               weapon_mesh_builder, weapon_geometry, phantom_geometry, viewmodel_viewport,
      │               viewmodel_rig, first_person_grip, viewmodel_recoil_spring, viewmodel_vfx, viewmodel_vfx_assets)
      │  ├─ definitions/ (standard_weapons, special_weapons, shotguns, melee_weapons, weapon_skins)
      │  ├─ geometry/ (weapon_components, long_dagger_geometry, melee_arsenal, flexible_whip, melee_ornament, melee_forge, awp_geometry, barrett_geometry, ak_geometry,
      │  │             knell_geometry, latron_geometry, bow_geometry, smart_pistol_geometry, deagle_geometry, furis_geometry, glock_geometry,
      │  │             over_under_geometry, auto_shotgun_geometry, flux_geometry, reload_hardware,
      │  │             rifle_profiles, pistol_parts, precision_fittings, optic_fittings, optic_band, optic_model, optic_mount, carbine_fittings, wsp_fittings)
      │  └─ vfx/     (viewmodel_particles, viewmodel_muzzle, charge_beam)
      ├─ world/      (circuit_maps, circuit_theme, radar_contacts, safe_zone, wind_chant, wind_scene, offline_round, rival_ai_controller, duel_rival_controller, world_builder, arena_layout, arena_prefabs,
      │               environment_setup, pbr_material_library, arena_texture_library, signage_kit,
      │               mesh_batcher, combat_vfx_pool, combat_vfx_assets)
      │  ├─ geometry/ (arena_surface_writer, arena_ramp_builder)
      │  ├─ maps/    (mondstadt, city_navigation, city_solids, mondstadt_ambient, duel, duel_layout, duel_art)
      │  ├─ prefabs/ (skyline_prefabs, parkour_prefabs)
      │  └─ vfx/     (wind_vortex, zone_boundary, impact_effects, tracer_effects, mobility_effects, mobility_vfx_assets)
      └─ ui/         (start_overlay, online_panel, cosmetic_picker, offline_map_panel, loadout_panel, respawn_overlay, tactical_hud,
                      reticle_canvas, hud_telemetry_bar, round_display, minimap, minimap_atlas, zone_indicator, wind_indicator, tuning_panel, hud_styles)
         ├─ settings/ (graphics_settings_page, sensitivity_settings_page, audio_settings_page, keybinds_settings_page)
         ├─ scopes/ (classic_scope, phantom_scope, optic_marks)
         └─ telemetry/ (weapon_readout, mobility_readout)
```

---

### 3.1 运行时资源与状态归属

- `world/radar_contacts.gd` 仅保存槽号、最后开火时的角色世界坐标和 3 秒剩余时长。离线由 `OfflineRound` 持有并随有效物理步推进，玩家从 `WeaponCombat.shot_committed` 扣弹后触发，AI 从 `RivalAiController.fired` 触发。一次霰弹或一束激光只记一次。连发刷新，死亡清除该槽，切图及结算清空。禁止使用跟随角色的实时坐标或音效回调代替开火事件。
- `ui/minimap.gd` 与 `shaders/minimap.gdshader` 共用相机水平右向和后向，60 m 半径，20 m 网格，按水平位置投影开火点、安全区与风眼。红点在高差至少 4 m 时显示上下提示，超过半径显示方位。联机仅使用服务器确认的开火事件和本机槽号，按快照时间补偿低帧率造成的计时误差。
- `ui/minimap_atlas.gd` 按地图主题缓存静态底图，避免为 HUD 再渲染一次地图。修改场景几何时同步核对 `assets/world/minimap_city.res` 和 `minimap_range.res`。两者为带 `world_rect` 元数据的 Godot Image，+X 向右、+Z 向下，每米 4 像素。蒙德城覆盖 X −96..96、Z −152..232，包含八区建筑、喷泉和石桥。训练场覆盖 X、Z 各 −72..72，取实际掩体和坡道。潮汐站按 `duel_layout.gd` 的矩形投影在首次选图时生成 8 像素/米底图，缓存后复用，勿手工另存地图贴图。

- `core/cosmetic_files.gd` 依次扫描 `res://skins`、`user://skins` 及发布版程序旁的 `skins`。外置模型只由 `core/cosmetic_glb.gd` 读取自包含 GLB，不能从外置目录加载 Godot 资源和脚本。角色使用双档蒙皮模型，武器为静态节点和三角网格。`校验外观.bat` 调用 `-- --check-cosmetics` 做清单和模型回归。校验失败时返回非零退出码。
- `optic_registry.gd` 独立管理 1× 分划与高倍镜。`optic_scope=auto` 时跟随枪械皮肤，显式选择的预设优先。镜框和 HUD 使用相同预设，倍率来源保持为 `WeaponSpecs`。联机双方自行安装同版包，缺少时回退模板、原厂武器和默认瞄具。

- **直连房间**。`network/server.gd` 使用独立 SceneTree，32 Hz，ENet UDP 24570。默认 `--map=mondstadt` 是蒙德城混战，最多 12 人。`--map=duel` 是潮汐站单挑，最多 2 人。Windows [启动本地服务器.bat](启动本地服务器.bat) 和 [启动本地单挑服务器.bat](启动本地单挑服务器.bat) 仅监听 127.0.0.1。客户端以 240 Hz 运行，收到首个有效快照后才按 `room.map_id` 部署，取消或超时保留原局。Esc 离开，离线再次选择同图时重建 AI。双方使用当前出战配装。单挑玩家独自在场时可热身，第二人进出时重置在场玩家。配对及 15 分重开时按 `SPAWNS[0/1]` 镜像部署。
- `network/server_runner.gd` 与本地角色共用 `ParkourMovement.attach_capsule()`、`PlayerInputBuffer.push_edge()`、机动解算器和打断规则。蒙德城服务端使用移动胶囊与 `world/maps/city_solids.gd` 的八区碰撞、桥面、桥栏、桥墩、湖底和边界。后续修改桥梁保持 MeshBatcher 的碰撞开关，避免两端地图分叉。无玩家时仅轮询连接。服务端每帧最多执行 8 个物理步，独立于客户端的 16 步上限。蒙德城加入与重生都调用 `SafeZone.spawn()`，根据其他玩家的位置在圈内分散出生。
- `network/room_protocol.gd` 协议 v7。快照字节 7 从高到低为 1 位风暴、3 位地图 ID、4 位人数。`Wire.CITY` / `Wire.DUEL` 与地图注册表 ID 同步。潮汐站两人快照 186 字节，圈心字段为零，不创建风暴或安全区，拒收带风暴标志或超过 2 人的包。服务器与客户端须同步更新。通道 0 可靠传输握手、外观身份及服务器战斗事件。握手 15–203 字节，含骨架模板、主副武器、机动档和四个 1–48 字节的 ASCII ID（角色、主武器皮肤、适用瞄具、副武器皮肤）。加入时补发已有成员和未过期的最后开火点，只传位置和原始 tick，不补播枪声。通道 1 有序不可靠传输 54 字节输入和 32 Hz 全量快照。按序去重最近 8 步移动和战斗输入，连续 5 步无输入时停用按住状态，6 秒无有效包断线。快照 26 字节头部含本人血盾和回盾延时，每人 80 字节，含得分、保护、武器、换弹、近战与弓状态。12 人普通/风暴期各 986/1002 字节，满员净快照出站约 3.03 Mbps，链路和事件开销另计。更改布局或索引顺序须同步升级两端协议。
- `server_arsenal.gd` 复用扳机、弹匣、换弹、战弓、光束和近战时钟。客户端只上传输入、视角、相机位置与最近收到的快照 tick。每步所有角色移动后，`server_match.gd` 结算已提交攻击，按翻滚及出生保护处理伤害，击杀者回满生命并加 1 分。毒圈淘汰不计分。先到 15 分时宣布胜者，清分重生并保持连接。重生保护 1.6 秒，开火、挥击或命中机动攻击提前解除。服务器不接受客户端伤害、命中对象或分数。
- `server_hit_pose.gd` 从三档 BodyProfiles 和移动姿势计算头、躯干和双腿，省去服务端蒙皮与布料。高速动作存在姿态近似。远程攻击由 `server_ballistics.gd` 做世界遮挡、越肩视差、弹片合并、衰减和最多 6 步（187.5 ms）的目标回看，跨重生和断线不复用历史。近战取当前步。`aim_assist.gd` 统一智慧手枪的最近可见目标选择。远端客户端模型只供构图、准星和曳光预测。
- `combat_events.gd` 使用固定长度的服务器事件，通道 0 以保留槽号 0 作为前缀。客户端 `client_match.gd` 负责弹量校正、分数、命中反馈、远端枪声与雷达。按生命代号隔离旧状态，事件可以先于快照到达。按住 Tab 看实时得分，Esc 离房。
- `network/online_room.gd` 管理房间。客户端 `prediction.gd` 用整数相位从 240 Hz 采样到 32 Hz（交替间隔 8 步和 7 步，每 15 步发两包），按确认序号比较历史位置，保留未确认位移，沿碰撞平滑校正，大偏差直接对齐。尚未实现完整动作状态回滚重放。`remote_runner.gd` 缓冲约 2 步快照驱动第三人称骨架、衣料与脚步，无本地控制、镜头和战斗碰撞。回归应覆盖两个独立客户端、不同角色、乱序或丢包、退出重连、同图恢复离线以及 12 个模拟连接。
- 蒙德城在 `CircuitMaps.MAP_SPECS` 开启 `safe_zone`。离线 `OfflineRound` 和有人的 32 Hz 权威服务器分别推进 `world/safe_zone.gd`，客户端只用快照同步。安全区半径 34 m，圈心从喷泉广场附近出发，沿 `city_navigation.gd` 的连通 A* 网格以 1.5 m/s 在八个地标间随机移动。对局暂停和结束时停表，空房销毁。出生点通过寻路网格、地面与邻域射线、站立胶囊检测，在圈内 25 m 范围优先远离存活角色。
- 圈外按水平距离严格大于半径判定，`HealthShieldComponent.drain_health()` 按有效物理步连续扣 10 HP/s，不受翻滚、护盾和出生保护影响，保留回盾状态。离线玩家和 AI 环境死亡用 `ArenaRival.ZONE_SOURCE` 区分，不得索引计分数组或触发击杀回血。离线玩家沿用 3 秒复活选择，联机立即自动重生。客户端 `world/vfx/zone_boundary.gd` 用场景深度合成边界和外侧虚线，`ui/zone_indicator.gd` 用水平视角画方向、距离和失血警告。训练场不挂载。
- `world/wind_chant.gd` 由离线 `OfflineRound` 或有人的服务器推进，每隔 300–600 秒在蒙德城触发，按两次预警开始的间隔计时。毒圈开启时，`storm_site()` 在预计 11 秒后圈心附近 12 m 内随机选取可落脚点，使拉力期间风眼保持在安全区内。预警 2 秒，随后持续 20 秒。`ParkourMovement.move_step()` 在碰撞解算前叠加指向风眼的 15 m/s 水平速度，结算后保留个人动量。AI 同样受风，按可通行网格沿障碍移动。风眼最后一步限幅。风暴期间 HUD 读取实际位移速度，步态和脚步声只使用自身速度。
- `world/wind_scene.gd` 负责客户端时钟和视听表现，`world/vfx/wind_vortex.gd` 与同名着色器按事件进度生成龙卷风。`ui/wind_indicator.gd` 画方位、距离、倒计时和字幕。`core/audio/wind_cue.gd` 优先使用 `user://wind_chant.ogg`，否则使用本机中文 TTS。`wind_ambience.gd` 合成风声，Dummy 驱动下不播放。离线暂停时冻结时钟并停声，换图或离房时解除角色引用。

- **双视角瞄准**：`PlayerCameraRig.third_person` 保留 `F` 选择的基础视角（默认第三人称），`Q` 保留左右肩位。右键由 `ads_transition.gd` 推进到安全眼位并收窄视野，松开反向过渡。只在起镜时采样中心深度用于视差补偿。物理 `ads_blend` 控制散射与灵敏度，`pose_ads` 和 `render_ads` 控制动画，`viewmodel_weight` 交接手臂视口，`first_person_view` 选择枪焰。弹道和智慧手枪共用 `shot_origin()`，镜头尚有偏移时复查掩体。翻滚和子弹跳立即取消开镜精度，镜头单独平滑退回。
- **角色手臂**：`first_person_arm_mesh.gd` 按模板、角色 ID 及画质缓存前臂、手指与袖口的独立蒙皮网格，沿用原角色材质。`first_person_arms.gd` 持有本地骨架，`first_person_grip.gd` 从枪械握点、扳机、换弹与拉弓状态求手腕姿势。配装、复活和画质变更时预载。武器使用独立 66° 视口。1× 使用实体光学镜片上的分划，程序化枪身与第三人称瞄具分开缓存。战弓的拉弦形变同时作用于第一和第三人称。

- 暂停恢复保留现有武器、弹匣及换弹计时。展示棚只在首次部署前借用玩家模型。开局、切图、复活和主动出战分别应用配装，`LoadoutInventory.set_loadout()` 不补弹，弹匣在初始化及 `reset()` 时补满。`LoadoutManager.sync_live_tuning()` 只回写实际修改过的机动性或瞄具，避免覆盖「仅保存槽位」的内容。生命上限变更统一经 `OfflineRound.sync_player_max_hp()` 按比例同步。
- `PlayerInputBuffer` 保留同一物理帧内跳跃与蹲下的先后次序，先跳后蹲不能反向触发子弹跳。重落地取消依据碰撞前的实际 `AIM_GLIDE` 状态，滑翔能量耗尽后按住右键仍会触发重落地。

- `avatar_layout.gd` 在 15 根基础骨和 8 根手部骨之间调用各布局（`keqing_layout`、`nahida_layout`、`aha_layout`、`official_layout`）的 `populate(layout, id)`。投影只在主文件定义。
- 射击判定以 `characters/body_profiles.gd` 为唯一尺寸表。内置模板在 `BY_HERO` 指定档位，外置角色沿用 `rig` 对应档位，清单不能覆盖。站立高度 / 头球半径 / 躯干胶囊半径（cm）依次为儿童 145 / 15 / 14、少年 165 / 13 / 17、成人 180 / 11 / 20。保持头球下缘与躯干上缘相切、腿胶囊覆盖至髋部。训练靶由 `CharacterRegistry` 合并同一尺寸表，`CharacterAnimator` 只更新姿态。
- `combat_hit_rig.gd` 挂在玩家或竞技场对手的物理根节点下。每个物理步从 `RunnerRig.sync_hits()` 读取髋、胸、头与腿骨姿态，第一人称也持续采样。世界、靶与对手、玩家移动、玩家受击的碰撞位值分别是 1、2、4、8。玩家射线掩码为 3，AI 射线掩码为 11 并排除自身。阵亡关闭受击层，换人和复活时重新应用体型。所有档位共用原移动胶囊（半径 0.42 m，站高 1.82 m，低姿 1.06 m）。
- 外观在 `AvatarLayout.MODEL_FIT`（出战与展示棚）及 `CharacterRegistry.model_scale`（训练靶的独立源模型）等比校准。射击判定禁止读取网格包围盒或显示缩放。XPBD 保持 240 Hz，开放布片受压时最多做 6 轮应变修正，满足约束时提前退出。
- `WeaponSpecs.STATS` 汇合 15 把重做枪械定义，`WeaponSpecs.MELEE_STATS` 与 `GUN_BUTT_STATS`（定义于 `weapons/definitions/melee_weapons.gd`）作为可扩展近战与枪托兜底的单一真源注册表。副武器槽位（`LoadoutManager.secondary_weapons()`）合并为 **手枪（`deagle`/`furis`/`glock`）与近战武器（`long_dagger`、`katana`、`greatsword`、`spear`、`whip`）二选一**：带近战副武器时按 `E` 攻击，竞技场可用 `2`/滚轮切出；带手枪副武器时 `LoadoutManager.resolve_melee_for_secondary()` 自动映射为 **枪托近战（`gun_butt`）**，保留当前持枪不切刀并支持完整 1P/3P 枪托挥砸动作。`GUN_SPECS` 含 `m4`/`wsp` 两把基础 GLB 枪（其余 13 把枪与 5 把近战的原厂模型均由 `geometry/` 程序化构建）。`WeaponSkinRegistry` 只接受既有武器 ID，通过 `WeaponSpecs.weapon_skins` 与 `WeaponSkins.get_skin_descriptor()` 应用完整外观。`RunnerRig.weapon_skin_override` 和 `optic_override` 单独记录展示棚草稿或联机远端的选择，不能把预览写回出战配置。
- `WeaponSpecs.MELEE_ORDER` 控制副武器的近战顺序。新增四把近战的 `hit_phase` 同步伤害与动作，`hit_dot` 区分突刺和横扫，旋风斩与下砸使用径向判定。首段/二段/三段伤害与基础距离分别为武士刀 65/75/105（3.85 m）、重剑 105/120/165（4.4 m）、长枪 75/80/120（5.25 m）、鞭子 45/55/80（6 m）。`melee_motion.gd` 共用挥击曲线和握点，`support_z` 指定双手持械时的辅助手位置。`flexible_whip.gd` 用独立 MultiMesh 实例驱动 鞭身和鞭尖（原厂和夜棘 32 段，编皮长鞭 96 段，鞭身总长 2.208 m），仅影响外观。
- `characters/rig/slide_spin_pose.gd` 按角色保存旋风斩角度、角速度和收腿、蓄力、蹬转、伸展、随挥、卸力和视线引导的权重。连续 `MELEE_SPIN` 可在没有空闲帧的情况下重置战斗计时，表现层识别进度回绕，结合当前转速预估惯性，选取下一次回正朝向并保留支撑腿的折叠程度。取消时各权重独立回落。旋转基准跟随滑铲方向，双手握持与横扫轨迹按 `anim_style` 分派。第一人称 `melee_motion.gd` 按武器命中相位驱动横扫，连按或中断从上一帧握姿过渡。地面滑铲减少预备姿势的肩髋扭转，后脚掌依鞋底轮廓接地，髋部先行、肩臂跟进，前腿在收势时展开。所有过渡均不阻塞输入，伤害和打断窗口由原战斗逻辑控制。
- `weapons/melee_motion.gd` 以 `hit_phase`（缺省 0.22）驱动双视角连斩和飞扑。`weapon_animator.gd` 按动作切换与进度回绕承接上一帧握姿。`melee_pose_library.gd` 负责第三人称髋肩发力，`parkour_pose.gd` 保存空中换腿权重。`avatar_grip_fit.gd` 依据角色臂长共同约束双手握点，下砸起身时绕主手腕校正刃尖，动作取消即解除。软鞭的 `advance()` 只推进时钟，`fit_handle()` 在角色握柄定位后逐节沿地面弯曲，并在布料着色器取样前发布鞭梢位置。以上表现层不向战斗逻辑回写位置或时钟。
- `WeaponSkins.INITIAL_SKINS` 让首次配装优先选用写实款，已保存的皮肤 ID（含 `default`）保持不变。`katana/kuro`、`greatsword/montante`、`spear/ash`、`whip/rawhide` 共用 `melee_forge.gd` 和 `melee_forge.gdshader`。模型的顶点色 A 通道区分金属、木材、编皮、皮革和丝绳，`fx` 的刀光颜色 A 通道调节挥动残影的透明度。四款东方幻想皮肤见 `project/skins/weapons/{katana/red_moon,greatsword/frost,spear/jade,whip/thorn}`。共用 `melee_ornament.gd` 与 `melee_enamel.gdshader`，形状及刀光配色由各自目录定义。
- `circuit_maps.gd` 登记 `0 = RANGE`（训练场）、`1 = MONDSTADT`（蒙德城）和 `2 = DUEL`（潮汐站）。蒙德城采用 8 分区视锥裁剪实心建筑块（`chunks/chunk_0..7.res`，C++ 原生 `create_trimesh_shape()` 精确碰撞）+ 4 非实心植被/花坛/旗帜/水体带（`chunks/decor_0..3.res`，零碰撞防刮蹭）+ 7 座真实官方旋转风车（`chunks/windmill_0..6.res`，3 座巨型风车 + 4 座城墙塔楼风车）+ 47 张官方高清 VRAM 压缩 WebP 贴图 + 天空岛（Celestia）+ `mondstadt_nav.res` 物理验证 2.0 m 多高程连通 A* 寻路网（3,537 连通格、8 标志性出生点 28/28 互通）。
- 潮汐站实心几何在 `world/maps/duel_layout.gd`。场内 X ±28、Z ±42 米，地面 Y=0。27 个盒体组成地板、护栏与掩体，另有四面只阻挡移动胶囊的边界（位值 16），不参与武器、攀爬和贴墙探测。客户端和服务端共用 `add_collision()`。修改掩体只改 `blocks()`，同步核对 AI 导航、开枪遮挡、小地图和两端对称性。`duel_art.gd` 的导视、海面、风机与港口均为无碰撞装饰。
- `duel.gd` 从相同投影生成 1 米格的 A* 寻路，禁穿对角。离线按 `rival_count` 创建角色和计分表。`duel_rival_controller.gd` 基于视线、上次目击与开火点搜寻玩家，失去线索后轮巡。死亡后优先选远离对手且视线受阻的出生点，双方沿用出生保护、击杀回血和 3 秒开火红点。回归覆盖离线单挑、联机满员与换人、15 分重开、两翼 76 米和内道 36 米视线、中央 4.8 米宽通道、六个出生点、边界和三图互切。
- 世界特效由 `CombatVfxPool._process()` 统一推进，世界与第一人称共用 `core/active_slots.gd`。子弹跳环与涡流着色器位于 `shaders/bullet_jump_*.gdshader`。音效库的 `build()` 以固定种子生成 44.1 kHz 单声道 16 位 PCM，可在 Dummy 下独立调用。特效、合成、播放抖动各用独立随机源。
- 枪声由武器定义的 `report` 和 `pitch` 选择，玩家与 AI 分别走 `TacticalAudio.play_report()` 和 `play_report_at()`，AI 声源与曳光起点一致。`TacticalAudio.SHOT_MIX` 按音色配置本地增益和听距上限（普通及智慧手枪 45 m、微冲 50 m、沙鹰 55 m、步枪 68 m、725 为 60 m、SK12 为 55 m、狙击枪和极光 80 m），空间枪声再降 4 dB，沿用引擎距离衰减。枪声经 `Gunshots` 总线限峰至 −10 dBFS 后应用音效滑块，弓弦、命中反馈和移动音效独立。空间声源复用时须重设总线、距离、参考距离和增益上限，避免近场枪声及弹着放大。
- `core/audio/report_synth.gd` 定义 14 种枪声。`PROFILES`、武器 `report` 和 `SHOT_MIX` 保持对应。`CYCLIC` 中的 8 把枪在初始化时各缓存三份 PCM，本地和空间播放分别记录上次选择。`play_report_at()` 按开火瞬间的听距将高频衰减的截止频率从 5500 Hz 平滑降到 1850 Hz。复用声源时恢复默认滤波设置，避免影响脚步和命中反馈。
- 脚步与机动声由 `core/audio/movement_audio.gd` 的 `MIX` 管理，`TacticalAudio.play_motion()` 接收动作、世界位置和音调。第一、第三人称和离线对手共用 `RunnerRig.play_step()` 读取 `GroundStride.landed` 与踝点，按物理帧采样，避免视角切换时重复。蹲走无脚步，慢步 / 跑步 / 冲刺上限 10 / 16 / 22 m。机动单次发声定位在触发点，滑铲和滑翔循环随角色移动并在打断后淡出。独立三维声源池与 `Movement` 总线限峰 −15 dBFS，切图由 `stop_world()` 停止。听距基于当前监听位置，不参与 AI 决策。
- 改键互换由 `KeybindManager.swap_binding()` 执行，存档加载按整组校验；`KeybindManager.save_all()`/`load_all()` 同步持久化 `bindings`、`config`（含画面/视野/灵敏度/音频主音量/音效音量/静音）与 10 槽位自定义配装 `LoadoutManager`（`slots[0..9]` + `active`）。开局界面 `StartOverlay` 采用四入口主菜单（`离线模式` / `配装` / `配置` / `在线模式[蒙德城混战 / 潮汐站单挑]`），展示棚支持「主武器 / 副武器（或副·近战）」双切 3D 预览；`TuningPanel` 整合 `画面 / 灵敏度 / 声音 / 按键` 四页；`LoadoutPanel` 支持 10 套方案自由编辑角色、机动与血量、主武器/皮肤/1×瞄具、副武器（3 款手枪与 5 款近战武器二选一）/皮肤并实时 3D 预览；竞技场对局按当前出战配装锁定 `1` 主武器、`2` 副武器（手枪或近战拔刀）与滚轮互切（训练场保留全 15 把试枪），阵亡后通过 `RespawnOverlay` 任选 10 套已保存配装复活。1× 分划由武器镜片着色器绘制，高倍镜在准星绘制阶段分派，速度线仅在可见且强度超过 0.05 时推进，武器与机动读数各自缓存。
- `armor_foundry.gd` 负责 GLB 导入、武器分派与网格缓存。M4 的 `carbine.glb` 和格洛克的 `service/sidearm.glb` 分别改自 tevy 的 [Assault Rifle v1](https://tevy.dev/models/assault-rifle) 和 [Service Pistol v1](https://tevy.dev/models/service-pistol)，均为 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)。已将 LOD0 解码、转为枪口朝 −Z、重定尺寸并设置活动件轴心。M4 的 2K 底色、2K 法线与 1K ORM 以无损 WebP 保存，手枪贴图随 GLB 内嵌。
- `ArmorFoundry` 按需缓存最近使用的 8 个皮肤 GLB 场景，实例各自维护动画。`viewmodel_rig.gd` 与 `rig/runner_weapon_display.gd` 按皮肤描述对象复用模型，第三人称另检查远近档。`clear_caches()` 递增 `cache_revision`，下次应用时重建。
- `standard_weapons.gd` 的 `atlas` 与 `fittings` 分别声明枪身贴图和附加网格。第一人称保留枪机、扳机、弹匣和拉机柄节点，世界模型合批时先写入枪身 UV 与切线，再给无贴图配件写入负 U。图集枪在远近切换时复用同一模型。`weapon_finish.gdshader` 接管枪械表面，保留顶点色透明通道的材质编号。角色、弓与原厂近战沿用原材质。
- `rifle_profiles.gd`、`pistol_parts.gd` 和 `precision_fittings.gd` 共用 `weapon_mesh_builder.gd` 的几何接口。全息镜补件只随外壳移动，瞄准镜片由独立视差材质控制。手枪原生 GLB 皮肤可提供 `Slide`、`Magazine` 和 `Trigger`，切回原厂时恢复原动画节点。
- 原厂沙鹰、巴雷特与 M4 补件共用 `WeaponMeshBuilder.moving(part)`。世界模型直接合批，第一人称将 `Slide`、`BoltCarrier`、`Magazine` 或 `ChargingHandle` 的网格按涂装缓存在主体网格的 `moving_parts` 元数据中。活动节点及其变换由各自的 `ViewmodelRig` 持有，GLB 补件挂到已有活动件，程序化分件复用 `WeaponAnimator.set_skin_model()`。武器定义中的 `vm_mag_pose` 依次表示换弹时上抬距离、前伸距离（米）和偏航角（弧度），只影响第一人称姿态。手枪定义可用 `vm_mag_drop` 指定弹匣退出方向和位移（武器局部坐标，米）。狙击镜曲面目镜用顶点色 alpha 0.99 标明镀膜，单独控制反光。
- AK 的 `carbon` 和 `classic_wood`、WSP 的 `nightshift`、AWP 的 `walnut` 来自 Stein Games 的 [Free Classic Weapons Pack v1.6](https://stein-indie.itch.io/classic-weapons-pack)（CC0 1.0）。四款 GLB 保留 2K 底色、法线、遮蔽/粗糙度/金属度贴图。只在配装选择后使用新模型。原生皮肤按路径缓存最近八个 PackedScene，活动节点与姿态仍由实例持有。
- 725 的 `citori`、SK12 的 `saiga` 与极光的 `ion` 由 `WeaponSkins.initial_skin_for_weapon()` 在首次选择时启用。原厂 ID 和已保存的配装保持不变。725 的 `BarrelPair` 必须是 GLB 场景根节点的直接子节点。作者、原作、CC BY 4.0 许可和改动记录随各自的 `skin.json` 分发，详见 README。
- 三款皮肤的固定细节烘焙进各自 GLB，725 护木刻纹、瞄准肋和枪口饰圈随 `BarrelPair` 转动。SK12 侧面装填口、极光能量盒和散弹仍由 `geometry/reload_hardware.gd` 生成。更新 GLB 时同步对应的 `.godot/imported/*.scn` 与 `.md5`，保证离线直玩。
- GLB 通过 `grip_profile` 选择 `break`（折管）、`side_feed`（侧面逐发装填）或 `cell`（抽换能量盒）。`ArmorFoundry` 按 `WeaponSkinRegistry.GRIP_CAPABILITIES` 校验武器能力和单位根变换。第一、第三人称各自持有 `weapon_handling.gd` 实例，握点、腕姿、手指开合与活动件共用战斗换弹计时。`geometry/reload_hardware.gd` 仅共享静态网格。取消时立即隐藏散弹，最多 135 ms 回手，切枪重置，不阻塞开火。
- `mount_optic` 为原生 GLB 加装现有瞄具。`optic_mount.gd` 负责桥座和高倍镜。1× 仅世界模型合入外壳，第一人称沿用独立视差镜片。`WeaponAnimator.set_skin_model()` 切换活动件，`FirstPersonGrip` 跟随枪机或拉柄外端。栓动枪的旋转与后拉使用已有射击周期。切回原厂时还原初始节点引用，皮肤不参与射击结算。
- 战弓由 `BowChargeController.draw_fraction()` 提供蓄力比例。`BowGeometry.draw_mesh()` 分开缓存第一人称、第三人称及远景网格，每个实例独立驱动 `StringDraw`，箭尾行程 0.155 m。`RunnerRig.render_grip` 与弓弦按同一帧插值，`bow_hold` 使拉弓中的子弹跳与二段跳保持双手持弓，`bow_transfer` 控制空手支撑、翻滚及落地时的换手。单手撑地期间弓弦暂时放松，独立于逻辑蓄力计时。缺少该形态键的外观保留原始握点。翻滚中断蓄力后，持续按住开火不会再次拉弓，松开也不会误射，重新按下才可蓄力。
- `runner_rig.gd` 协调躯干、3P 自由奔跑面向与贴墙修正，依次求解下肢、持枪、翻滚接地，再发布骨架并修正脚掌和支撑手。`rig/` 中的静态方法不持有角色引用。每个角色独立持有 IK 铰链历史和姿态缓冲。第三人称地面奔跑与全套 Warframe Parkour 2.0 动作逐帧重做：
  - **地面奔跑与 3P 自由面向**：`rig/runner_facing.gd` 用临界阻尼跟随移动方向，自由跑动松键后沿原方向减速，经过低速区时保留 90 ms 朝向。停稳后朝向与相机相差超过 0.20 rad 时维持原朝向，直到相机转回或重新移动。开镜、射击与定向近战立即切换到相机朝向目标。滑铲或空滑中单独触发旋风斩时仍沿滑行方向转身。`parkour_pose.gd` 从角色实际转角计算骨盆惯性和肩颈转动。跨物理帧换枪只更新手掌握点，保持已有身体姿态与步相。`ground_stride.gd` 采用真实运动学步频（`~1.63 Hz` 跑 / 少年档 `~1.93 Hz` 冲刺）、蹬地保留屈膝余量（`runner_ik.gd` `soften=0.016`）、生物力学正向 Trendelenburg 骨盆侧倾与 180° 反相肩盆平衡、两段摆动弧（高位后撩折腿 → 抬膝前驱动 → 主动回抓着地）、无死区 `Idle → 双手低持 Jog → 按枪型冲刺 Sprint` 连续过渡、起跑前倾/急停后仰惯性与贴地防滑蹲走（`flight=0`）；`playable_avatar.gd` 实装解析 2-Bone 腿部 IK（全 9 角色骨长误差 `0.000 mm`）；`verify_stride.gd` 6 帧率全绿（`reach 0.8741 m`、`steady slip 0.00000 m/frame`、`0` 失败）。
  - 第三人称持枪跑动由 `rig/ground_weapon_pose.gd` 按步相、握把到枪口的长度和 `WeaponSpecs` 能力标志生成。小跑与冲刺共用后握点插值，重口径枪在地面冲刺时保留前手支撑。弓由原有的弓弦与换手逻辑处理。`ground_stride.gd` 用同一步相计算 `arm_pump` 与 `arm_lead`，正向跑步时按动捕肘点修正摆臂。`runner_pose_solver.gd` 共用小跑、冲刺和举枪三档权重，按对侧抬膝时序驱动胸廓反转和肩线侧倾。`ground_weapon_pose.gd` 从当前肩点按上臂和前臂骨长构造自由手目标，`runner_weapon_pose.gd` 用同一上臂方向引导肘部 IK，`runner_rig.gd` 让松手和手指收拢权重与骨骼按相同时间插值。`playable_avatar.gd` 在换算角色骨长后将肘部弯曲方向重新投影到垂直于肩腕连线的平面，避免小角度旋转舍入引入骨长误差。复测需覆盖小跑加速、双手托枪冲刺、松手回握、开火、急转开镜与跨枪型切换。
  - `GroundStride.SPRINT` 按 `body_profiles.gd` 的 `BY_HERO` 选儿童、少年、成年档，未登记时沿用少年档。`RunnerRig.choose()` 与 `reset_motion()` 同步选择。只读取体型分类，脚步与 IK 共用步相。按过滤后的水平速度在 6.2 m/s 到 `ParkourConfig.DEFAULT_SPRINT_SPEED` 间渐变，8 m/s 下左右脚完整周期频率分别为 2.003、1.788、1.681 Hz。`stance` 按支撑距离同步调节触地时间，`swing` 与 `heel` 只修正摆腿中段。`hips`、`shoulders`、`arm`、`lean` 控制髋部摆动、肩线、自由臂和前倾角，`landing` 只缩放向前自由跑落地的缓冲。复测使用纳西妲、刻晴、卡芙卡同速持 M4，检查触地滑移、左右脚先落地、急停变向、重武器回握和开镜。
  - 正向跑步共用 `ground_stride.gd` 的 `forward_run` 权重，由局部前进方向、腾空步态和移动权重计算。`_edge_lift()` 平顺衔接离地和触地，`rig/runner_lower_body.gd` 把屈膝方向从骨盆转向角色前方，近战和特殊动作按权重退出。验收时先看刻晴在 6.05 和 8.0 m/s 下的侧面蹬地与背面膝盖外摆，再跑 `verify_stride.gd`、`verify_support.gd -- --outfit` 和 `verify_motion.gd -- --hero=keqing --detail --turn --switch`。
  - 向前自由跑落地时，`parkour_pose.gd` 仅在接地的首帧根据空中前伸腿设置 `resume_foot`。`GroundStride.resume_from_air()` 清除上一轮脚掌固定偏移，让支撑期随空中姿势淡出而开始，`landing_bias` 将重心移向触地脚。楼梯上的短暂离地、瞄准、滑铲和重落地不重排步相。复测三种身材左右脚先落地，并检查落地音与第一步不重叠。
  - `ground_stride.gd` 按新行进方向在双脚上的投影选择起步支撑脚，用实际位移和完整转角修正落脚点。变向时按速度差缩短步幅，触地前逐步补偿滑移，离地后恢复摆腿。`_finish_step()` 依据两脚前后位置和高度决定收步，重新加速时在约 48 ms 内释放收步修正，不改变移动或打断时钟。`rig/standing_pivot.gd` 单独处理站立转身时的脚掌旋转、抬脚与重心偏移。`_forward_load` 平滑调节骨盆高度和摆臂相位。`parkour_pose.gd` 以实际速度衔接松键减速和短暂转向，`rig/runner_facing.gd` 在自由跑动时根据身体与移动方向的夹角提前转头。复测需覆盖不同步相松键、急停后反向输入及冲刺中转 90° 后开镜。
  - `rig/locomotion_capture.gd` 为每个 `GroundStride` 实例保存独立的混合状态，曲线改编自 [Open Motion Project](https://accad.osu.edu/research/motion-lab/mocap-system-and-data)（ACCAD / The Ohio State University），原始数据采用 [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) 许可。Female1 C03（30 Hz）第 7–28 帧按 0 起算，左右腿错开 11 帧取均值，提取行进坐标系下的脚踝前伸、抬高、鞋底俯仰与骨盆高低、偏航。`UPPER` 从同一组帧提取肩线偏航、侧倾、肘相对肩的前后位移与脊柱前倾，后半周期镜像前三项，保留前倾方向。胸肩按持枪方式缩放动作，小跑时双手随胸廓转动，冲刺时握把跟随持枪侧肩点。用步相重采样，摆腿两端淡出，落脚沿用位移补偿和 IK。C11、C13、C17 的 18–50、12–60、47–107 帧分别提取 90°、135°、180° 转身骨盆下沉，平滑后压缩到 13 个样本，按实际转角混合，动作时长 0.19–0.27 s。只驱动姿态，不回写物理位移。两脚承重分别按渲染插值传递给 `playable_avatar.gd`，只在急转承重时向地面补偿最多 12 mm。复测包含左右急转、冲刺掉头、开镜及滑铲打断，核对贴地帧数和滑移。
  - `rig/wall_stride.gd` 按 `wall_hop_interval` 和 `wall_hop_parity` 驱动蹬伸、腾空和交替收腿。`parkour_pose.gd` 按接触面分配 `wall_support` 与 `wall_guard`。正面与左墙由左手撑推，按角色臂长投影腕点，右墙由持枪臂收拢护身。蹬墙时鞋尖随摆腿旋转，静止吸附保留原贴墙姿势。复测覆盖连续蹬墙、转墙、吸附、松键和翻滚打断。
  - **全套 Parkour 2.0 逐帧动作**：事件驱动 `on_double_jump()` 彻底消除空中子弹跳自取消；子弹跳随俯角用 48–112 ms 对齐飞行矢量（至少占动作时长的 12%） + 精准 `360°`（`1.0×TAU`）螺旋钻与胸盆扭转滞后；二段跳紧凑抱膝团身前空翻（沿速度轴翻转）；忍者跪滑滑铲（前腿伸展 + 后膝收于髋下 + 警觉前视 + 左手低姿平衡）与飞踢空中滑铲；45° 对角右肩前滚翻（去枪口垫高浮空，尾段滑铲取消平滑旋转回正）、三段反弓滞空后空翻（起跳 `5.4*sqrt(M)` 精确对齐 `0.46 s` 落地）、纯横向桶滚侧翻；修正侧倾方向的失重悬浮 Aim Glide；节拍交替蹬墙跳、左手真实撑台越顶的 Ledge Mantle 与经典左手拍地三点跪姿 Hard Landing。
  - **高机动打断**：`parkour_pose.gd` 将逻辑计时与动画收尾分开。`rig/rotation_release.gd` 为翻滚、二段跳分别保留中断相位和剩余旋转方向，抱膝、重心与旋转共用进度。同向翻滚在前空翻过半时错开转速峰值，保持翻滚时长。转墙时躯干单独跟随墙面朝向，手脚仍用实时接触面。子弹跳起步时腿部在 20–136 ms 间跟上躯干，持枪手在 105 ms 内收拢。`playable_avatar.gd` 根据脚部横向位移修正量提前缓和膝关节伸直。
  - **近战交接**：每个 `RunnerRig` 独立持有 `rig/melee_blend.gd`，在肩部坐标系记录双手姿态。刀招握姿交接用 65 ms，第三击和下砸恢复用 85 ms，枪托连击用 95 ms。普通换枪用 85 ms，攻击中换武器用 55 ms。取消重落地或下砸恢复时，保留中断进度直到姿态权重衰减。动作表现不可延迟输入、伤害判定或移动取消。
  - `rig/ground_contact.gd` 在物理帧分别探测双脚，以世界坐标平滑支撑面并补偿斜坡上胶囊底部与地面的距离。离地后脚底按实际净空解除锁定。翻滚时由肩背向髋部交接支撑，倒置姿态按角色躯干比例修正骨盆。`AvatarLayout.arm_lengths` 分别记录上臂和前臂长度，`rig/avatar_grip_fit.gd` 处理握点偏移、持弓支撑手与避让弹匣的肘部转动。以上仅影响表现，三档命中体与移动胶囊保持独立。
  - `runner_lower_body.gd` 的滑铲后脚目标位于髋下（局部 Z = 0.085 m），滑铲起身接冲刺时应检查右膝最低点。回放用归档 `verify_motion.gd` 配合 `--fixed-fps 120`，同目录还需恢复 `gpu_contacts.gd` 供脚本解析，无头测试不传 `--gpu-contacts`。 归档脚本对程序化武器使用固定后握点，测试战弓时仅在临时副本中将 `var handle := rear+Vector3(0.009,0,0.072)` 改为 `var handle := p.avatar.render_grip if WeaponSpecs.is_bow(p.selected_gun) else rear+Vector3(0.009,0,0.072)`，保留全部阈值。另按实际弓弦形态与前握点核对双手接触。
  - `cloth_topology.gd` 只在初始化时写入求解器持有的 SoA 数组，骨骼顺序由 `AvatarLayout` 定义。
- `avatar_material_library.gd` 按 `Roster.source(id)` 缓存刻晴/纳西妲/阿哈模板，6 名扩展官方角色通过 `official_material_builder.gd` 直接按烘焙表面名绑定 `official_toon.gdshader` + 平滑法线描边 + 深度边缘光 + 眉睫透发渲染链，并登记面向与 `garment_obstacles` 贴墙约束。`garment_obstacles.bind()` 只收集引用，`sync()` 发布与渲染姿态配对的盒体快照。
- 场地使用 20 张 2K 颜色和 ARM 贴图、9 张 2K OpenGL 法线及 2 张 512×512 箭头贴图。Windows Forward+ 重导入目标为颜色、ARM 和箭头 BC7，法线 BC5，均使用 Mipmaps。各地图独立创建 `StandardMaterial3D`，多个材质槽共用同一张 ORM 贴图（R 为 AO，G 为粗糙度，B 为金属度），实际采样次数由渲染器决定。钢构件保留 AO 和法线，暗钢、钢、金属包边分别使用 0.38、0.35、0.32 的固定粗糙度。`mesh_batcher.gd` 通过 `geometry/` 写入世界坐标 UV 与正交切线，斜坡使用坡宽和真实坡长，圆柱使用弧长和轴向距离。竞技地图交战区按 28 m 网格划分静态大件，远景按方向分组，训练场保留原批次。特效只共享静态资源，烟雾、枪焰与刀光的可变参数由实例持有。曳光弹使用 `tracer.gdshader` 的 `UV.y` 和 `bolt_fade`。

- `combat_feedback.gd` 逐受害者分类，每次攻击只汇总一次命中提示。命中停顿冻结扳机时钟，停用玩家输入清空连发与点射队列。鼠标使用 `screen_relative`，视觉冲击只作用于武器和 HUD。
- `weapon_trigger.gd` 按枪保存下次可开火时间，切枪只更新拔枪时间。`weapon_reload.gd` 管理换弹、上膛音效、整匣换弹和逐颗装填。重选当前枪保留进度。`prepare_shot` 同步更新姿态和锁定，`ballistics_solver.gd` 对锁定和普通射击统一检查第三人称枪口遮挡。
- `shotguns.gd` 定义 725 和 SK12。每发 10 道射线，各自判定距离和头部倍率，按目标汇总伤害。完全开镜时 `spread_ads = spread_hip × ADS_SPREAD_RATIO`，保留静止站立腰射散布半径的 20%（725 为 0.0068，SK12 为 0.0092）。准星圆弧与射线共用实时散布。725 的 `uncapped` 允许每次扳机更新发射一发，`falloff_steps` 按升序给出起始距离和保留比例，30 / 50 m 起每颗为 5 / 1。SK12 在 10–35 m 从 6 线性降到 1，每次开始装填先等 0.5 s，再每 0.3 s 提交一颗。打断保留已提交弹药。
- 极光 `flux` 每次耗 2 格，`beam_cycle.gd` 使用扳机时钟，在 [0, 0.5) s 每 0.1 s 结算一次 3 点伤害，0.5 s 时结算一次 80 点。每帧复用弹道射线和遮挡判定，非伤害帧只更新 `charge_beam.gd` 的光束端点。切枪、近战、重置和禁用输入时取消光束并停声。
- `maneuver_priority.gd` 决定同帧机动输入的执行顺序，`camera_boom.gd` 处理镜头避障与回弹。`cloth/xpbd_constraints.gd` 继承碰撞模块并原位求解约束，`xpbd_cloth.gd` 继承该模块并控制 240 Hz 子步、惯性与气流。
- `spatial_audio_pool.gd` 复用世界声源。本地命中提示与空间声源分池。特效使用 `CombatVfxPool.ActiveSlots` 管理活跃索引，单发弹着聚类只限制火花与闪光。
- `fabric_motion.gd` 先初始化姿态，非正时间步不推进模拟。裙摆保持原生 120 Hz 基准分片（`panel_solver.gd` 含平滑 `smooth_bloom` 与高流畅度直立垂感），XPBD 独立累计 1/240 s 子步，每步采样 15 根骨骼、挂点和裙摆包络，并通过 `tip_factor` 根稳梢柔刚度/阻尼梯度、每束独立 `phase_seed` + 阻尼方差与二倍频 Strouhal 涡街波实现多缕长发与燕尾自然分束飘逸；`cloth_frame_transport.gd` 为开放布片增加子步无关旋转角速度平滑（`sheet_slew`）彻底杜绝高折角翻转爆跳。`runner_rig.gd` 在子弹跳、二段跳、蹬墙跳与重落地时触发 `FabricMotion.add_gust()` 气浪脉冲与径向绽放，并在蒙德城实时注入 `MondstadtAmbient.ambient_wind` 滚动微风、在 Aim Glide 注入 `+2.6 m/s` 悬空上升气流（切出蒙德城自动清零）。`playable_avatar.gd` 通过 `garment_obstacles.gd` 为每个角色独立写入材质参数 `actor_flutter`（`vec4(flow_xz, amp, phase)`），在 `garment_fit.gdshaderinc` 碰撞投影前对发梢/布梢施加二倍频高频顶点微颤，让主体、描边和深度边缘光共用形变与接触修正。`cloth_collision.gd` 提供原位碰撞投影，休眠端点有效逆质量为零，直接改写位置或速度只唤醒对应分组，全 9 名官方角色 6 帧率静置漂移均为 `0.0000 mm`。切换视角重新锚定布料，保留动作时钟。
- `fold_frame()` 仅在深折或退化时限制布片朝向突变。除阿哈以外的角色由 `FabricMotion.vortex_flow()` 叠加蒙德城龙卷风的径向、切向和上升气流。远端角色与本机共用同一事件时钟，风场仅驱动衣发，不向移动控制器回写速度。
- `cloth_frame_transport.gd` 在高角速度动作中按挂点混合头、胸、髋的局部运动。`cloth_collision.gd` 让倒置披风沿地表滑动，并复查恢复段长后的手臂接触。无头测试记录的胶囊穿入深度仅用于比较控制点，不能证明最终渲染网格无穿插。
- **头发与衣料验收以自然运动为先**。长发、长衣和飘带在高速转体或打断时允许细小、短暂的穿插。正常速度下先看起步、急停、折返和翻滚时是否跟随、有惯性且能自然回落，再逐帧查明显穿透、整片僵直贯穿身体、卡住不恢复或误绑拉尖。不要用锁死自由端或过度增刚来追求零穿插。静置测试检查停止后的漂移，另用动态回放确认运动时仍有摆幅。
- `main.gd` 在实例化玩家前解析画质，切图只调用 `GraphicsQuality.apply_world()`。释放旧世界前解绑 `combat_feedback_router.gd`，建图后重新绑定。弹着聚类独立于音效限频。
- 机动与战斗打断体系（`parkour_config` / `parkour_movement` / `parkour_maneuvers` / `wall_parkour_solver` / `ledge_mantle_solver` / `player_input_buffer` / `player_camera_rig` / `offline_round`）：
  - 对标 Warframe Parkour 2.0 + Conclave 机动比例：`mobility` 默认 `0.9`、可调 `0.6–1.2`（步进 `0.1`），直接 1:1 缩放子弹跳/滑铲初速/翻滚/蹬墙跳并反比缩放滑铲摩擦，基础奔跑温和缩放；每提高 `0.1` 减少 `25` 生命，每降低 `0.1` 增加 `25` 生命（`0.6→175` … `0.9→100` … `1.2→25`）。普通跑步沿用 1.0 基准，冲刺和垂直子弹跳以 0.9 为基准。`SettingsStore` 对缺少 `mobility_schema` 的存档仅在读取时将配置和所有已保存槽位的机动数值减 0.1，正常保存时写入版本 1，避免重复下调。
  - **默认档移动回归**。在无风、上方无遮挡的平地上，分别用 240 Hz 和 32 Hz 测试。普通跑步 6.045 m/s、冲刺 8 m/s、无方向键前滚至停止约 8 m。水平视角冲刺 2 秒后开始计时，滑铲 125 ms 接子弹跳，起跳后 250 ms 二跳、375 ms 前滚，落地立即循环。百米均速目标 19–20 m/s。子弹跳继承超出普通跑速的 24% 水平动量，空中前滚只在基础子弹跳速度加翻滚余量之下补速，超过补速门槛时保留原速，仍受原来的最高速度限制。
  - 单次垂直子弹跳按 `DEFAULT_VERTICAL_BULLET_JUMP_HEIGHT` 取 10 m，起跳速度按机动档同比缩放。根据实际物理步长补偿半步重力。仰角超过 80° 时平滑转向正上方，保留贴墙蹬离分量。极限抬头或低头看脚，无方向键时均原地直上。高仰角衔接二跳保留二次抬升。自由落回原地依旧受 20 m/s 重落地规则约束。
  - 统一 `100 生命 + 100 护盾` 战斗模型（标准 `200 EHP`）：护盾优先承伤，脱战 `5.0s` 后按 `30/s` 恢复；击杀立刻将生命值回满（护盾按自身冷却独立恢复）；`round_display.gd` 在竞技场与训练场均实时显示双条状态。
  - 动作打断与 Warframe Parkour 2.0 1:1 规则：
    - **滑铲与蹲走物理**：平地滑铲采用两段式 Warframe 摩擦曲线（前 `0.22 s` 低阻丝滑滑行爆发，随后按 `slide_friction / M` 与地板阻力自然减速，约 `1.2 s` 衰减至蹲走且不再因按住 `Shift` 反复自动重触发）；方向键仅柔和转向/后拉制动，不在平地凭空续速；下坡滑铲按坡度加速（带安全上限），上坡快速失速切蹲走。
    - **子弹跳与空中跳资源池**：子弹跳严格由蹲下、地面滑铲或空中滑铲（`AIR_SLIDE`）期间按跳触发（`0.45s` 内置重触发 CD 防斜坡/贴地连刷；滑铲加速内置 `0.50s` CD 防蹲起叠速）。翻滚低姿碰撞体与玩家蹲姿意图解耦，翻滚期间按 `Space` 不误触发子弹跳。地面子弹跳保留 1 次空中二段跳（大仰角子弹跳后接二段跳保底提供显著二次抬升）；普通起跳后空中二段跳与空中子弹跳共享 1 次滞空跳名额；地面低头看脚转为垂直起跳，空中低头沿准星俯冲。落地、蹬墙、贴墙吸附、自动翻越刷新资源。
    - **翻滚 / 后空翻 / 侧翻**：地面前滚 `0.44s` 采用前载爆发曲线（前 60% 全速，尾段柔和过渡至冲刺速度，不急刹降速；`>56%` 与落地统一窗口支持按蹲无缝滑铲取消），空中翻滚严格**每滞空段 1 次**，全翻滚期间享 **75% 减伤** 并同时打断换弹与开镜；地面 `右键 + S + 翻滚` 与空中 `S + 翻滚` 触发 **后空翻（Backspring）**（`0.46s`、`5.4*sqrt(M)` 起跳弧线）；`右键 + A/D + 翻滚` 触发 **侧翻闪避（Sidespring）**（`0.40s` 纯侧向桶滚）；空中按住右键翻滚触发 **滑翔翻滚（Glide-Roll）**。
    - **空中瞄准悬空、贴墙与 3P 镜头**：空中按住右键进入 **Aim Glide（3.0s 基准）**，贴墙吸附拆分为独立紧贴判定（`<=0.30 m` 间隙 + 切向限速/推墙），彻底防止高速掠墙滑翔被强行吸停；同时禁止自动翻越（Mantle）在按住右键滑翔期抢夺控制权。第三人称相机平地滑铲视线抬升至 `1.18 m`（蹲走 `1.08 m`），翻滚/子弹跳保持 Warframe 稳水平防眩晕视角，连段 FOV 冲击支持上限叠加，重落地 `cam_dip` 放宽至 `-0.22 m`。
    - **重落地与取消**：垂直落速超过 Warframe 原版 `20.0 m/s` 触发 `0.42s` 三点拍地硬直，落地前按蹲滑铲、翻滚、空中滑翔或二段跳可 100% 无硬直取消。子弹跳不打断换弹但打断开镜（需松开重按右键再次开镜）。
    - **全套 Warframe 1:1 近战与枪托近战（`melee_combat.gd`）**：数据驱动自 `WeaponSpecs.get_melee_stats(selected_melee)`。副武器为近战（长匕首、武士刀、重剑、长枪、鞭子）时启用完整近战连斩（地面软准星吸附三连斩 `MELEE_1/2/3`、仅限真滑铲/空滑触发的 360° 旋风斩 `MELEE_SPIN`、防无限飞天衰减的空中定向双段斩 `MELEE_AIR`/`MELEE_AIR_2`、**Aim Glide 滑翔近战协同**与 Glide-Kick、**贴墙高速飞扑斩 `MELEE_WALL`**、`-38°` 俯角门限的定向空中下砸 （以长匕首为例）`65ms` 举刀蓄势 → `36 m/s` 俯冲 → `5.4–6.8m` 震地冲击波 → `0ms` 翻滚/子弹跳 Slam Cancel）；副武器为手枪时自动启用 **枪托近战（`gun_butt`）**，全程保持 `active_weapon = "rifle"` 不掏刀，固定 **`50` 伤害**、**`0.5×` 命中距离与震地半径**（`1.625–2.125 m` / 砸地 `2.7–3.4 m`）、**`2.0×` 动作时长与硬直**（`dur 0.42–0.68 s`、下砸蓄势 `130 ms` / 砸地硬直 `0.60 s`、`combo_gate 0.72`）、**显著缩短的空中前进位移与贴墙冲速**（`air_lunge 4.2`、`air_lift_scale 0.42`、`wall_speed 12.2`、`slam_dive_speed 28.0`），配套 3P 与 1P 全 9 态双手持枪砸击/挥扫/高举砸地动画、紧凑 `0.52×` 钝击挥风特效（`BUTT_*`）与低沉钝击音效。
  - 远程伤害统一经 `WeaponSpecs.damage_at(id, distance_m, override_damage, is_head)` 结算。玩家和 AI 取最终射线起点到实际命中点的三维距离。蓄力值只替换基础伤害，距离系数只乘一次。命中头部碰撞体时统一应用 `WeaponSpecs.HEADSHOT_MULT = 1.5`，AI 自身伤害系数另算。生命与护盾按 1:1 承伤。零伤害不触发命中、爆头增益或回盾延迟。
  - 逐把调节时只改 `weapons/definitions/standard_weapons.gd`（M4、WSP）、`shotguns.gd`（霰弹）或 `special_weapons.gd`（其余远程武器）中的 `falloff_start`、`falloff_end`（米，起点非负、终点大于起点）和 `falloff_min`（远端保留比例，0–1）。`falloff_steps` 优先于线性区间。线性模式下 `1.0` 关闭衰减。缺失或无效区间按全距离满伤处理。配装页与射击共用 `WeaponSpecs.get_gun_stats()` 和 `falloff_multiplier()`。近战、枪托和皮肤不参与数值配置。
  - 步枪（`m4`、`ak`、`knell`、`latron`）统一使用 `falloff_start = 100.0`、`falloff_end = 200.0`、`falloff_min = 0.5`。100 米内满伤，150 米保留 75%，200 米起保留 50%，区间内线性插值。狙击枪和微冲单独分类。
  - 圣装远古丧钟对应 [Sybaris Prime](https://www.warframe.com/en/news/5-31-oberon-prime-access)。沿用 `knell` 作为旧配装、枪模和皮肤键。`Special.SYBARIS_PRIME` 设组内 90 ms、额外停顿 420 ms，按 `2 × 90 + 420 = 600 ms` 计算一组。单发基础伤害 45，沿用步枪衰减和统一 1.5 倍爆头倍率，无随机暴击。`WeaponTrigger.ends_burst()` 在末发扣弹后、空仓换弹清队列前启动 400 ms 杠杆动作。`WeaponCombat` 统一驱动第一人称杠杆、枪机、手腕和机械声，换枪重置。`lever_shot` 混合已有步枪、重型枪声与弹壳，按每发单独播放，听距 68 m。回归覆盖点按、按住、两发之间切枪、剩一发、换弹与格洛克三连发。
  - 微冲（`wsp`）使用 `falloff_start = 50.0`、`falloff_end = 100.0`、`falloff_min = 0.25`。50 米内满伤，此后每 10 米线性减少基础伤害的 15%，100 米起保留 25%。
  - 副武器手枪按两档线性衰减。沙漠之鹰（`deagle`）50–100 米从 80 降至 60（75%），弗里斯（`furis`）和格洛克（`glock`）30–80 米分别从 20 降至 5、从 35 降至 8.75（25%）。
  - 主武器智慧手枪（`smart_pistol`）20 米内 15 伤，每 5 米线性减少 1 点，70 米起 5 伤。`WeaponSpecs.smart_range()` 从武器定义读取 70 米上限，供扫描、锁定射线和配装页共用。相机决定视野，索敌距离按最终射线起点到目标瞄准点计算，避免第三人称镜头后移缩短锁定范围。射击伤害仍按实际碰撞点计算。
  - 武器数值与弹道平衡：**15 把远程武器（12 主 + 3 副）**，全默认武器参考 OW 极低后坐力（格洛克三连发和圣装远古丧钟双连发具备真实上跳后坐力）；常规枪械实装腰射动态散射惩罚（移动/滞空/连发扩张，下蹲 `0.78×`），开镜消除瞄准误差，霰弹保留弹群散布，极光始终沿准星发射；AWP、巴雷特与极光实装严格 `3.0×` 光学倍率镜（`ads_vfov = 2·atan(tan(fov/2)/M)`）；步枪与微冲（`m4`/`ak`/`wsp`/`knell`/`latron`）支持五种随附的 1× 光学瞄具（`panoramic` / `holo2` / `osight` / `cobra` / `aurora`）和独立瞄具包，持久化于 `ParkourConfig.optic_1x`。

---

### 3.2 架构解耦红线与扩容扩展点（反耦合铁律）

为支撑后续持续扩容（更多武器/涂装/配件、更多角色与地图、在线联机模式与更多玩法设置），任何新功能必须遵守以下架构边界，防止文件膨胀与耦合爆炸：

1. **单一真源注册表（禁止跨模块硬编码 ID 分支）**
   - **武器与皮肤**：武器注册与战斗数值由项目本体独占，外观作者不得增删武器。维护现有武器时只在 `weapons/definitions/`（`standard_weapons`、`special_weapons`、`melee_weapons`、`weapon_skins`）、`weapons/geometry/` 与 `WeaponSpecs` 登记完整数据标量与能力标志（严禁在 `melee_combat.gd`/`mobility_effects.gd` 中硬编码武器类型特判或字符串前缀编码）。严禁在 `main.gd`、`runner_rig.gd`、`viewmodel_rig.gd`、`reticle_canvas.gd`、`weapon_combat.gd`、`ballistics_solver.gd` 或 `offline_round.gd` 中散落 `if gun_id == "awp"` / `"knell"` / `"bow"` 类分支。
   - **地图注册表（`CircuitMaps.MAP_SPECS`）**：每张地图通过 `MapSpec` 统一声明 `id`、`tag`、`name`、`menu_label`、`tip`、`theme`、`has_match`、`restrict_loadout`、对战图的 `rival_count`、`default_spawn` 与 `layout_key`。竞技场布局统一实现 `build(parent, grid, font, mats)` 并返回出生点、导航、地图规模和交战距离。`main.gd`、`WorldBuilder`、`CircuitTheme`、`OfflineMapPanel` 一律查询 `MapSpec`，严禁散落 `map_id == 0` / `idx == 1` / `== "MONDSTADT"` 二元特判。
   - **角色元数据**　`Roster` 只管理基础模板和镜头构图。`CharacterSkins` 从 `characters/<id>/character.json` 加载完整新角色，禁止把自定义 ID 插进 `Roster.NAMES` 破坏协议索引。配装中的 `hero` 选择骨架和命中体型，`character_id` 为整套角色 ID，默认 `default`。第一人称手部缓存按模板、独立角色和画质区分。
   - **外观包权限**　作者只可添加整套新角色、现有武器的完整模型皮肤、独立瞄具预设。禁止通过包添加武器、替换数值表、修改判定或单独微调配色、材质参数、音效、动作与布料。武器清单不得指定脚本。游戏原有九套程序化外观及固定表现由 `weapon_skin_manifest.gd` 内部绑定，第三方武器包提供完整 GLB。审核过的内置 GLB 可用配套着色器。规则和目录见 [外观包指南](project/skins/README.md)。

2. **高内聚单职责拆分与文件体量上限（防止巨型文件拖垮协作）**
   - **文件体量红线**：新增或迭代 GDScript 应保持单一职责，**软上限 `~350` 行、硬警戒线 `500` 行**；达到警戒线时优先按职责抽离独立子模块，禁止向现有协调器不断堆叠分支。新增 helper 类一律通过 `const X = preload("res://...")` 显式引入，不依赖编辑器生成的 `global_script_class_cache.cfg`，确保仓库克隆后双击即玩零失败。
   - **32-tick 权威云服边界（联机设计根基）**：
     - 输入包契约：`player/player_input_frame.gd`（`PlayerInputFrame`，含 `tick`、`move_axes`、`yaw/pitch`、按键位掩码、`weapon_slot` 与序列化接口）作为客户端 240 Hz 预测与云端 32-tick 权威仿真的统一指令边界；
     - 统一战斗血盾组件：`core/health_shield_component.gd`（`HealthShieldComponent`）是玩家、AI 对手、训练靶子与未来远端联机角色的唯一生命/护盾/减伤/延迟回盾计算真源，禁止在各实体重复复制血盾公式；`ArenaRival` 通过 `eliminated` 信号与对局解耦，严禁 `get_parent()` 向上穿透；
     - 配置持久化与内存状态解耦：`core/settings_store.gd` 专职 JSON 磁盘读写；`ParkourConfig` 负责机动/血量公式单真源，`LoadoutManager.sync_live_tuning()` 保证配置页改动实时同步至当前激活配装槽，不发生切回游戏静默回滚。
   - **核心模块职责拆解**：
     - 玩家移动与战斗：`parkour_movement.gd` 委托 `ground_slide_solver.gd`（地面滑铲与动量响应）与 `air_control_solver.gd`（Aim Glide 悬空与空控）；`player_controller.gd` 委托 `action_cancel_policy.gd`（全动作打断策略）；`weapon_combat.gd` 委托 `loadout_inventory.gd`（槽位/弹匣管理）、`bow_charge_controller.gd` 与 `smart_lock_scanner.gd`；
     - 第三人称骨架与角色表现：`runner_rig.gd` 委托 `rig/runner_facing.gd`（3P 自由奔跑面向）、`rig/runner_pose_solver.gd`（躯干/骨盆/头部程序化姿态）与 `rig/melee_pose_library.gd`（按风格扩展的近战/枪托 3P 动作）；`playable_avatar.gd` 委托 `avatar_shader_driver.gd`（GPU 微颤、16 槽防穿插端点与面部表情驱动）；
     - 对局与 UI：`world/offline_round.gd`（动态人数计分板与玩家复活协议）↔ `world/rival_ai_controller.gd`（AI 寻路与射击，显式注入 `TacticalAudio`）；`presentation/showcase_camera_controller.gd`；`ui/offline_map_panel.gd` 与 `ui/settings/` 4 个独立配置页。

3. **禁止跨模块访问私有成员（`._*`）与上行树穿透**
   - 外部调用方严禁访问 `hud._start_overlay.*`、`bot._body_col`、`pool._*`、`xpbd._gust_timer`、`_stride._rapid` 或 `get_parent().world` 等私有字段与隐式树结构，一律通过明确公开方法/信号通信（如 `xpbd.apply_gust()` / `xpbd.clear_topology()` / `stride.carry_ankles_for_yaw()` / `rival.eliminated` / `TargetBot.get_aim_point()`），防止内部重构触发级联崩溃。

---

## 4. 角色资产矩阵、布料拓扑与武器配置

### 4.1 可选角色（9 个内置骨架模板及原创完整角色隼翼）

全部 9 名官方二次元角色均通过 `playable_avatar.gd` 从共享 15 关节驱动骨架重定向（外加 8 个左右手握把/食指扳机关节 = 23 基础关节），按三档体型选择射击判定，共用移动胶囊，体型不改变跑速、弹道与生命值。原 5 名自研 Atelier 角色（霁锋/绮奏/澜汐/绯烬/夜棠）与玩家可选战甲已从出战池移除；电脑对手固定使用战甲（`runner.res` 72,666 面近景 / `runner_far.res` 5,816 面远景，9 m 内近景 / 12 m 外远景）。

| ID | 名称（来源） | 性能档三角面 (`_play.res`) | 满配档三角面 (`_detail.res`) | 蒙皮关节 | 布料 / 头发物理拓扑 | 主着色器 |
|---|---|---:|---:|---:|---|---|
| `kestrel` | 隼翼（原创） | 17,188 | 100,148 | 复用 `keqing` 布局 | 独立双档装甲、头盔、双推进器与手套 | 8 个 StandardMaterial3D 材质表面 |
| `keqing` | 刻晴（原神 · 默认） | 19,979 | 79,916 | **148** | `16×4 Panel` 百褶裙 + 统一 `3×5 Cloak` 开放二维莲瓣披风 + 4 束分层双马尾 `TailL0/L1/R0/R1` + 2 条独立 5 节 `Ribbon0/1` | `keqing_toon.gdshader` + `keqing_outline.gdshader` |
| `nahida` | 纳西妲（原神） | 30,591 | 119,292 | **133** | 非对称前短后长 `16×4 Panel` 莲瓣钟形裙 + `5×5 LeafCape`（25 关节、16 气动面片）叶翼披风 + 6 节侧马尾 `Pony` + 冠部防穿地凸包 + 专属展示站姿 | `toon.gdshader` / `toon_doublesided.gdshader` + `toon_common.gdshaderinc` |
| `furina` | 芙宁娜（原神） | 33,542 | 134,168 | **147** | `16×4 Panel` 礼服腰摆 + 独立双侧 `2×6 TailCoatL/R` 枫丹燕尾 + 4 束分层 240 Hz XPBD 垂地长发 + 8 指握把 + 3D 校准 Face SDF + 真实 PMX 眨眼 | `official_toon.gdshader` + `keqing_outline.gdshader` |
| `raiden` | 雷电将军（原神） | 22,573 | 90,292 | **150** | `16×4 Panel` 和风裙摆 + 右臂 `2×6 Sleeve` + 独立双侧 `2×6 TailCoatL/R` 垂摆流苏 + 统一中央 7 节长麻花辫 `Braid`（含发带同步）+ 双侧 4 节鬓发 + 8 指握把 + 3D 校准 Face SDF | `official_toon.gdshader` + `keqing_outline.gdshader` |
| `hutao` | 胡桃（原神） | 23,944 | 95,776 | **155** | `16×4 Panel` 往生堂衣摆 + 两条 4 节帽带 + 独立双侧 `2×6 TailCoatL/R` 双燕尾衣摆 + 4 束独立壳体双马尾 + 独立双侧鬓发 + 8 指握把 + 3D 校准 Face SDF | `official_toon.gdshader` + `keqing_outline.gdshader` |
| `aha` | 阿哈（崩铁 · 欢愉星神） | 57,941 | 231,764 | **179** | `16×4 Panel` 蓬蓬短裙 + 独立 `2×6 TailCoatL/R` 燕尾 + `2×5 Bustle` 后蓬 + 5 节 `SashL/R` + 6 束分层 `HairL0..2/R0..2` | `hsr_aha_toon.gdshader` + `hsr_aha_eye_overlay.gdshader` |
| `firefly` | 流萤（崩铁） | 37,117 | 148,468 | **143** | `16×4 Panel` 独立百褶短裙 + 胸骨锚定独立双侧 `2×5 TailCoatL/R` 蝶翼后摆（与内裙实时层间推离）+ 4 束分层银发 + 8 指握把 + 3D 校准 Face SDF | `official_toon.gdshader` + `keqing_outline.gdshader` |
| `kafka` | 卡芙卡（崩铁） | 23,314 | 93,256 | **90** | `5×5 Cloak`（25 关节、16 气动面片）披肩大衣内外层统一布片 + 左右各 7 节独立垂袖 + 4 束分层酒红长发 + 双侧长刘海 + 8 指握把 + 3D 校准 Face SDF | `official_toon.gdshader` + `keqing_outline.gdshader` |
| `acheron` | 黄泉（崩铁） | 40,318 | 161,272 | **159** | `16×4 Panel` 不对称腰裙 + 左臂 `2×6 Sleeve` + 独立双侧 `2×6 TailCoatL/R` 长衣摆（内外层同步）+ 4 束分层长紫发 + 8 指握把 + 3D 校准 Face SDF | `official_toon.gdshader` + `keqing_outline.gdshader` |

黄泉、雷电将军、芙宁娜、胡桃、流萤、卡芙卡的 `_play.res` 与 `_detail.res` 需成对维护。修正腰部与远离手臂的衣料误绑时，保留真实袖口、衣摆内外层共用的权重及 `CUSTOM1` 接触参数。胡桃的硬帽沿计入 `head_support`，两侧垂带用 `HatRibbonL/R` 各 4 个 XPBD 控制点绑定头部，沿长度从刚性帽沿过渡到软带。8 个带骨位于手指骨之前，垂带末端不参与抬升整个人物。黄泉的燕尾控制点覆盖至两侧下摆。黄泉、雷电将军的 `Sleeve` 布片分别挂在前臂 7、13，按静止姿态的纵深投影到两列六行。12 个袖骨放在最后 8 个手指骨之前，更新模型时必须同步手指索引和骨骼包围盒。`fabric_motion.gd` 在 240 Hz 子步插值挂点，布片使用独立分组 7，保留手臂、躯干、裙摆及地面碰撞，允许手臂从胸前经过。

卡芙卡的 `CoatSleeveL/R` 使用独立的 7 节 XPBD 链，分组为 8、9，最后 8 个手指骨索引为 82–89。重烘焙时要同时更新 `Coat0`、`CoatIn0`、`Outfit0` 袖饰的权重和 `CUSTOM1`。大衣内外层同向重合，`lining_mode=1` 仅显示背面的内衬。黄泉的 `OutfitIn0` 使用 `lining_mode=2`，需要保留顶点色标记。与外层反向重合的三角形标红，同向标绿，其余标黑并保留双面。两档资源须同步检查翻折时的内衬和手指握把。

### 4.2 武器系统（15 把重做武器：12 主武器 + 3 副武器，定义于 `weapon_specs.gd` 与 `weapons/definitions/`）

默认初始武器为 `m4`（3 号槽位）；全武器默认后坐力极低（OW 参考，格洛克与圣装远古丧钟 带真实后坐力），常规枪械腰射带动态散射、开镜消除瞄准误差，伤害打盾与打血 1:1 不区分。

| 键位 | ID | 武器（类别） | 射击模式 | 射速 / 周期 | 单发伤害 | 弹匣 | 换弹 | 专属机制 / 瞄具 |
|---|---|---|---|---|---:|---:|---:|---|
| `1` | `awp` | AWP（主 · 狙击枪） | 点射 | 拉栓 `0.5s`（120 RPM） | `175` | `5` | `3.0s` | 真 `3.0×` 光学镜；可选 `classic` / `m200_phantom` 皮肤 |
| `2` | `barrett` | 巴雷特（主 · 狙击枪） | 点射 | 无拉栓 `210` RPM | `125` | `8` | `4.0s` | 真 `3.0×` 光学镜 |
| `3` | `m4` | M4（主 · 步枪 · 默认） | 连射 | `600` RPM | `35` | `35` | `2.0s` | 支持 5 款 1× 瞄具 |
| `4` | `ak` | AK（主 · 步枪） | 连射 | `450` RPM | `45` | `30` | `2.0s` | 支持 5 款 1× 瞄具 |
| `5` | `wsp` | WSP（主 · 微冲） | 连射 | `800` RPM | `30` | `50` | `2.5s` | 支持 5 款 1× 瞄具 |
| `6` | `knell` | 圣装远古丧钟（主 · 杠杆步枪） | 双连发 | 综合 `200` RPM | `45 × 2` | `20` | `2.0s` | 满伤距离内每发爆头 67.5，支持 1× 瞄具 |
| `7` | `latron` | 拉特龙（主 · 特殊步枪） | 点射 | WF 原版 `250.2` RPM（4.17 rps） | `70` | `15` | `2.4s` | `1.5×` 精确倍率 + 5 款 1× 瞄具 |
| `8` | `bow` | 复合战弓（主 · 弓箭） | 蓄力释放 | 最长拉弓 `2.5s` | `50–300` | `10` | `1.5s` | 默认 `50`，每拉 `0.5s` 增加 `50` 伤（`50/100/150/200/250/300`）+ 5 段蓄力准星环 |
| `9` | `smart_pistol` | 智慧手枪（主 · 自瞄武器） | 点射 | `300` RPM | `15` | `25` | `3.0s` | 自动锁定并瞄准 `70m` 内相机视野中最近无遮挡敌人 + 2D 实时锁定框 |
| `0` | `deagle` | 沙漠之鹰（副武器） | 点射 | `260` RPM | `80` | `7` | `2.5s` | OW 极低后坐力重型手枪 |
| `-` | `furis` | 弗里斯（副武器） | 全自动 | `600` RPM | `20` | `50` | `2.0s` | OW 极低后坐力全自动手枪 |
| `=` | `glock` | 格洛克（副武器） | 三连发 | 综合 `540` RPM（组内 900 + 间隔 0.133s） | `35` | `24` | `3.0s` | **带真实上跳与微横摆后坐力**的三连发手枪 |
| `[` | `725` | 725 双管霰弹枪 | 连射 | 无冷却 | `10×10` | `2` | `2.0s` | 按住连发双管，30 / 50 米阶梯衰减 |
| `]` | `sk12` | SK12 全自动霰弹枪 | 全自动 | `360` RPM | `10×6` | `15` | `0.5s + 0.3s/颗` | 装满空仓 5 秒，开火可打断 |
| `\` | `flux` | 极光充能步枪 | 单次充能 | `26` RPM | `5×3 + 80` | `6` | `4.0 / 5.1s` | 每次耗 2 格，3× 镜 |

### 4.3 随仓直玩完整性清单（克隆即玩）

- **离线资源**　`project/.godot/imported/` 随仓分发，175 份导入配置各对应一份导入资源和 `.md5`。清理素材前还需检查蒙德城按表面名加载的纹理、FBX 和 GLB 内嵌路径、皮肤清单及 `tools-archive` 的调用。删除源资源时一并移除对应导入记录和 `uid_cache.bin` 中的失效路径，保留其他资源的 UID。
- **便携引擎与轻量 Release 导出**：`tools/godot/Godot_v4.4.1-stable_win64.exe.zip`（66.07 MB）+ `tools/godot/_sc_` + [启动试玩.bat](启动试玩.bat) / [打开Godot编辑器.bat](打开Godot编辑器.bat)；另配 [project/export_presets.cfg](project/export_presets.cfg) 与 [构建发布包.bat](构建发布包.bat)，安装 4.4.1 Windows Release 导出模板后可一键导出约 `435 MiB`（`WARGAME.exe` + `WARGAME.pck`）的独立 Windows Release 发布包（输出至已 gitignore 的 `dist/`）。
- 五个批处理入口共用 [启动试玩.bat](启动试玩.bat) 中的环境准备逻辑。编辑器与构建脚本通过 `call` 加 `--prepare` 获取路径并按需补齐引擎文件，本地服务器使用 `--local-server`。批处理文件保持 UTF-8 无 BOM 和 CRLF。
- `project/import/weapon_textures.gd` 是 7 款武器 GLB 的编辑器导入脚本。按材质去重，转为无损 `PortableCompressedTexture2D` 前后比较格式、尺寸、mipmap 和全部字节，有任意差异就保留原始贴图。更新时同步提交 GLB 的 `.import` 和 `.godot/imported` 下匹配的 `.scn`、`.md5`。构建时排除该编辑器脚本。
- **完整素材包**　包含 18 个角色烘焙模型、2 个对手战甲、纳西妲 FBX、阿哈与刻晴 GLB、蒙德城 19 个分区和风车网格、远景及寻路资源。武器目录包含 8 个基础 GLB 和 15 张 PBR 贴图，皮肤目录另有 8 个 GLB。项目含 32 个 `.gdshader`、12 个 `.gdshaderinc` 和 229 个 `scripts/` 运行时脚本。

---

## 5. 布料、渲染与动画核心技术不变量（防踩坑清单）

修改 `characters/` 或 `shaders/` 前必须确认以下不变量不被破坏：

1. **坐标系与 `AvatarLayout` 单一真源**
   - `avatar_layout.gd` 源坐标为米制（`+Z` 朝前，`+X` 朝左），运行时经 `Layout.TURN = Basis(Vector3.UP, PI)` 映射到 Godot `-Z` 前向空间。
   - `project_sheet_uv()`、`project_strand_t()`、`sample_strand_abs_x()`、`panel_bottom_at()` 是离线烘焙与运行时布料映射的唯一权威接口，禁止在两处各自维护近似公式。
   - Open 2D 布片列顺序遵循 `-X -> +X`（如 `Cloak`、`LeafCape`、`TailCoatR`），保证切向量 `u = col1 - col0` 与外法线绕向一致。

2. **XPBD v3 求解器与裙摆约束（`xpbd_cloth.gd` / `panel_solver.gd` / `fabric_motion.gd`）**
   - **240 Hz 动量守恒 XPBD**：所有长发、飘带、披风与二维开放布片走统一 SoA 粒子池 + 真实拉格朗日乘子累加（`edge_lambda`），保证不同迭代数下柔度一致。
   - **零 180° 翻转铁律**：发链与飘带采用最短弧时序平行传输 + 南极地面切向正则化；二维布片采用连续时序投影切向帧 + 子步无关四元数角速度平滑（`sheet_slew`），防止 153°–179° 扭转爆跳与急弯褶皱闪烁。
   - **发丝与织物次世代着色链**：`npr_lighting.gdshaderinc` 通过 `live_hair_up()` 依据 `rest_y` 屏幕空间梯度重建实时形变后的发束切向，使双叶 Kajiya-Kay 天使环高光随奔跑/子弹跳中飘扬的发丝无缝弯曲，并叠加 `hair_backlit_rim()` 逆光发丝透光轮廓；`cloth_shading.gdshaderinc` 提供双叶掠角丝绒/缎面高光 `velvet_sheen()`、深褶皱 AO 阴影与受 `v_contact_shift` 驱动的 GPU 微颤法线偏折（`fold_cloth_normal()`），全面覆盖 `official_toon.gdshader`、`hsr_aha_toon.gdshader`、`keqing_toon.gdshader` 与 `toon_common.gdshaderinc`（注意 Godot 4.4 规则：`fragment()` 写入的 `v_live_hair_up` 必须由 `light()` 显式传参进入辅助函数，不得在辅助函数体内直接作为 `in` 实参读取）。
   - 刻晴原版的 `keqing_play.res` 与 `keqing_detail.res` 使用相同的 18 个表面。重新烘焙时，在细分结束、蒙皮变形前将表面 0–9 的 `ARRAY_TEX_UV2` 写成局部顶点的 `(x, y)`（米）。归档脚本对原版会回退到主 UV，需要补上这一步。表面 0–7 的面部主材质、描边、眉睫透发与边缘光由 `AvatarMaterialLibrary` 逐实例收集，统一接收 `expression`。刘海使用头部朝向，双马尾按静止高度向发梢渐进混合实时切向。共用的 `avatar_detail.gdshaderinc` 仅在纹素放大时重建颜色，保留硬件采样的透明度。
   - **防撕裂与层间隔离**：二维布片包含多列水平拱弯约束（`c ↔ c+2`）与根部对称宽幅稳定；外层披风/飘带与内层实时 `16×4 Panel` 裙摆做逐子步层间推离；`OuterSheet` 启用冠状面后背保护，防止 360° 空中转体时披风甩穿胸口或步枪。
   - **跑动发束与背部布面**：`fabric_motion.gd` 向 XPBD 分开传入角色速度与世界风。空气动力使用相对风速，发束接触按平滑水平速度（1.5–3.5 m/s）或转身角速度（1.5–3.5 rad/s）渐入。保留原粒子间排斥，`cloth_collision.gd` 额外按布格包围盒筛选，将发束线段投影裁剪到两个三角面上，沿朝外法线留出 34 mm 间距，单次接触每端最多修正 8 mm。新增背部布片须保持运行时列向量叉乘行向量朝外。
   - **跨步时的裙摆支撑**：`panel_solver.gd` 用两侧大腿夹角驱动快起慢收的支撑量，髋部离地低于 72 cm 或双膝抬高时减弱，给滑铲和翻滚留出空间。约束求解前，仅将腰带以下的目标点向外偏移最多 25 mm，保持腰线、骨骼缩放与现有布料约束。
   - **静止零漂移**：风场相位与 Strouhal 涡街扰动受角色运动速度门控（静止漂移 < 0.06 mm）；轴向应变率采用阈值化 Rayleigh 阻尼，地面贴地滑行采用速度混合各向异性库仑摩擦。
   - **性能与掉帧安全**：9 个身体变径胶囊采用预分配 SoA + 保守 AABB 宽相裁剪，热循环严禁动态分配数组/字典；掉帧时 `fabric_motion.gd` 按 240 Hz 插值全 15 根骨骼（含双臂与双腿），防止摆臂/抬膝隧穿布料。

3. **GPU 次级防穿插与着色器规范**
   - `garment_fit.gdshaderinc` 结合 `garment_obstacles.gd`（为第三人称玩家采集附近最多 4 个世界轴对齐静态盒体侧面）对活动布料顶点做躯干/四肢/武器/地面/墙体二次投影。
   - `CUSTOM0` 存储平滑平均法线（供 `*_outline.gdshader` 沿平滑法线外扩描边，消除棱角裂边），顶点色 Alpha 存储离线接触阴影 AO。改动烘焙逻辑时严禁丢失 `CUSTOM0` 或顶点数/通道布局。
   - **GLSL 严格防 UB**：`smoothstep(edge0, edge1, x)` 必须保证 `edge0 < edge1`；`dFdx`/`dFdy` 仅可在 `fragment()` 的非发散控制流中使用（用于有符号一阶曲率褶皱阴影与缎面织纹高光）。
   - `npr_math`、`npr_lighting`、`cloth_shading` 共用基础数学、角色灯光和织物响应。主光按视空间方向与 `main_light_direction` 匹配，主光乘底色后和高光一并写入 `SPECULAR_LIGHT`，`DIFFUSE_LIGHT` 只累计受限补光。展示棚与竞技场切换时同步更新全局方向。
   - `keqing_pose` 统一姿态变换，`outline_common` 按投影和视口高度限制描边像素宽度，`rim_common` 还原 Reverse-Z 深度。`hard_surface` 只接收原始高度的一阶梯度，滤波权重不得进入求导输入。战甲和枪械使用独立材质，只有远景战甲启用 `far_suit`。
   - `garment_fit.gdshaderinc` 必须独立保留实例槽 0–15、`wall_limits[8]`、`global uniform vec4 cloth_flutter` 及逐行声明格式，供历史 GPU 接触探针直接解析；`actor_flutter.z < 0` 时才回退到全局 `cloth_flutter`。角色微颤在 `fit_costume()` 碰撞钳位前执行，且 `mask.x` 混合须以微颤后的 `base_q` 为基准。

---

## 6. 离线工具恢复与无头验收方式

为保持主仓库纯净，所有 19 个离线验证、烘焙、基准与视觉检视脚本均已从主分支工作区移除，但完整归档在轻量 Git 标签 **`tools-archive`** 的 `tools/` 目录下（仅 217 KB 纯文本脚本，不含二进制历史）：

- **纯无头可用（可随时按需临时恢复执行，零弹窗）**：
  `verify.gd`、`verify_motor.gd`、`verify_camera.gd`、`verify_stride.gd`、`verify_support.gd`、`verify_motion.gd`（不带 `--gpu-contacts`/`--record`）、`verify_avatars.gd`、`verify_topology.gd`、`verify_cloth.gd`、`bake_suit.gd`、`atelier_occlusion.gd`、`pmx_to_glb.py`。
- **使用 Vulkan 图形设备的检查（可直接运行，完成后关闭并清理）**
  `verify_walls.gd`、`verify_motion.gd -- --gpu-contacts`、`gpu_contacts.gd`、`bench.gd`、`inspect_runner.gd`、`inspect_wardrobe.gd`、`inspect_grip.gd`、`bake_avatars.gd`（Godot 4.4 无头后端无法读取 FBX 眼部 BlendShape）。

归档 `gpu_contacts.gd` 早于 `cloth_flutter`。临时副本生成 Vulkan 计算着色器时，将 `global uniform vec4 cloth_flutter` 和实例参数一起写入每帧数据，并将 `uniform vec4 actor_flutter = ...` 声明替换为 `const vec4 actor_flutter = vec4(0.0, 0.0, -1.0, 0.0)` 以启用兼容分支。参数名用 `strip_edges().trim_suffix(";")` 清理。`cloth_flutter` 用 `actor._shader_driver` 当帧的 `_flutter_dir.x`、`_flutter_dir.y`、`_flutter_amp`、`_flutter_phase` 组成 `Vector4`。运行时不能用编辑器专用的 `global_shader_parameter_get()`。其余参数仍从模型读取，保持原始接触阈值。

归档的 `verify_avatars.gd` 仍依赖旧版 `game.fitting` 和四档画质，不能直接用于当前展示棚。验收角色时可用 `RunnerRig.choose()`、`set_detail()` 和 `ViewmodelRig.set_avatar()` 覆盖 9 人、两档、双视角及切换武器，另用 `verify_topology.gd` 核对网格。仅在系统临时副本内把 `check_quality()` 改为两档循环，上界和缺失继承期望均为 1。生产配置写入 `graphics_schema=2`，旧值 0/1 保留，2/3 映射为 1。

归档的 `verify_motor.gd` 在空中用 `Vector3.BACK` 验证前滚反向转弯，当前默认视角会触发后空翻。验证原前滚断言时，可在临时副本的 `tick()` 内、`buffer.tick_buffers(DT)` 前设置 `camera.yaw = PI if direction == Vector3.BACK and buffer.roll_buffer > 0.0 else 0.0`。另用默认视角验证空中后退翻滚进入 `BACKFLIP`，保留两种动作的区别。

战斗回归时，比较 AWP 原地、切手枪再切回、切刀再切回三组。首发后 250 ms 均不能开火，500 ms 均可开火。M4 剩 3 发换弹，重按当前槽后应补至 35 发，翻滚取消后仍为 3 发，子弹跳保留换弹。智慧手枪在第三人称下对近距离躯干锁定，矮墙挡枪口时应命中墙，无遮挡应造成 15 点伤害。

### 标准无头临时运行模板（PowerShell，零弹窗 + 自动清理）

```powershell
$ErrorActionPreference = 'Stop'
$tmp = Join-Path $env:TEMP ('verify_cloth_' + [guid]::NewGuid().ToString('N') + '.gd')
try {
    # 归档脚本默认枚举当前为空的 CUSTOM。全员回归改用 NAMES，避免空跑。
    $src = & 'C:\Program Files\Git\cmd\git.exe' show 'tools-archive:tools/verify_cloth.gd' | Out-String
    $src.Replace('var heroes := Roster.CUSTOM.keys()', 'var heroes := Roster.NAMES.keys()') | Set-Content -Path $tmp -Encoding UTF8
    $env:APPDATA = (Resolve-Path 'tools\godot\appdata').Path
    $env:LOCALAPPDATA = (Resolve-Path 'tools\godot\localappdata').Path
    & '.\tools\godot\Godot_v4.4.1-stable_win64_console.exe' --path project --headless --audio-driver Dummy --script $tmp
} finally {
    if (Test-Path $tmp) { Remove-Item -LiteralPath $tmp -Force }
}
```

> 若脚本内部 `preload`/`load` 引用了同目录其他工具脚本（如 `bake_avatars.gd` 依赖 `atelier_occlusion.gd`），则一并临时提取至 `%TEMP%\wargame_tools_<guid>\` 并在 `finally` 中 `Remove-Item -Recurse -Force` 整目录清除。

---

## 7. 关键演进里程碑（Git 锚点）

| Commit | 里程碑内容 |
|---|---|
| `d9aac55` | Gen-3：升级 Forward+ HoYoverse PBR-NPR、`CUSTOM0` 平滑法线描边、THE FINALS 干净竞技场与清晰全息瞄具 |
| `e82de0c` | Gen-4：加入星铁欢愉星神阿哈、CF M200-幻影狙击皮肤、Warframe 跑酷 2.0（子弹跳/空中瞄准/贴墙蹬墙）全面重构 |
| `7706e0c` | 官方 HSR 4.7 阿哈 PMX 管线重建、Forward+ 专属着色器与 0 失败 GPU 接触校验 |
| `cc87e2b` → `b9c7af5` | 布料三阶段大改：`16×4 Panel` + 240 Hz XPBD 独立二维布片/发链、阿哈服饰完全解耦与动态褶皱法线着色 |
| `607241e` | 落实 Codex 审查 P0–P2 全部升级：消除 153°–179° 翻转、真实 XPBD 乘子、重心权重、宽相 AABB（-15% CPU）与有符号曲率着色 |
| `83f9a37` | 刻晴（148 关节）与纳西妲（133 关节）解耦二维 XPBD 披风与 `16×4 Panel` 裙摆、XPBD v3 求解器与 2.82M 探针全过（离线脚本最终存档点） |
| `4a8e1a9` | 清理全部预览图与离线脚本，收敛为纯净双击即玩仓库 |
| `6d1e059` | 新增 `AGENTS.md` 持久化协作与调试规范，刷新 `README.md` |
| `889067d` → `d82141a` → `83ca7cc` | 第一轮 Codex `gpt-6.3-astra` 全仓深审与三批落地：拆出 15 个高内聚 GDScript 与 7 个公共 `.gdshaderinc`，清零全部 GLSL UB/分支求导，统一主光源与画质升级，落地 3D 空间音效、活跃特效池、逐目标命中分类、命中停顿保点射、`screen_relative` 鼠标与全 8 角色 0.0000 mm 静置布料（18/18 无头验证 0 失败） |
| `1d8d00f` | 收敛为「性能 / 满配」两档画质，接入 2K CC0 VRAM 压缩 PBR 地图材质包并去 Triplanar，升级 `MeshBatcher` 世界坐标 UV/切线与斜坡合批 |
| `d5c8567` | 第二轮批次一（运行时修复与核心拆分）：修纳西妲 RG 法线解码与双面判面、120 Hz 裙摆 + 240 Hz 固定步长 XPBD、休眠静态端点、近战边沿锁存、命中停顿点按、第一人称低顶保护、四向斜坡 0% 拉伸与 22 份 BC7 升级；拆出 `cloth/`、`rig/`、`geometry/`、`combat_feedback_router`、`capture_director`（13 套归档脚本 + 专项探针 0 失败，8 角色静置漂移 0.0000 mm） |
| `ea70139` | 第二轮批次二（内容与表现层扩容拆分）：新增 51 个脚本与 2 个独立子弹跳着色器（累计 138 GDScript、24 `.gdshader`、10 `.gdshaderinc`），拆出 `layouts/`、`tailoring/`、`materials/`、`definitions/`、`geometry/`、`maps/`、`prefabs/`、`vfx/`、`audio/`、`scopes/`、`telemetry/`，落地狙击皮肤持久化、改键冲突互换与整组校验、固定种子无头可测音效合成、速度线可见性门控（13 套归档脚本 + 全模块探针 + 22 次切图 `delta=0` 零泄漏全过） |
| `b9dd01a` | Warframe Parkour 2.0 第三人称全细节复刻 + 9 项战斗/手感大改（FOV 65–120、翻滚/子弹跳打断铁律、全武器腰射惩罚、三角洲行动 4 款一倍镜、按键可清空、WF Conclave 0.7–1.3 机动/血量换算、统一 100 血+100 盾与击杀回满、11 把武器 200 EHP 重平衡与距离衰减） |
| `a06e4a4` | ① 全身联动奔跑动力学重构（修复手臂 112° 相位错位，建立对侧相锁摆臂 + 180° 肩盆反相倾角 + 双频脊柱/骨盆起伏 + 头部自然微动稳定 + 双手八字小跑/单手惯性摆枪）；② 子弹跳改为严格「蹲下/地面滑铲/空中滑铲 + 跳」触发，实装完整空中滑铲 `AIR_SLIDE`（前冲爆发、飞踢姿态、飞踢判定、空中旋风斩、落地无缝转滑铲）；③ 删除全部 5 名自研 Atelier 角色与玩家战甲选项，拉取并烘焙 6 名官方星铁/原神角色（流萤、卡芙卡、黄泉、芙宁娜、雷电将军、胡桃）组成 9 名全官方 3×3 阵容，配套通用 `official_toon.gdshader`、真实 PMX 眨眼向量与 240 Hz XPBD 布料/头发（全 9 角色 `0.00000 mm` 静置漂移、全套回归 0 失败） |
| **蒙德城实景大地图** | 新增 11 号特色大地图 **蒙德城（MONDSTADT）**：离线烘焙原神官方 1:1 蒙德城 3D 城池（`170×232 m`、正门/喷泉广场/商业街/西风骑士团/风神像广场/西风大教堂全高低差立体结构，Godot CW 绕向与 `ConcavePolygonShape3D` 网格碰撞）+ 4 块官方提瓦特周边地形远景（`1.1 km` 果酒湖群山视野）+ 动态果酒湖水体着色器 `cider_lake_water.gdshader` + 建筑微细节 PBR 增强着色器 `mondstadt_city.gdshader` + 可行可跑酷果酒湖石桥 + 3 座实时旋转风车；全面升级 `circuit_maps`/`offline_round`/`arena_rival`/`main`/`graphics_quality`/`ballistics_solver` 支持大尺度多高程地图、动态自定义出生点、2.5 m 连通多高程 A* 寻路与 AI 贴地爬坡（30/30 出生点连通、12 图切换与核心回归 0 失败） |
| **历史基线清理** | 将历代废弃二进制历史（旧 Atelier 资产、旧未压缩贴图与预览图）压缩合并为单提交洁净基线并保留轻量文本脚本归档标签 `tools-archive`，大幅削减 `.git/` 与克隆体积 |
| **12 武器库全面重做** | 删除旧 11 把武器与霰弹资产，重做为 **9 主 + 3 副共 12 把固定数值武器**（AWP / 巴雷特 / M4 / AK / WSP / 旧版圣装丧钟与拉特龙 / 2.5s 阶梯蓄力弓箭 / 50m 视野自瞄智慧手枪 / 沙漠之鹰 / 弗里斯 / 带真实后坐力 540 RPM 三连发格洛克）；落实 OW 极低默认后坐力、腰射动态散射 + 满开镜严格 `0.0 rad` 精准、真 `3.0×` 光学倍率镜与盾血同伤（47/47 无头校验 + 主场景全图全枪冒烟 0 错） |
| **主界面、10 槽位配装与阵亡换装复活** | 重构开局主菜单为四选项中枢（`离线模式` / `配装` / `配置` / `在线模式[蒙德城混战]`）；`TuningPanel` 整合 `画面 / 灵敏度 / 声音 / 按键` 四合一配置中心并实装 `TacticalAudio` 主音量/音效音量/静音控制；新增 10 槽位持久化配装系统（`LoadoutManager` + `LoadoutPanel`：自定义方案名、角色、机动与生命、主武器/皮肤/1×瞄具、副武器/皮肤、3D 实时预览）；对局按出战配装切换主副武器，阵亡后弹出 `RespawnOverlay` 允许任选 10 套已保存配装复活 |
| **防耦合架构重构** | 新增 `AGENTS.md` §3.2 架构解耦红线，全仓消灭跨模块武器/角色硬编码分支与私有成员直访（`hud._start_overlay.*`/`bot._body_col`）；落地多武器通用皮肤描述表（`WeaponSpecs.weapon_skins` + `WeaponSkins.get_skin_descriptor` + `ViewmodelRig.set_weapon_skin`）与 `Roster.showcase_profile` 单真源；抽离 `BowChargeController`、`SmartLockScanner`、`ShowcaseCameraController`、`RivalAiController`、`OfflineMapPanel` 与 `ui/settings/` 4 个独立配置页，统一 `HudStyles` 菜单样式原语，核心协调器体积下降 28%–74% |
| **Warframe 跑酷 2.0 1:1 复刻** | 完整补齐后空翻（地面右键+S/空中S+翻滚带真实 0.48 m 离地弧线与第三人称展体动作）、侧翻、空中 Aim Glide 3.0s 悬空缓降（平滑抑制上升初速、支持换弹滑翔、Glide-Roll 及与 6.0s 贴墙吸附共享滞空池）、翻滚 0s 地面无缝连滚 + 每滞空段限 1 次 + 75% 减伤、子弹跳 0.45s 内置 CD 与空中跳共享池、20 m/s 重落地硬直与无伤取消、0.50s 滑铲加速 CD 与 HUD 实时滞空条（37/37 120 Hz 无头测试全过） |
| **全 7 名非标杆角色精修至刻晴/阿哈水准** | ① 彻底修复 6 名官方扩展角色（芙宁娜、雷电将军、胡桃、流萤、卡芙卡、黄泉）此前 100% 顶点误绑 `2:Head` 僵直雕像缺陷，逐一重构定制解耦骨骼与布料拓扑（芙宁娜/胡桃/雷电将军/黄泉 `2×6` 双燕尾布片、雷电将军中央统一 7 节麻花辫 `Braid` + 发带同步 + 鬓发、流萤胸骨锚定 `2×5` 蝶翼后摆 + 独立百褶裙推离、卡芙卡 `5×5` 25 关节披肩大衣内外层统一布片），全量重算 15 肢体平滑蒙皮 + 8 握把/扳机指骨 + `CUSTOM1` GPU 防穿插权重 + `boot_support`/`head_support`（保留全部官方 PMX 眨眼向量）；② 纠正旧版通用 `face_sdf.png` 水平极性反转与鼻子偏移问题，基于各角色真实 3D `Face0` 网格逐一烘焙 512×512 3D 对称校准 Face SDF；③ 升级 `official_toon.gdshader` 与 `official_material_builder.gd` 至 Gen-3 肖像级水准（额头刘海投影、鼻尖微影、唇彩高光、各角色专属宝石瞳辉与角膜反光、发冠至发梢渐变、丝绒/绸缎菲涅尔光泽、选择性元素微光与大衣内衬无重影描边）；④ 同步精修纳西妲（新增 `head_support` 冠部防穿地凸包、专属展示站姿、肖像面部细节与四叶草碧瞳增强、内衬赛璐璐着色）；全 9 角色通过 `verify_topology.gd`（0 裂缝/0 翻面）与 `verify_cloth.gd`（全 6 帧率 0 失败、`0.0000 mm` 静置漂移、`0.0000 mm` 布片解耦） |
| **双图精简与 1.65M 面高清蒙德城完整复原** | ① 删除全部 10 张旧程序化竞技场地图（`corona`–`nexus`）及废弃 `circuit_stadium`/`circuit_navigation`/`circuit_layout_base`，收敛为 **`00 训练场（靶场）`** + **`01 蒙德城`** 双地图架构并精简 `OfflineMapPanel` 与 `CircuitTheme`；② 彻底淘汰旧版 10,277 面远景 HLOD 蒙德城（292 KB + 单张 1K 图集），接入官方全细节 **1,649,383 三角面** 高清蒙德城 PMX 资产，重烘焙为 **8 分区视锥裁剪实心建筑块**（`99.990%` Godot CW 朝外法线、C++ `create_trimesh_shape()` 精确碰撞）+ **4 非实心植被/花坛/旗帜/喷泉水体带** + **7 座官方实时旋转风车**（3 座巨型风车 + 4 座城墙塔楼风车）+ **49 张原版 2K/1K 官方 VRAM BC7/BC5 贴图**（WebP 仅 4.67 MB，含官方 `walltrouble_n` 法线与天空岛 `Area_Celestia_SkyIsland`）；③ 新建 `mondstadt_hd.gdshader`（8 类材质物理分型、窗户玻璃高光与路灯微发光）、`mondstadt_foliage.gdshader`（双面 Alpha Scissor、微风摇曳与逆光透射）、`mondstadt_fountain_water.gdshader`（喷泉/风神像水池动态波纹），挖空 `mondstadt_vista.res` 中央旧山包并无缝对接正门果酒湖石桥；④ 基于真实 3D 物理射线烘焙 `mondstadt_nav.res`（3,537 连通多高程格 `-0.03..33.46 m`，8 标志性出生点 `28/28` 互通、全出生点贴地误差 `0.080 m`） |
| `8c31d30` → `a842d13` → `8b9c772` | ① 五大支柱次世代头发与布料升级（根稳梢柔梯度、每束独立相移/风阻、Strouhal 涡街波、跑酷气浪与蒙德城微风场、GPU `cloth_flutter` 高频微颤与实时切向 Kajiya-Kay 天使环）；② 1:1 Warframe 空中近战/贴墙飞扑斩/定向下砸与可扩展近战注册表（首发 **长匕首 `long_dagger`**）；③ 副武器合并为手枪/近战二选一，并实装持枪 **枪托近战（`gun_butt`）**（固定 50 伤、0.5× 范围、2.0× 僵直、更短空中突进与 3P/1P 全 9 态动画） |
| **深度解耦重构与 32-tick 联机根基（当前 `main`）** | ① 修复 4 处真实耦合 Bug 与零视觉损耗代码缺陷（设置页修改机动/一倍镜静默回滚、长匕首 `grip_point` 判别、1P 翻滚时长、站立冗余胶囊查询、阵亡面板每帧样式重建、AI 血条网格抖动、蒙德城 Trimesh 碰撞缓存使重载耗时从 `4.23 s` 降至 `1.09 s`）；② 正式确立 **Linux 云端 32-tick 权威服务器（上限 12 人、纯枪战+跑酷）** 为架构设计根基，新增 `PlayerInputFrame`、`HealthShieldComponent`、`SettingsStore`、`MapSpec`；③ 拆解巨型协调器为 11 个高内聚单职责模块（`runner_rig.gd` `724→437` 行、`parkour_movement.gd` `696→519` 行、`runner_weapon_pose.gd` `489→348` 行、`playable_avatar.gd` `384→310` 行），消除跨文件 `._*` 写入与 `get_parent()` 树穿透，全套步态/相机/9 角色布料零视觉降级回归全绿 |
