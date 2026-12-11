# UI-1 progress: pause and settings menu with reduced motion

## Done
- `src/core/settings.gd` (`class_name Settings`, `RefCounted`, no autoload):
  master/SFX/music volume (0..1), screen shake (0..1), reduced motion, CRT and
  auto-fire. `save()`/`load()` use a ConfigFile at `path` (default
  `user://settings.cfg`) so tests can point it at a temp file. `changed` fires
  after a live value changes. `apply_audio()` sets the `Master`, `SFX` and
  `Music` buses by name and silently skips buses that do not exist (there is no
  `SFX` bus yet; `Music` is created by MusicDirector).
- `Settings.instance()` lazy singleton plus the static readers
  `Settings.reduced_motion()` and `Settings.shake_scale()`.
- `src/ui/pause_menu.gd` + `pause_menu.tscn`: opens on
  `EventBus.pause_toggled(true)`, closes on false, `PROCESS_MODE_ALWAYS`,
  Resume / Restart seed / Settings / Quit, and a settings sub-panel bound to
  `Settings`. `ui_up`/`ui_down` move focus, Enter activates the focused button,
  Escape goes back from Settings and otherwise resumes.
- `src/core/main.tscn`: instantiated `PauseMenu` under the `UI` CanvasLayer
  (last child, so it draws above the HUD/draft/title/end screens).
- `tests/ui/test_pause_menu.gd`: `test_pause_menu`,
  `test_menu_opens_on_pause_toggled`, `test_resume_unpauses_tree`,
  `test_settings_round_trip_to_disk`, `test_menu_navigates_with_keyboard`.

## Pause contract / no double-toggle
RunController's Esc handler flips `get_tree().paused` and emits
`EventBus.pause_toggled`. The menu mirrors the *resume* half only: `resume()`
sets `get_tree().paused = false`, emits `pause_toggled(false)` and marks the
Esc event handled. Menu keys are read in `_input()` (before RunController's
`_unhandled_input()`), so a visible menu owns Escape; the Escape that *opened*
the menu is ignored for 150 ms (`CANCEL_SUPPRESS_MSEC`) as a safety net.

## Restart / quit wiring
- Restart: the menu remembers the seed from `EventBus.run_started` and emits
  `EventBus.start_requested(seed)`, which RunController already handles. It
  also emits its own `restart_requested` signal.
- Quit: no EventBus signal exists, so the menu emits `quit_requested` on
  itself. The bootstrap/main owner should connect it, e.g.
  `pause_menu.quit_requested.connect(get_tree().quit)`. (Deliberately not done
  in the menu so tests cannot terminate the runner.)

## For VFX-04 (camera rig) — reduced motion + shake
`src/vfx/camera/camera_rig.gd`:
- In `zoom_punch()` add the guard before storing the kick:
  `if Settings.reduced_motion(): return`
- In `advance()` change the gain line to
  `var k := trauma * trauma * (0.35 if Settings.reduced_motion() else 1.0) * Settings.shake_scale()`
- Either delete the exported `reduced_motion` bool or keep it as a local debug
  override; the settings helper is the runtime source now.

## For VFX-10 (post stack) — reduced motion
`src/vfx/post/post_stack.gd`:
- At the top of `_on_pulse()` add `if Settings.reduced_motion(): return`
  (blocks both chroma and flash; distortion is left alone).
- Optional CRT wiring (the setting is persisted but PostStack owns the pass):
  in `_ready()` add `set_crt(Settings.instance().crt)` and connect
  `Settings.instance().changed` to a handler that calls
  `set_crt(Settings.instance().crt)`.

## For the HumanIntent owner — auto-fire
`src/player/human_intent.gd` currently hard-codes `var auto_fire := true`.
Read the setting when the run starts, e.g.
`var auto_fire := Settings.instance().auto_fire`, so the menu toggle takes
effect on the next run.

## Left / assumptions
- GDScript keeps functions and fields in one namespace, so the persisted bool
  cannot be named `reduced_motion` while `Settings.reduced_motion()` exists.
  The field is `reduced_motion_enabled` and is serialised as
  `reduced_motion`; the static helper keeps the API the VFX tickets expect.
- The `SFX` bus does not exist yet (AudioDirector players use Master), so the
  SFX slider currently persists and applies nothing; `apply_audio()` skips it.
- CRT and auto-fire persist but need the PostStack/HumanIntent wiring above to
  affect gameplay/presentation.
- Godot is not installed in this sandbox, so tests were written from source
  APIs and not executed here; the coordinator runs them on Godot 4.8.
- No `.uid` files were created (the coordinator generates them).
