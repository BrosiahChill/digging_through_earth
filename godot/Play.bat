@echo off
set "GODOT=%~dp0Godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot is missing. Download "Godot_v4.8-stable_win64.exe.zip" from
  echo https://github.com/godotengine/godot/releases/tag/4.8-stable
  echo and unzip it into a folder named "Godot" next to this file.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
