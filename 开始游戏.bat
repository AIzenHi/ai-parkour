@echo off
setlocal
set "GAME_DIR=%~dp0."
rem 依次查找：本目录 tools\godot\ → 上一级 ..\tools\godot\ → PATH 里的 godot
set "GODOT_EXE=%~dp0tools\godot\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT_EXE%" set "GODOT_EXE=%~dp0..\tools\godot\Godot_v4.8-stable_win64.exe"
if exist "%GODOT_EXE%" (
  start "" "%GODOT_EXE%" --path "%GAME_DIR%" --resolution 1366x768
  exit /b 0
)
where godot >nul 2>nul
if errorlevel 1 (
  echo Godot 4.8 not found. Put Godot_v4.8-stable_win64.exe in tools\godot\ or add it to PATH.
  pause
  exit /b 1
)
start "" godot --path "%GAME_DIR%" --resolution 1366x768
endlocal
