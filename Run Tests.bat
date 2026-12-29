@echo off
rem Run LUMEN's headless logic tests and pause so the result stays visible.
set "GODOT=%USERPROFILE%\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%".
  echo Edit this file and point GODOT at your Godot 4.8 console executable.
  pause
  exit /b 1
)
"%GODOT%" --headless --fixed-fps 60 --path "%~dp0." -s tools/test_game.gd
echo.
pause
