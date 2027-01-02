# 制作完整武器皮肤

一套皮肤为一把现有武器提供完整 GLB 模型和自带材质。玩家在「配装」中整套切换。制作独立角色或瞄具，请看[角色指南](../characters/README.md)和[瞄具指南](../optics/README.md)。

**不能新增武器或改变战斗规则。** 伤害、射速、弹匣、射程、散射、换弹时间、瞄准倍率和近战判定都由原武器决定。清单不接受调色板、贴图补丁、特效颜色、枪声、动作关键帧、模型变换或脚本。

游戏自带的九套程序化模型是固定资源，材质和特效随游戏提供。第三方皮肤请勿填写 `mesh_script`、`shader`、`shader_params` 或 `fx`。

## 第一次安装

以下是一个自制 AK 模型的目录。发布时将 `northpier` 换成自己的作者前缀，并将目录名与 `id` 一起修改。

```text
skins/weapons/ak/northpier_breakwater/
├── skin.json
└── breakwater.glb
```

```json
{
  "id": "northpier_breakwater",
  "weapon": "ak",
  "name": "防波堤",
  "author": "Northpier",
  "glb": "breakwater.glb",
  "mount_optic": true
}
```

把整个 `skins` 目录放在下表任选一个位置。模型文件必须实际存在。可以先用 [AK 的完整模型](ak/carbon/carbon.glb)在本地测试，把文件名改成 `breakwater.glb`，观察新条目是否出现。正式发布请用自己的模型和署名。

| 方式 | 示例清单路径 |
|---|---|
| 源码协作 | `project/skins/weapons/ak/northpier_breakwater/skin.json` |
| 玩家本地安装 | `user://skins/weapons/ak/northpier_breakwater/skin.json`，`user://` 是 `wargame_settings.json` 所在目录 |
| Windows 发布版 | 在 `WARGAME.exe` 旁放置 `skins/weapons/ak/northpier_breakwater/skin.json` |

按表格顺序扫描。同一武器下，首个有效 ID 生效，后续重名项会报错并跳过。重启游戏，进入「配装」，先选 AK，再到「主武器皮肤」选择「防波堤」。手枪和近战武器使用「副武器皮肤」。点击「保存并设为出战」后进入训练场检查。

## 公开清单字段

`skin.json` 使用 UTF-8，最大 64 KiB。前四项必填。未知字段会导致整项注册失败。可查阅[清单校验规则](../../scripts/weapons/weapon_skin_manifest.gd)。

| 字段 | 要求 |
|---|---|
| `id` | 与皮肤目录名完全一致，1–48 个小写英文字母、数字或下划线，首字符不能为下划线。保留 `default` 和 `classic`。以 `.` 或 `_` 开头的目录会被跳过 |
| `weapon` | 与上级武器目录名一致，必须是下表的字符串 ID，包括 `"725"` |
| `name` | 配装中显示的皮肤名称，非空，最多 32 个字符，不能含控制字符 |
| `glb` | 本目录内 `.glb` 文件的相对路径，最多 192 个字符，使用 `/`。不要用绝对路径、`res://`、`..` 或符号链接 |
| `author`、`description` | 作者和说明，分别最多 100 和 1024 个字符 |
| `title_override` | 可选的武器显示标题，最多 32 个字符，不改变武器 ID |
| `sort_order` | 仅用于菜单排序，建议填写 −999 至 9999 的整数，默认 100，较小者靠前，同序按 ID 排列 |
| `use_glb_materials` | 默认 `true`，外置包只允许 `true`。建议省略 |
| `mount_optic` | 默认 `false`。设为 `true` 可为下表支持瞄具的模型挂上现有配件 |
| `scope_style` | 仅高倍镜武器可指定已注册的高倍镜样式 ID，见下文 |
| `grip_profile` | 仅用于匹配下表中的现有装填机构。其他武器请省略 |

## 支持的 20 把武器

| 槽位 | `weapon` | 武器 | 可选瞄具或装填机构 |
|---|---|---|---|
| 主武器 | `awp` | AWP | 高倍镜 |
| 主武器 | `barrett` | 巴雷特 | 高倍镜 |
| 主武器 | `m4` | M4 | 一倍镜 |
| 主武器 | `ak` | AK | 一倍镜 |
| 主武器 | `wsp` | WSP | 一倍镜 |
| 主武器 | `knell` | 圣装远古丧钟 | 一倍镜 |
| 主武器 | `latron` | 拉特龙 | 一倍镜 |
| 主武器 | `bow` | 复合战弓 | — |
| 主武器 | `smart_pistol` | 智慧手枪 | — |
| 主武器 | `725` | 725 双管霰弹枪 | `break` |
| 主武器 | `sk12` | SK12 全自动霰弹枪 | `side_feed` |
| 主武器 | `flux` | 极光充能步枪 | 高倍镜、`cell` |
| 副武器 | `deagle` | 沙漠之鹰 | — |
| 副武器 | `furis` | 弗里斯 | — |
| 副武器 | `glock` | 格洛克 | — |
| 副武器 | `long_dagger` | 长匕首 | — |
| 副武器 | `katana` | 武士刀 | — |
| 副武器 | `greatsword` | 重剑 | — |
| 副武器 | `spear` | 长枪 | — |
| 副武器 | `whip` | 鞭子 | — |

## 导出与对齐

以米为单位，枪口或刀尖朝 `−Z`，上方为 `+Y`。参考同类武器的握点和瞄线，将尺寸、方向和位置烘焙进模型。根节点保持单位变换。可对照已验证的自包含样例 [格洛克](glock/service/skin.json)、[AK](ak/carbon/skin.json)和 [AWP](awp/walnut/skin.json)。

**外置 GLB** 使用二进制 glTF 2.0，最大 32 MiB。模型和图片都放在单个内嵌缓冲区中，不使用外部 URI、脚本、骨骼蒙皮、动画、相机或灯光。模型仅含普通 3D 节点和三角网格，使用标准材质。

- 文件最多 512 个节点、96 个网格、16 张内嵌 PNG 或 JPEG，整套模型合计 1–200,000 个三角面。
- 在武器坐标系中，所有网格的包围盒须落在 X 为 −1.5 至 1.5 米、Y 为 −2 至 2 米、Z 为 −4 至 2 米的范围内。
- 支持的扩展为 `GODOT_single_root`、`KHR_materials_unlit`、`KHR_texture_transform`。详细结构和规模限制见 [GLB 校验器](../../scripts/core/cosmetic_glb.gd)。

**活动件** 由游戏按原武器时钟驱动。需要第一人称换弹时，把 `Magazine` 和对应的枪机网格直接放在根节点下。手枪用 `Slide`，栓动枪用 `BoltAction`，其他枪械用 `BoltCarrier`。可选 `Trigger`、`ChargingHandle` 和 `Lever`。把各部件原点放到实际运动轴上。未提供活动件时按静态模型检查效果。

**特殊装填机构** 必须按示例匹配握点和部件位置。[725](725/citori/skin.json) 的 `break` 要求根下有直接子节点 `BarrelPair`。[SK12](sk12/saiga/skin.json) 的 `side_feed` 使用侧面装填口。[极光](flux/ion/skin.json) 的 `cell` 使用可抽换能量盒。装填用的散弹、侧面装填口和能量盒由游戏生成，避免重复建模。

**瞄具** 请给镜座及独立镜片留出空间。`mount_optic` 只装配硬件，不能新增分划或修改倍率。`scope_style` 可选 `classic`、`phantom`、`orokin` 或已安装的高倍镜预设，例如 `ember`。玩家选择「跟随武器皮肤」才使用这项偏好。未指定时沿用武器默认样式。不要在清单里填 `auto` 或一倍镜 ID。依赖的自定义瞄具缺失时，整项皮肤会校验失败。

**弓和鞭子** 请提供完整弓身、弓弦或整条鞭身。上传普通静态 GLB 不会自动生成原厂弓弦形变或分节鞭模拟。

## 校验和联机

1. 源码版先用 Godot 4.4.1 编辑器导入工程内的 GLB，再运行仓库根目录的 [校验外观.bat](../../../校验外观.bat)。检查 `weapons` 清单计数及 `COSMETICS_OK`。发布版请在 `WARGAME.exe` 所在目录运行 `.\WARGAME.exe --headless --audio-driver Dummy -- --check-cosmetics`，以覆盖可执行文件旁的外置包。
2. 校验通过后，检查展示棚、第一和第三人称，实际体验开镜、换弹、切枪与近战。确认瞄具没有重叠、握点对齐，切回原厂后活动件仍正常。提交工程资源时附 `.import`、对应的 `.godot/imported/` 缓存和校验文件。只分发自己有权使用的素材，并说明作者、来源、许可和改动。
3. 联机双方使用同一版本的客户端和服务器，当前协议见 [联机说明](../../../README.md)。入房时同步角色、主副武器皮肤和适用瞄具的 ID，不传输模型或贴图。两端应安装同版本的外观包。接收端缺少武器皮肤时显示该武器的原厂模型。更换配装后重新加入房间。
