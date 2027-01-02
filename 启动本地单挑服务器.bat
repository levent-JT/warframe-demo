@echo off
chcp 65001 >nul
setlocal
call "%~dp0启动试玩.bat" --prepare
if errorlevel 1 exit /b 1
echo [WARGAME] 潮汐站 1v1 房间 127.0.0.1  UDP 24570
echo 看到 ready 后请另开启动试玩，关闭此窗口即可停服。
"%GODOT_CONSOLE%" --path "%~dp0project" --headless --audio-driver Dummy --script res://scripts/network/server.gd -- --map=duel --bind=127.0.0.1
if not errorlevel 1 exit /b 0
pause
exit /b 1
