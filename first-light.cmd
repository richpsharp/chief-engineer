@echo off
setlocal
set "SCENE=res://scenes/first_light.tscn"
if defined FINCH_FIRST_THRUST set "SCENE=res://scenes/first_thrust.tscn"
if defined MORROW_DERELICT set "SCENE=res://scenes/derelict.tscn"
if exist "%~dp0.tools\godot\Godot_v4.6-stable_win64.exe" goto default_engine
where godot.exe >nul 2>nul && goto default_engine
where godot4.exe >nul 2>nul && goto default_engine
set "MONO=Godot_v4.6.2-stable_mono_win64"
set "ENGINE=%USERPROFILE%\Downloads\%MONO%\%MONO%\%MONO%.exe"
if not exist "%ENGINE%" goto default_engine
start "" "%ENGINE%" --path "%~dp0." "%SCENE%" %*
exit /b 0
:default_engine
call "%~dp0play.cmd" "%SCENE%" %*
