@echo off
chcp 65001 >nul
if /i not "%~1"=="--prepare" setlocal
cd /d "%~dp0"
set "GODOT_DIR=%~dp0tools\godot"
set "GODOT_GUI=%GODOT_DIR%\Godot_v4.4.1-stable_win64.exe"
set "GODOT_CONSOLE=%GODOT_DIR%\Godot_v4.4.1-stable_win64_console.exe"
if exist "%GODOT_GUI%" if exist "%GODOT_CONSOLE%" goto :ready
echo [首次启动] 正在本地离线解压内置 Godot 4.4.1 引擎...
powershell -NoProfile -Command "$ErrorActionPreference = 'Stop'; Add-Type -AssemblyName System.IO.Compression.FileSystem; $z = [IO.Compression.ZipFile]::OpenRead($env:GODOT_GUI + '.zip'); try { foreach ($file in $env:GODOT_GUI, $env:GODOT_CONSOLE) { if (![IO.File]::Exists($file)) { [IO.Compression.ZipFileExtensions]::ExtractToFile($z.GetEntry([IO.Path]::GetFileName($file)), $file) } } } finally { $z.Dispose() }"
if errorlevel 1 goto :fail
:ready
set "APPDATA=%GODOT_DIR%\appdata"
set "LOCALAPPDATA=%GODOT_DIR%\localappdata"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%LOCALAPPDATA%" mkdir "%LOCALAPPDATA%"
if /i "%~1"=="--prepare" exit /b 0
if /i "%~1"=="--local-server" goto :localserver
start "" "%GODOT_GUI%" --path "%~dp0project"
exit /b 0
:localserver
echo [WARGAME] 本机跑酷房间 127.0.0.1  UDP 24570
echo 看到 ready 后请另开启动试玩，关闭此窗口即可停服。
"%GODOT_CONSOLE%" --path "%~dp0project" --headless --audio-driver Dummy --script res://scripts/network/server.gd -- --bind=127.0.0.1
if not errorlevel 1 exit /b 0
pause
exit /b 1
:fail
echo [ERROR] 解压失败，请检查 "%GODOT_GUI%.zip" 是否完整。
pause
exit /b 1
