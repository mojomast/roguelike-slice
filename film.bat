@echo off
rem Launch at 1920x1080 in film mode (no debug text) for OBS window capture.
rem Add -Autoplay to let the bot play, -Seed 1234 to replay a run.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\play.ps1" -Film %*
if errorlevel 1 pause
