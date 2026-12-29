@echo off
setlocal
cd /d "%~dp0"

set "GODOT_DIR=%~dp0tools\godot"
set "GODOT_CONSOLE=%GODOT_DIR%\Godot_v4.4.1-stable_win64_console.exe"
set "GODOT_ZIP=%GODOT_DIR%\Godot_v4.4.1-stable_win64.exe.zip"

if not exist "%GODOT_CONSOLE%" (
    if not exist "%GODOT_ZIP%" (
        echo [ERROR] Missing "%GODOT_ZIP%".
        pause
        exit /b 1
    )
    echo [INFO] Extracting portable Godot 4.4.1...
    powershell -NoProfile -Command "Expand-Archive -LiteralPath '%GODOT_ZIP%' -DestinationPath '%GODOT_DIR%' -Force"
)

set "APPDATA=%GODOT_DIR%\appdata"
set "LOCALAPPDATA=%GODOT_DIR%\localappdata"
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
