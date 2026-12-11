@echo off
rem Launch at 1920x1080 in film mode (no debug text) for OBS window capture.
rem Add -Autoplay to let the bot play, -Seed 7 to replay a run, -Movie captures\run.avi
rem to record a locked-60fps video with Godot Movie Maker, -Skin <style> to audition art,
rem -Level <id> to start at a level from data/levels.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\play.ps1" -Film %*
if errorlevel 1 pause
