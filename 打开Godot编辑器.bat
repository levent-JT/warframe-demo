@echo off
chcp 65001 >nul
setlocal
call "%~dp0启动试玩.bat" --prepare
if errorlevel 1 exit /b 1
start "" "%GODOT_GUI%" --editor --path "%~dp0project"
