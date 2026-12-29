@echo off
rem Open the LUMEN project in the Godot 4.8 editor.
set "GODOT=%USERPROFILE%\Godot\4.8-stable\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%".
  echo Edit this file and point GODOT at your Godot 4.8 executable.
  pause
  exit /b 1
)
start "" "%GODOT%" --editor --path "%~dp0."
