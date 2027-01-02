# WARGAME 外观包

配装页可选择整套角色、当前武器的完整模型皮肤，以及一套瞄具。作者不能增加武器或改动战斗数值。游戏不提供调色、替换单张贴图、调音或更改换弹动作的入口。

## 安装

发布版在 `WARGAME.exe` 同级创建 `skins` 文件夹。只安装需要的包，按下表保留目录层次，退出游戏再启动。无需改写 `WARGAME.pck`。

| 内容 | 相对位置 | 模型要求 |
|---|---|---|
| [完整角色](characters/README.md) | `skins/characters/<角色 ID>/character.json` | 两档自包含蒙皮 GLB，匹配九种骨架模板之一，附独立材质和可提取的双手 |
| [武器皮肤](weapons/README.md) | `skins/weapons/<现有武器 ID>/<皮肤 ID>/skin.json` | 一个完整的自包含静态 GLB，内部材质和活动件随模型交付 |
| [独立瞄具](optics/README.md) | `skins/optics/<瞄具 ID>/optic.json` | 整套分划样式，可附方形分划图案和镜框预设 |

也可以安装到 `user://skins/`。便携版启动器将该目录放在工作区的 `tools/godot/appdata/Godot/app_userdata/WARGAME -- Parkour 2.0 FPS/skins/`。开发者随项目发布的目录在 `project/skins/`。同名有效项按工程、个人、发布版旁的顺序取首个。文件夹名和清单 ID 一致，只用小写英文字母、数字和下划线，长度 1–48，不以下划线开头。清单使用 UTF-8，最大 64 KiB。

## 制作与权限

- 新角色在「配装 → 出战角色」与其他角色并列，沿用模板的运动、握点、体型和命中区域。[隼翼](characters/kestrel/character.json) 是工程内完整角色示例。
- 武器包只为现有的 15 把远程武器和 5 把近战武器提供模型。工具会拒绝新武器目录、仅含换色的清单、脚本、音效、动作或数值字段。枪托近战不单独注册皮肤。
- 瞄具预设在兼容武器下选择。高倍镜默认跟随武器外观，玩家也可单独指定。倍率、开镜时间和射击判定仍由游戏决定。
- 外置 GLB 每份不超过 32 MiB。使用 glTF 2.0，所有图片和网格内嵌，移除灯光、相机、动画、脚本和外部文件引用。仅使用自己制作或获准分发的资源。不要把不明来源的脚本或工程文件放入项目。
- 联机双方需各自安装相同的资源包。服务器只转发角色、主副武器皮肤和适用瞄具的 ID，不传输素材。缺少对应内容时，本机使用原角色模板、原厂武器和默认瞄具。换装后重新加入房间。

## 检查

工程版双击 [校验外观.bat](../../校验外观.bat)。自动化可运行 `& '.\校验外观.bat' --no-pause`。发布版在游戏目录用 PowerShell 检查同级外置包，日志写到系统临时目录。

```powershell
$log = Join-Path $env:TEMP 'wargame-cosmetics.log'
$check = Start-Process -FilePath '.\WARGAME.exe' -ArgumentList @('--headless','--audio-driver','Dummy','--log-file',('"' + $log + '"'),'--','--check-cosmetics') -WindowStyle Hidden -Wait -PassThru
Get-Content -LiteralPath $log
$check.ExitCode
```

确认打印 `COSMETICS_OK`、退出码为 0，且清单数量确实增加。原版包含 1 套扩展角色、17 套武器皮肤、2 套扩展瞄具。再实测展示棚、两档画质、第一和第三人称、开镜、换弹与复活。校验会跳过以下划线或点开头的目录。
