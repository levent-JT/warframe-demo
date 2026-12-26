@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "WARGAME_ROOT=%~dp0"
if exist "%~dp0tools\godot\Godot_v4.4.1-stable_win64.exe" goto :launch
echo [首次启动] 正在本地离线解压内置 Godot 4.4.1 引擎（约 1~3 秒）...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Add-Type -AssemblyName System.IO.Compression.FileSystem; $r = $env:WARGAME_ROOT; $z = [System.IO.Compression.ZipFile]::OpenRead((Join-Path $r 'tools\godot\Godot_v4.4.1-stable_win64.exe.zip')); try { $dst = Join-Path $r 'tools\godot'; foreach ($e in $z.Entries) { [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $dst $e.FullName), $true) } } finally { $z.Dispose() }"
if errorlevel 1 goto :fail
:launch
if not exist "%~dp0tools\godot\appdata" mkdir "%~dp0tools\godot\appdata"
if not exist "%~dp0tools\godot\localappdata" mkdir "%~dp0tools\godot\localappdata"
set "APPDATA=%~dp0tools\godot\appdata"
set "LOCALAPPDATA=%~dp0tools\godot\localappdata"
start "" "%~dp0tools\godot\Godot_v4.4.1-stable_win64.exe" --editor --path "%~dp0project"
exit /b 0
:fail
echo [ERROR] 解压失败，请检查 tools\godot\Godot_v4.4.1-stable_win64.exe.zip 是否完整。
pause
exit /b 1
