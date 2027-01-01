# WARGAME 武器皮肤开发指南（Drop-In 零冲突 MR 规范）

本项目的武器皮肤采用**目录即插件（Drop-In）**机制：游戏启动时自动扫描 `project/skins/weapons/<weapon_id>/<skin_id>/skin.json` 并注册到「配装」菜单，第一人称、第三人称、3D 展示棚与特效自动同步。

**核心协作原则：一个皮肤 = 一个独立子目录，严禁修改任何公共代码文件，多人/多 AI 并行提 MR 100% 零冲突。**

---

## 1. 目录结构与命名规则

```text
project/skins/weapons/<weapon_id>/<skin_id>/
├─ skin.json          # 必需：皮肤清单（纯外观配置）
├─ shader.gdshader    # 可选（L2）：自定义着色器
├─ geometry.gd        # 可选（L3）：自定义程序化 3D 网格脚本
├─ model.glb          # 可选（L3）：外部 3D 模型（如 Blender 导出 GLB）
└─ textures/          # 可选（L2）：自定义贴图（.png / .webp）
```

- `<weapon_id>` 必须为下方合法 ID 之一；
- `<skin_id>` 使用小写蛇形命名（`a-z`、`0-9`、`_`，例如 `cyber_gold`），**必须与 `skin.json` 内的 `"id"` 字段完全一致**，不得使用保留名 `default` 或 `classic`；
- 所有自定义 Shader、贴图、脚本、GLB 都必须放在**当前皮肤目录内**，并用相对路径引用（禁止 `../` 越界）。

### 合法 `weapon_id` 列表

| 槽位 | `weapon_id` | 武器名称 | 基础模型类型 |
|---|---|---|---|
| 主武器 | `awp` | AWP（栓动狙击，3× 镜） | 程序化（参考长度 `0.79m`） |
| 主武器 | `barrett` | 巴雷特（反器材狙击，3× 镜） | 程序化（参考长度 `0.86m`） |
| 主武器 | `m4` | M4（步枪，支持 1× 镜） | 1P GLB + 3P 合批 |
| 主武器 | `ak` | AK（重步枪，支持 1× 镜） | 程序化 |
| 主武器 | `wsp` | WSP（微冲，支持 1× 镜） | 1P GLB + 3P 合批 |
| 主武器 | `knell` | 圣装远古丧钟（Sybaris Prime，双连发杠杆步枪，1× 镜） | 程序化，第一人称分件 `Lever` / `BoltCarrier` / `Magazine` |
| 主武器 | `latron` | 拉特龙（特殊步枪，1× 镜） | 程序化 |
| 主武器 | `bow` | 复合战弓（蓄力弓） | 程序化 |
| 主武器 | `smart_pistol` | 智慧手枪（自瞄武器） | 程序化 |
| 主武器 | `725` | 725 双管霰弹枪 | `citori` GLB 与原厂程序化模型，折管组 `BarrelPair` |
| 主武器 | `sk12` | SK12 全自动霰弹枪 | `saiga` GLB 与原厂程序化模型，`saiga` 通过侧面装填口逐颗送弹 |
| 主武器 | `flux` | 极光充能步枪 | `ion` GLB 与原厂程序化模型，`ion` 可抽换侧面能量盒，3× 镜 |
| 副武器（手枪） | `deagle` | 沙漠之鹰 | 程序化 |
| 副武器（手枪） | `furis` | 弗里斯 | 程序化 |
| 副武器（手枪） | `glock` | 格洛克 | 程序化 |
| 副武器（近战） | `long_dagger` | 长匕首 | 程序化（刀尖 `(0, -0.018, -0.560)`） |
| 副武器（近战） | `katana` | 武士刀 | 黑绳打刀 `kuro`（首次选择） / 绯月 · 鸦羽 `red_moon` |
| 副武器（近战） | `greatsword` | 重剑 | 双手大剑 `montante`（首次选择） / 霜陨 · 冰冠 `frost` |
| 副武器（近战） | `spear` | 长枪 | 白蜡木翼枪 `ash`（首次选择） / 破阵 · 碧霄 `jade` |
| 副武器（近战） | `whip` | 鞭子 | 编皮长鞭 `rawhide`（首次选择） / 流电 · 夜棘 `thorn` |

---

## 2. 三档开发方式与复制即用模板

仓库已内置 3 个真实运行的参考样例，可直接照抄修改：
- **L1 枪械换色样例**：[m4/ashen_gold/skin.json](m4/ashen_gold/skin.json)
- **L1 近战换色 + 刀光样例**：[long_dagger/crimson_lotus/skin.json](long_dagger/crimson_lotus/skin.json)
- **L3 改模 + 自定义 Shader + 瞄具样例**：[awp/m200_phantom/skin.json](awp/m200_phantom/skin.json)

### L1：纯 `skin.json` 换色与特效配色（零代码，全武器通用）

仅新建 `project/skins/weapons/<weapon_id>/<skin_id>/skin.json`：

```json
{
	"id": "neon_cobalt",
	"weapon": "m4",
	"name": "霓虹钴蓝",
	"author": "你的名字",
	"description": "深蓝烤漆 + 冰青发光条纹",
	"sort_order": 20,
	"title_override": "M4 · 霓虹钴蓝",
	"light_color": "#28e8ff",
	"palette": {
		"primary": "#16243d",
		"secondary": "#dce8f5",
		"metal": "#3c4b62",
		"grip": "#12161e",
		"chrome": "#d9ecff",
		"brass": "#f0c248",
		"accent": "#28e8ff",
		"glow": "#4df2ff"
	},
	"fx": {
		"muzzle_color": "#38e8ff",
		"tracer_color": "#5ceeff"
	}
}
```

**`palette` 语义槽位说明**（同一套配置自动适配 1P GLB、3P 角色手持与全部程序化武器）：
- `primary`：主枪身 / 机匣 / 阳极氧化主件
- `secondary`：护甲片 / 瓷白外壳面板
- `metal`：枪管 / 机枪钢件 / 刀脊
- `grip`：握把 / 护木 / 枪托 / 缠柄
- `chrome`：抛光亮钢 / 枪机拉柄
- `brass`：金/铜金属件 / 护手 / 扳机饰件
- `accent`：主题涂装条纹 / 点缀色
- `edge`：近战刀刃刃口（未填则回退 `chrome`）
- `glow`：自发光嵌条 / 能量核心（同时默认驱动 `light_color`）
- `lens`：瞄具镜片玻璃
- 针对 `m4` / `wsp` 第一人称 GLB，也可直接写具体材质名（`gun_titanium`、`gun_white`、`gun_steel`、`gun_polymer`、`gun_chrome`、`gun_brass`、`gun_accent_crimson`、`gun_accent_cyan`），值支持 `"#RRGGBB"` 或对象 `{"color": "#RRGGBB", "metallic": 0.9, "roughness": 0.3, "emission": "#38e8ff", "emission_energy": 2.0}`。

---

### L2：自定义 Shader / 贴图（动态流光、全息、迷彩等）

在皮肤目录放入 `shader.gdshader`（及可选贴图 `textures/pattern.png`），在 `skin.json` 中声明：

```json
{
	"id": "plasma_pulse",
	"weapon": "ak",
	"name": "等离子脉冲",
	"author": "你的名字",
	"sort_order": 30,
	"shader": "shader.gdshader",
	"shader_params": {
		"core_color": "#36f0ff",
		"pulse_speed": 3.5,
		"pattern_tex": "textures/pattern.png"
	},
	"fx": {
		"muzzle_color": "#36f0ff",
		"tracer_color": "#60f6ff"
	}
}
```

- `shader` 为 Forward+ 空间着色器（`shader_type spatial;`），可参考 [m200_phantom.gdshader](../../shaders/m200_phantom.gdshader)；
- `shader_params` 自动转换类型：`"#RRGGBB"` → `Color`、`.png/.webp/.jpg` 相对路径 → `Texture2D`、`[x,y]`/`[x,y,z]`/`[x,y,z,w]` → `Vector2/3/4`、数字/布尔原样传入；
- 程序化武器顶点自带 `COLOR.a` 材质通道（`<0.12` 发光、`0.12–0.32` 瓷漆、`0.40` 聚合物、`0.58` 阳极、`0.75–0.93` 金属、`>=0.93` 镜片），Shader 可直接读取。

---

### L3：自定义 3D 模型（程序化脚本或 GLB）+ 狙击镜样式

支持两种 3D 改模方式（二选一）：

1. **Blender / 外部 GLB 模型（最直观，保留原生 PBR 贴图材质）**：
   ```json
   {
   	"id": "dragon_carbine",
   	"weapon": "m4",
   	"name": "赤龙卡宾",
   	"author": "你的名字",
   	"glb": "model.glb",
   	"glb_scale": 1.0,
   	"glb_offset": [0.0, 0.0, 0.0],
   	"glb_rot_deg": [0.0, 0.0, 0.0],
   	"use_glb_materials": true
   }
   ```
   - `use_glb_materials` 默认 `true`，直接保留 GLB 内部 PBR 材质与贴图；若设为 `false` 或同时提供 `shader`，则合批为单网格并用 Shader/调色板渲染。
   - 手枪皮肤可参考 [制式黑钢](glock/service/skin.json)。把尺寸、方向与位置烘焙到模型，根节点变换保持单位矩阵。根下同时提供名为 `Slide` 和 `Magazine` 的直接网格子节点，第一人称就能驱动滑套后坐和换弹。可选的 `Trigger` 网格以扳机轴为原点。缺少上述活动件时继续按静态外观显示。
   - 长枪可参考 [AK](ak/classic_wood/skin.json)、[WSP](wsp/nightshift/skin.json) 和 [AWP](awp/walnut/skin.json)。原生 GLB 采用单位根变换，直接子网格使用 `Magazine` 和 `BoltCarrier`，栓动枪把后者改名为 `BoltAction`，局部原点放在旋转轴上。扳机使用 `Trigger`，左侧独立拉机柄使用 `ChargingHandle`。缺少左柄时，右侧超出局部 X 轴 25 mm 的枪机可由右手操作。
   - 可选字段 `"mount_optic": true` 用于未自带瞄具的原生长枪 GLB，默认关闭。1× 枪身保留导轨和镜座空间，第一人称沿用独立镜片，第三人称补装对应瞄具和已启用的激光模块。高倍镜使用原武器瞄线，皮肤不设置倍率。
   - `grip_profile` 可选。第一、第三人称共用同一套握点和活动件位置，需与对应示例的模型坐标一致，根节点保持单位变换。`break` 需要 `break_action` 和根下的 `BarrelPair`（参考 [725](725/citori/skin.json)），`side_feed` 需要 `shell_time`（参考 [SK12](sk12/saiga/skin.json)），`cell` 需要 `beam_duration`（参考 [极光](flux/ion/skin.json)）。能力由武器定义提供，皮肤只声明动作名。弹壳、装填口和能量盒由程序生成，不要在 GLB 中重复挂载。

2. **程序化几何脚本（`geometry.gd`）**：
   - 继承 `res://scripts/weapons/weapon_mesh_builder.gd`，实现 `func generate() -> void:`，参考 [phantom_geometry.gd](../../scripts/weapons/phantom_geometry.gd) 或 [long_dagger_geometry.gd](../../scripts/weapons/geometry/long_dagger_geometry.gd)；
   - 在 `skin.json` 中填写 `"mesh_script": "geometry.gd"`。

3. **坐标系对齐约定（L3 必看）**：
   - Godot 右手系：**`-Z` 为枪口 / 刀尖正前方**，`+Y` 为上方，`+X` 为右侧；
   - 枪械右手握把中心约在 `(0, -0.012, +0.145)`，机匣中轴约在 `y = 0.05–0.09`，枪口高度约在 `y = 0.086`、长度按武器类型 `z = -0.35`（手枪）至 `-0.86`（重狙）；
   - 近战长匕首握把中心在 `(0, 0, 0)`，护手在 `z = -0.086`，刀尖在 `(0, -0.018, -0.560)`。
   - 以上四把近战武器默认使用写实款，可切回 `default`。第一、第三人称和展示棚均使用同一模型。原点为主握点，尖端朝 −Z。参考 `melee_ornament.gd` 和 `melee_forge.gd` 的刀刃、卷柄和锻件函数，输入长度单位为毫米，正向距离沿 −Z 延伸。
   - 分节鞭参考 `whip/thorn/geometry.gd`。握柄在 Z = −0.20 m 处接鞭身，返回网格的元数据 `whip_parts` 包含鞭节和鞭尖两个 ArrayMesh，分别长 69 mm 和 152 mm。运行时自动挂接 32 个鞭节。独立整鞭模型可省略该元数据。
   - 编皮长鞭 `whip/rawhide` 的网格元数据 `whip_subdivisions` 将每节拆成 3 段。每段长 23 mm，共 96 段。`whip_tip_scale` 设置鞭身末端相对根部的粗细。两项都只影响外观。
   - `fx.slash_color` 和 `fx.heavy_color` 支持 `#RRGGBBAA`。最后两位控制第一及第三人称挥击残影的不透明度，省略时按 `FF` 处理。

4. **狙击镜外观样式（仅限开镜类武器）**：
   - `"scope_style"` 允许值：`""`（默认）、`"classic"`、`"phantom"`（幻影全息镜）、`"orokin"`（金饰瞄具）；仅改变准星外观，**不改变光学倍率**。

---

## 3. 允许字段与纯外观红线

- **全部允许的 `skin.json` 顶层字段**：`id`、`weapon`、`name`、`author`、`description`、`sort_order`、`title_override`、`enamel`、`light_color`、`palette`、`shader`、`shader_params`、`mesh_script`、`glb`、`glb_scale`、`glb_offset`、`glb_rot_deg`、`use_glb_materials`、`mount_optic`、`grip_profile`、`scope_style`、`fx`（`muzzle_color`、`tracer_color`、`slash_color`、`heavy_color`）。
- **严格纯外观**：严禁在皮肤中尝试修改伤害、射速、弹匣、换弹、散射、开镜倍率、近战射程或机动性（契合未来 32-tick 权威云服架构，联机只同步 `(weapon_id, skin_id)` 字符串）。
- **资源轻量建议**：单款 GLB 建议 `<= 30,000` 三角面，单张贴图建议 `<= 1024×1024`（最多 `2048`），不要提交无用的 `.blend`/`.psd`/预览截图。

---

## 4. 本地自测与提交 MR 清单

1. **无头一键校验（不弹窗口，在仓库根目录运行 PowerShell）**：
   ```powershell
   $env:APPDATA = (Resolve-Path 'tools\godot\appdata').Path
   $env:LOCALAPPDATA = (Resolve-Path 'tools\godot\localappdata').Path
   $s = Join-Path $env:TEMP 'check_skins.gd'
   @'
   extends SceneTree
   const Reg = preload("res://scripts/weapons/weapon_skin_registry.gd")
   const Foundry = preload("res://scripts/characters/armor_foundry.gd")
   func _init() -> void:
   	var res := Reg.validate_all()
   	if not res.ok:
   		for e in res.errors: push_error(e)
   		quit(1); return
   	Reg.reload()
   	var f := Foundry.new()
   	for wid in Reg.all_weapon_ids():
   		for d in Reg.get_skins_for_weapon(wid):
   			var sid := String(d.id)
   			if Foundry.uses_native_glb(wid, sid):
   				var n := Foundry.instantiate_glb_skin(wid, sid)
   				assert(n != null, "GLB load failed: %s/%s" % [wid, sid])
   				n.free()
   			else:
   				assert(f.build(wid, false, sid) != null, "Mesh build failed: %s/%s" % [wid, sid])
   				assert(Foundry.material_for_skin(wid, sid, false) != null, "Mat build failed: %s/%s" % [wid, sid])
   	print("SKINS_OK checked=%d" % int(res.checked))
   	quit(0)
   '@ | Set-Content -Encoding UTF8 $s
   try { & '.\tools\godot\Godot_v4.4.1-stable_win64_console.exe' --path project --headless --audio-driver Dummy --script $s } finally { Remove-Item $s -Force -ErrorAction SilentlyContinue }
   ```
   看到 `SKINS_OK` 且退出码为 `0`、无 `SCRIPT ERROR` / `SHADER ERROR` 即通过。
2. **游戏内实看**：双击根目录 `启动试玩.bat` → 进入「配装」选择对应武器切换你的皮肤，在 3D 展示棚和靶场（1P/3P 切 `F`）确认无穿模、方向正确、配色正常。
3. **MR 自查**：`git status --short` 中**只包含** `project/skins/weapons/<weapon_id>/<skin_id>/` 下的新增文件（以及贴图/GLB 自动生成的 `.import` 若存在），无临时文件、无公共脚本改动即可发起 MR。
