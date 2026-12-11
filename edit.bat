@echo off
rem Open the project in the Godot editor (downloads portable Godot 4.8 on first run).
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\play.ps1" -Editor
if errorlevel 1 pause
