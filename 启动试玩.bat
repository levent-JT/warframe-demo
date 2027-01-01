@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "WARGAME_ROOT=%~dp0"
if exist "%~dp0tools\godot\Godot_v4.4.1-stable_win64.exe" if exist "%~dp0tools\godot\Godot_v4.4.1-stable_win64_console.exe" goto :launch
echo [首次启动] 正在本地离线解压内置 Godot 4.4.1 引擎（约 1~3 秒）...
powershell -NoProfile -ExecutionPolicy Bypass -Command "Add-Type -AssemblyName System.IO.Compression.FileSystem; $r = $env:WARGAME_ROOT; $z = [System.IO.Compression.ZipFile]::OpenRead((Join-Path $r 'tools\godot\Godot_v4.4.1-stable_win64.exe.zip')); try { $dst = Join-Path $r 'tools\godot'; foreach ($e in $z.Entries) { [System.IO.Compression.ZipFileExtensions]::ExtractToFile($e, (Join-Path $dst $e.FullName), $true) } } finally { $z.Dispose() }"
if errorlevel 1 goto :fail
:launch
if not exist "%~dp0tools\godot\appdata" mkdir "%~dp0tools\godot\appdata"
if not exist "%~dp0tools\godot\localappdata" mkdir "%~dp0tools\godot\localappdata"
set "APPDATA=%~dp0tools\godot\appdata"
set "LOCALAPPDATA=%~dp0tools\godot\localappdata"
if /i "%~1"=="--local-server" goto :localserver
start "" "%~dp0tools\godot\Godot_v4.4.1-stable_win64.exe" --path "%~dp0project"
exit /b 0
:localserver
echo [WARGAME] 本机跑酷房间 127.0.0.1  UDP 24570
echo 看到 ready 后请另开启动试玩，关闭此窗口即可停服。
"%~dp0tools\godot\Godot_v4.4.1-stable_win64_console.exe" --path "%~dp0project" --headless --audio-driver Dummy --script res://scripts/network/server.gd -- --bind=127.0.0.1
if errorlevel 1 goto :serverfail
exit /b 0
:serverfail
pause
exit /b 1
:fail
echo [ERROR] 解压失败，请检查 tools\godot\Godot_v4.4.1-stable_win64.exe.zip 是否完整。
pause
exit /b 1
