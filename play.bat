@echo off
rem One-click launch on Windows. Downloads portable Godot 4.8 on first run.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\play.ps1" %*
if errorlevel 1 pause
