@echo off
chcp 65001 >nul
setlocal
call "%~dp0启动试玩.bat" --prepare
if errorlevel 1 exit /b 1
set "TPL_DIR=%GODOT_DIR%\editor_data\export_templates\4.4.1.stable"

if not exist "%TPL_DIR%\windows_release_x86_64.exe" (
    echo [ERROR] Missing Godot 4.4.1 Windows release template at:
    echo         "%TPL_DIR%\windows_release_x86_64.exe"
    echo         Download Godot_v4.4.1-stable_export_templates.tpz from GitHub Releases
    echo         and place windows_release_x86_64.exe into that folder.
    pause
    exit /b 1
)

if not exist "%~dp0dist" mkdir "%~dp0dist"
echo [INFO] Exporting lightweight Windows Release build to dist\WARGAME.exe ...
"%GODOT_CONSOLE%" --path "%~dp0project" --headless --audio-driver Dummy --export-release "Windows Desktop" "%~dp0dist\WARGAME.exe"
if errorlevel 1 (
    echo [ERROR] Export failed.
    pause
    exit /b 1
)

echo [OK] Export complete! Files in dist\:
dir /b "%~dp0dist"
pause
