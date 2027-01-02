@echo off
chcp 65001 >nul
setlocal
call "%~dp0启动试玩.bat" --prepare
if errorlevel 1 exit /b 1
"%GODOT_CONSOLE%" --path "%~dp0project" --headless --audio-driver Dummy -- --check-cosmetics
set "RESULT=%ERRORLEVEL%"
if /i not "%~1"=="--no-pause" pause
exit /b %RESULT%
