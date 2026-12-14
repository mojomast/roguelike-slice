# WIRE-CAPTION progress

## Done

- `src/core/accessibility_options.gd`
  - Added `DEFAULT_CAPTIONS := false`, a `captions` bool property declared the
    same way as `flash_reduction` (clamped setter, `changed` emission), load/save
    in the `accessibility` ConfigFile section, and the static
    `AccessibilityOptions.captions_on()`.
  - The `captions` key is only written when the value is `true`, so a config
    saved with captions off has exactly the old key set (no pinned-test change).
    Load defaults a missing key to `false`.
- `src/ui/caption_label.gd` (new)
  - `Control` (input-transparent) owning one `CaptionQueue`; advances time from
    its own `_process(delta)` clock only.
  - While `AccessibilityOptions.captions_on()` it pushes captions for
    `boss_warning` / `boss_spawned` (`[ALARM] Boss approaching`),
    `player_died` (`[HIT] Ship destroyed`), `pickup_collected`
    (`[CHIME] Power-up`), a spent bomb via `ability_charges_changed`
    (`[BOOM] Bomb deployed`) and `sector_cleared` (`[CLEAR] Sector clear`).
  - Draws the current caption in a dark rounded plate with white text,
    bottom-centre above the default power bar. `_draw` returns immediately when
    the option is off or no caption is showing, so the widget is inert by
    default. Event handlers also ignore cues while the option is off.
  - Disconnects every EventBus signal in `_exit_tree`; `run_started` resets the
    bomb baseline so a new run's refill is not mistaken for a spent bomb.
  - Caption text resolves through `StringTable` (`MetaShell.loc_key`). The
    caption keys and the `meta.captions` toggle label are registered by
    `CaptionLabel.install_strings()`.
- `src/ui/hud.gd` mounts a `CaptionLabel` child named `CaptionLabel`.
- `src/ui/meta_overlay.gd` adds the `CAPTIONS` CheckButton next to the other
  accessibility toggles, wired to `shell.access.captions`, with sync on open.
- Added `tests/ui/test_caption_label.gd` with exactly:
  `test_captions_default_off_and_draw_nothing`,
  `test_boss_spawn_shows_caption_when_on`,
  `test_caption_expires_and_frees_cleanly`.
- Added `tests/core/test_accessibility_captions_option.gd` with exactly:
  `test_captions_option_round_trips_and_defaults_off`.

## Test results (each run with `timeout 600 tools/run_tests.sh -gselect=...`)

| Test file | Tests | Result |
|---|---|---|
| test_caption_label.gd | 3 | 3 passing, 11 asserts |
| test_accessibility_captions_option.gd | 1 | 1 passing, 10 asserts |
| test_caption_queue.gd | 4 | 4 passing |
| test_accessibility_options.gd | 5 | 5 passing |
| test_meta_shell.gd | 4 | 4 passing |
| test_hud.gd | 4 | 4 passing |
| test_hud_blood_meter.gd | 3 | 3 passing |
| test_hud_readability.gd | 4 | 4 passing |
| test_screens.gd | 3 | 3 passing |
| test_string_table.gd | 4 | 4 passing |
| test_asset_contract.gd | 4 | 4 passing |
| test_level_one_art.gd | 16 | 16 passing |
| test_difficulty_runtime.gd | 4 | 4 passing |
| test_main_scene.gd | 1 | 1 passing |
| test_ui_coverage_a.gd | 9 | 9 passing |
| test_ui_coverage_b.gd | 5 | 5 passing |

`test_main_scene.gd` prints a pre-existing `grab_focus` `!is_inside_tree()`
error from `track_art.gd` during GUT autofree; the test still passes and the
error is unrelated to this ticket (no caption code in that backtrace).

The full GUT suite was not run in this sandbox per the velocity rule.

## Assumptions / notes

- The string table is `MetaShell.STRINGS` in `src/ui/meta_shell.gd`, which is
  not in this ticket's lease. There are no locale JSON files in the project, so
  the only table is the default `en` locale. The caption keys therefore live in
  `CaptionLabel.STRINGS` and are merged into `MetaShell.strings()` via
  `install_strings()` (called when the widget is built and when the access page
  is built). This keeps the change inside the assigned files and still routes
  all text through the shared `StringTable`.
- The widget connects its EventBus listeners at `_ready` and gates each push on
  `captions_on()`. This lets the player toggle captions mid-run (the
  accessibility object is created after the HUD in the menu shell) without the
  widget re-wiring signals; it draws and schedules nothing while off.
- No new sprite/art keys were added, so `docs/ASSET_CONTRACT.md` and the level 1
  art aliases are untouched (both contract tests still pass).
- Gameplay is unchanged: captions are cosmetic, use the widget's own clock and
  no gameplay RNG, and default OFF.
- No existing tests were edited. Changes are uncommitted (`git diff HEAD`).
