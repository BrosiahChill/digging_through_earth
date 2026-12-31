@echo off
setlocal
cd /d "%~dp0"
if exist "build\Strata.exe" if exist "build\Strata.pck" (
  start "" /D "%~dp0build" "%~dp0build\Strata.exe"
  exit /b
)
set "GODOT=%~dp0.engine\Godot.exe"
if not exist "%GODOT%" for %%G in (godot.exe godot4.exe) do if not "%%~$PATH:G"=="" set "GODOT=%%~$PATH:G"
if not exist "%GODOT%" (
  echo Open crust\project.godot with Godot 4.8 and press F5.
  pause
  exit /b 1
)
"%GODOT%" --headless --path crust --import
start "" "%GODOT%" --path "%~dp0crust"
