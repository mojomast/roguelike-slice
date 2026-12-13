# TYP-16 — Type Pew run mode

## Done

- Added `RunOptions.MODE_TYPING` (`"typing"`) and the optional third
  `RunOptions` constructor/field `typing`, defaulting off so existing callers
  keep their old behaviour. Type Pew wins over Daily, clears the mutually
  exclusive `daily` flag, plays at pressure 0, and labels as "Type Pew".
- Added per-difficulty Type Pew bests through `Profile.typing_mode_key()`:
  keys such as `typing_hard`, with no save-format or pressure-ladder
  change for normal, pressure or daily modes.
- Added `--typepew` to the existing CLI parser.
- Added a code-built TYPE PEW row to `RunOptionsPanel` (`T` or click). It is
  mutually exclusive with Daily, dims the pressure ladder, always shows the
  active typing difficulty on its row, and shows the matching per-difficulty
  best.
  `title_screen.gd` needed no edit because it already owns this code-built
  panel and no `.tscn` was touched.
- Added the Type Pew mode to `RunController`: mode and typing difficulty are
  captured at run start, profile recording uses the typing key, end-screen
  labels say "Type Pew", and typing runs draft only from
  `data/typing/cards`. Normal and daily runs continue to draft from the
  unchanged normal registry.
- Because `event_bus.gd` is outside this ticket's lease and the existing
  two-argument `run_options_changed` signal is pinned by tests, the panel and
  controller use a runtime user signal named by
  `RunOptions.TYPE_PEW_OPTIONS_SIGNAL` for only the new Type Pew flag. No
  existing signal shape changed.
- Added a small `StageDirector.spawn_interceptor` hook. In a Type Pew run
  `GameWorld` points it at `TypingDirector.accept_wave_spawn`; when the hook
  does not consume a spawn the original normal/elite spawn path is unchanged.
  Track set-piece enemies go through the same conversion in Type Pew.
- Added the continuous Type Pew state to `TypingDirector`. It copies the
  level's first TIME segment at runtime (word bank, approach style, live-word
  cap and difficulty response), removes its time limit, and converts each
  WaveDef spawn into that wave enemy's word carrier in authored timeline
  order. No second wave table is authored. The queue is limited only by the
  segment's live-word cap or a lockable first letter and survives boss
  interruptions, so intercepted wave enemies are not silently dropped. Live
  carriers and queued wave conversions count as wave enemies for the
  StageDirector's normal end-of-wave grace.
- Type Pew wave kills now count kills and score and reproduce the normal
  kill facts that can exist without a live enemy body: enemy-destroyed and
  field events, cancel-on-kill, formation clears, drop-table rolls and elite
  essence orbs. Drop rolls use a `typing_drops` child stream. Ordinary TIME
  segment carrier kills keep their pre-existing narrower behaviour, so
  non-typing segments are not rebalanced by this ticket.
- Every boss hp phase is a typing phase in Type Pew, even when
  `Settings.typing_segments_enabled` is false. Authored boss typing segments
  remain authoritative; missing phase indexes on the mid-boss, any extra
  mid-bosses and the end boss receive runtime copies of typing data, with a
  word-bank-derived fallback when a boss has no authored segment. Type Pew
  boss segments do not expire back into piloting at their authored duration;
  wave typing resumes after incomplete phases and the sector result ends
  the continuous state. The original autopilot/human intent is captured
  once at the outermost entry and restored only when Type Pew truly ends.
- Added `tests/typing/test_type_pew_mode.gd` with exactly the ten required
  test functions, plus the Godot-generated `.uid` file.

## Test results seen

- `timeout 600 tools/run_tests.sh -gselect=test_type_pew_mode.gd`
  - 1 script, **10/10 tests passed**, 56 assertions, 3.749s, exit code 0.
- Focused regression checks while iterating:
  - `timeout 600 tools/run_tests.sh -gselect=test_typing_integration.gd`:
    **10/10 passed**, 66 assertions.
  - `timeout 600 tools/run_tests.sh -gselect=test_typing_boss_runtime.gd`:
    **11/11 passed**, 83 assertions.
  - `timeout 240 tools/run_tests.sh -gselect=test_run_options.gd`:
    **10/10 passed**, 32 assertions.
- `timeout 900 tools/run_tests.sh` (final clean whole-suite run)
  - 254 scripts, 1059 tests: **1058 passing, 0 failing, 1 pending/risky**
    (`test_impulse_semantics_match_cpu`, pending because RenderingDevice is
    unavailable in headless mode), 39,139 assertions, GUT time 212.281s,
    exit code 0.

## Failed iterations and fixes

- The first whole-level attempt used a 180-second cap. Level 1's composed
  track correctly starts the end boss much later than the plain 46-second
  stage timeline, so the run reached only the first end-boss typing phase.
  The cap is now 360 seconds and the autopilot clears the real tracked level.
- The first autopilot probe also exposed that nested boss phases replaced the
  saved pilot intent with the docked neutral intent. The outermost intent is
  now captured only once for a Type Pew run.
- `sector_finished` initially appeared not to fire because the test lambda
  assigned a captured scalar; the test now uses the same array-cell pattern as
  the neighbouring level sim tests.
- An intermediate implementation routed ordinary TIME-segment carrier kills
  through the new full Type Pew kill path. That would have changed non-type
  typing balance, so the full death path is now limited to carriers converted
  from WaveDef spawns.

## Left and assumptions

- Daily Type Pew is explicitly out of scope.
- No known contract work remains.
- Word carriers are presentation-only. Death effects that require a live
  enemy entity and its components (death bullets and death-spawned children)
  cannot be reproduced exactly; this limitation is documented at
  `GameWorld.score_typing_kill()`. Score, kill count, events, bullet cancels,
  formations, ordinary drops and elite orbs do follow the normal kill path.
- The many untracked `assets/**/*.import` files and unrelated `.uid` files in
  `git status` are pre-existing import noise from other work, not part of this
  change. This ticket's new files are only the named test, its `.uid`, and
  this progress note.
