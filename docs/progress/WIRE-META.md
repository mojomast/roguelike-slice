# WIRE-META

Menus, shell and meta screens, wired into a normal run.

## Done

- `MetaShell` on the UI layer (created by the title, not an autoload) reaches
  LocalLeaderboard, SeedCode, DailySeed (weekly seed, featured ids shown and
  not granted), RunSnapshot, InputRecording, ReplayIntent, RunTelemetry,
  AccessibilityOptions, StringTable, Bestiary, HintScheduler, MinimapModel,
  RunStatsModel. RunHistory is written only by RunController._append_history
  and shown by EndScreen; the shell reloads that file. AccessibilityOptions
  difficulty is applied only by GameWorld, which reads the shell's live
  instance when the menu has one.
- Title column, pause entries above Quit, end-screen detail, fog map, first-run
  hints, share codes, continue and replay.
- Headless writes go to `user://meta_shell_scratch` unless tests override the
  static paths.
- `tests/ui/test_meta_shell.gd` drives the title scene and `main.tscn`.

## Left

- Bullet sprites that do not read `Palette` do not pick up the colour assist.
- Resume restarts the saved sector. Replay can be a frame off a live human.

## Failed

- Adding the shell during `TitleScreen._ready` inside `main.tscn` fails because
  the UI layer is still entering the tree. The shell is added on the next idle
  frame instead.
