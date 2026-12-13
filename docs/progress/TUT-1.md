# TUT-1: contextual first-time hints (pure logic)

## What is done

- `src/ui/hint_scheduler.gd` — `HintScheduler` (`class_name`, `extends RefCounted`),
  standalone and headless-safe:
  - `HINTS` const table of `{id, trigger, text, priority}` covering
    `first_capsule`, `first_graze`, `low_shield`, `first_boss_warning`,
    `first_fusion`.
  - `notify(event: String, now_s: float) -> Dictionary`: returns the
    highest-priority pending hint for that event, or `{}`. A returned hint is
    marked seen; each hint fires at most once ever.
  - Global `COOLDOWN_S` (8 s) between shown hints, measured from the last shown
    time. A hint blocked by the cooldown stays pending, so a later `notify` for
    the same event can show it.
  - `enabled` flag: when false, `notify` always returns `{}` and nothing is
    marked seen. `mark_seen(id)`, `reset()` (seen set + cooldown only, keeps
    `enabled`), `seen_ids()` (sorted), `to_dict()` / `HintScheduler.from_dict()`
    for a JSON-safe round trip (no INF, no engine objects).
  - No engine clock, no randomness, no Node/UI, no `Profile` edits.
- `tests/ui/test_hint_scheduler.gd` — exactly the four named tests:
  `test_hint_fires_once_per_profile`, `test_cooldown_between_hints`,
  `test_state_round_trip`, `test_disabled_shows_nothing`.
- `.uid` files created by the Godot import pass for both new scripts.

## Test results (this sandbox, Godot 4.8 headless)

- `timeout 600 tools/run_tests.sh -gselect=test_hint_scheduler.gd`
  → 1 script, 4 tests, 4 passing, 0 failing, 29 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite), run twice, both exit 0:
  → 288 scripts, 1149 tests, 1146 passing, **0 failing**, 3 pending
  (`tests/gpu_fx/test_neon_storm.gd`: "RenderingDevice is not available" in the
  headless sandbox; pre-existing, not related to this ticket), 49102 asserts,
  ~273 s.
- Full-suite log had no `SCRIPT ERROR` / parse errors for the new files.

## Assumptions

- `notify()` marks the returned hint seen (that is what "shown" means here);
  `mark_seen()` is the explicit path for hints shown elsewhere or restored from
  a save.
- `reset()` starts a fresh profile for hints but does not flip `enabled`, since
  that is a player setting rather than progress.
- `to_dict()` stores `last_shown_s = 0.0` when nothing has been shown yet, so the
  state survives JSON/ConfigFile without INF values.
- Wiring (EventBus subscriptions, HUD display, Profile persistence) is a later
  WIRE ticket; this module is code-only.

## What is left

- Nothing for TUT-1. The launcher/WIRE ticket must call `notify` from gameplay
  events and persist `to_dict()` alongside the rest of the profile.

## Note on the working tree

Running the mandated test command performs Godot's import pass, which creates
untracked `.import` / `.uid` files for pre-existing repo files (e.g.
`assets/level1/**/*.import`, `src/ui/blood_meter.gd.uid`). Those are generated
artifacts outside this ticket's lease and are untracked, so they do not appear
in `git diff HEAD`; none were hand-edited.
