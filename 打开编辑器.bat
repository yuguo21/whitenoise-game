@echo off
set "PROJ=%~dp0"
set "PROJ=%PROJ:~0,-1%"
start "" "D:\game\Godot\Godot_v4.7.2-stable_mono_win64\Godot_v4.7.2-stable_mono_win64.exe" -e --path "%PROJ%"
