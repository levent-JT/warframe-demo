# 制作独立出战角色

角色入口接收完整的第三人称模型和自带材质。第一人称手臂也从这个角色的模型提取。新角色与原有角色在「配装」同级显示。骨架模板决定运动学、握点、体型和受击范围。角色作者负责人物造型、服饰、表面划分、蒙皮与材质。

项目内置角色使用两份烘焙好的 Godot 网格。外置角色使用两个自包含的蒙皮 GLB 文件。清单不支持换色、换贴图、微调布料、脚本、改数值或自定义碰撞盒。

## 从隼翼开始

[隼翼](kestrel/character.json) 使用 `keqing` 的骨架模板，有自己的两档模型和独立材质。制作另一个角色时，创建下列目录，换上你自己的网格资源。

```text
project/skins/characters/skylark/
├── character.json
├── play.res
└── detail.res
```

```json
{
  "id": "skylark",
  "name": "云雀",
  "rig": "keqing",
  "models": {
    "play": "play.res",
    "detail": "detail.res"
  },
  "author": "你的署名"
}
```

- 使用 UTF-8，文件不超过 64 KiB。必填字段为 `id`、`name`、`rig` 和 `models`。可选 `author` 与 `description`，均为字符串。未知字段会使注册失败。
- `id` 与目录名完全一致，可用 1–48 个小写英文字母、数字或下划线。请勿使用 `default`、已有角色 ID 或以下划线开头的名称。`name` 最多 32 个字符。
- `models.play` 和 `models.detail` 是角色目录内两个不同的相对路径。使用正斜杠。每个模型都要包括完整人物、左右手与材质，不能仅提供服装或替换纹理。
- 一旦发布请保持 ID 和模板稳定。配装与联机识别模板和角色 ID，双方应安装同一版项目。接收端缺少该角色时会显示对应模板的原始角色。服务器不传输网格、贴图或脚本。

## 直接安装外置角色

在发布版 `WARGAME.exe` 旁建 `skins/characters/skylark/`，或在 Godot 的 `user://skins/characters/skylark/` 安装。该目录放置 `play.glb`、`detail.glb` 以及下面的 `character.json`。工程内置角色优先，其次为用户目录，再次为发布版旁的目录。相同 ID 只保留首个有效角色。安装或更新后需要重启。

```json
{
  "id": "skylark",
  "name": "云雀",
  "rig": "keqing",
  "models": { "play": "play.glb", "detail": "detail.glb" }
}
```

- 使用 glTF 2.0 二进制格式，单个嵌入式缓冲区。每档文件最多 32 MiB、20 万三角面、96 个表面。材质使用不透明 PBR，最多 16 张内嵌 PNG 或 JPEG。把所有物体变换应用到网格，节点保持单位变换。禁用动画、形态键、摄像机、光源、外部引用、脚本和压缩扩展。支持的扩展见[GLB 读取器](../../scripts/core/cosmetic_glb.gd)。
- 仅一个骨架，服装等所有网格都要蒙皮。骨名需与模板精确一致，绑定顺序可以不同。导入后各绑定关节静止位置距对应模板点最多 4.5 cm。静止骨骼变换乘其逆绑定矩阵须为单位变换，平移误差最多 5 mm。导入器会将每个关节按骨名重排到模板索引，沿用原有 UV 和材质。
- 外置目录不接收 Godot 的 `.res` 或场景文件。工程内提交时需先将顶点和关节烘焙到下方的 `ArrayMesh` 约定。

## 选骨架并烘焙

| 模板体型 | 合法 `rig` |
|---|---|
| 儿童 | `nahida` |
| 少年 | `keqing`、`hutao`、`furina`、`firefly`、`aha` |
| 成年 | `raiden`、`kafka`、`acheron` |

同一体型下不同模板的关节坐标可能不同。用 [AvatarLayout](../../scripts/characters/avatar_layout.gd) 的 `names` 和 `pivots` 决定绑定顺序与静止姿势。建模时以米为单位，+Z 朝前，+X 为角色左侧。对照 `project/assets/models/<rig>_play.res` 和 `_detail.res` 校准尺寸，游戏会自动应用该模板的显示缩放。

1. 在建模工具中完成独立角色并三角化。两档模型可以使用与模板不同的网格、表面数量和名称，使用各自的 `StandardMaterial3D`。把颜色、纹理等放进模型材质。不要挂脚本、额外渲染通道或 ShaderMaterial。
2. 将顶点转换到模板静止坐标。把 DCC 骨骼索引重映射为模板 `names` 的索引。0–2 为髋、胸、头，3–5 为左腿，6–8 为左臂，9–11 为右腿，12–14 为右臂。其余关节按模板读取，最后 8 个为手指。未使用的权重槽填零，索引也用有效骨号。
3. 每个表面提供顶点、法线、三角面索引和每顶点 4 个骨索引及归一化权重。带贴图时需提供 UV。使用顶点色时为材质启用 `vertex_color_use_as_albedo`。髋或胸、头、左右腿、左右臂均要有实际权重。模型高度至少达到模板网格高度的 75%，包围盒须在相应模板向外扩展 30 cm 的范围内。
4. 按模板腕点蒙皮手部。左右手应分别在 `pivots[8]` 和 `pivots[14]` 附近。前臂、手腕或手指的同侧关节权重合计至少 0.5。请检查[手臂提取规则](../../scripts/characters/first_person_arm_mesh.gd)，确保两侧都有完整的可提取三角面。模型若没有可用的双臂，会拒绝注册。
5. 外置包完成两档 GLB 后可直接测试。提交工程资源时，在 Godot 编辑器中将每档完成重映射的网格保存成独立的 `.res`。可在自己的离线烘焙程序中使用下方写法，`surfaces` 表示已在前面步骤完成绑定的表面数组，每个元素提供 `arrays` 和 `material`。原始 GLB、FBX、PackedScene 或带外部 Skeleton3D 节点的场景不能直接充当工程内置网格。

```gdscript
func save_character_mesh(surfaces: Array, path: String) -> Error:
    var mesh := ArrayMesh.new()
    for surface: Dictionary in surfaces:
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surface.arrays)
        mesh.surface_set_material(mesh.get_surface_count() - 1, surface.material)
    return ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
```

## 交付前检查

1. 重启游戏或运行项目根目录的 [校验外观.bat](../../../校验外观.bat)。仅装在发布版旁的角色需在发布目录运行 `& '.\WARGAME.exe' --headless --audio-driver Dummy -- --check-cosmetics`。确认 `characters` 计数增加，输出 `COSMETICS_OK`。错误会显示清单或资源路径。校验逻辑见[角色注册表](../../scripts/characters/character_skins.gd)。
2. 进入「配装」，选择新角色，分别在性能和满配两档检查展示棚、第一人称开镜及换弹、第三人称持枪、滑铲、翻滚和连跳。测试切回原角色、重启后读取配装及两台客户端显示。模型校验只检查结构，不能代替动作和穿插检查。
3. 提交清单、两档网格和必要的贴图与依赖。导入的贴图需附 `.import` 和相应的离线导入缓存。请提供作者、来源、许可与改动说明。仅提交有权分发的原创或获准素材。
