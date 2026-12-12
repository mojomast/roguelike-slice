# BAL-1B: splitter and lancer waves back into stage_1

## Done

- Read AGENTS.md, docs/progress/HOOK-5A.md, `data/stages/stage_1.tres`,
  `src/stage/wave_def.gd`, the read-only splitter/lancer enemy defs, the
  autopilot/run-sim tests and `tests/helpers/run_sim.gd`.
- Removed the `pending()` early-return guard from
  `test_stage_1_has_splitter_and_lancer_waves` so it asserts again. All other
  assertions are untouched and `NEW_WAVE_EARLIEST` stays at its original 20.0.
- Appended two waves to the end of the `waves` array (existing 20 entries keep
  their order and values, the Gatekeeper mid-boss stays at 23.0 s):
  - `32.5 s`: one Splitter, `y = 0.2`, `mirrorable = false`,
    `formation_drop = true`.
  - `33.5 s`: one Lancer, `y = 0.15`, `mirrorable = false`,
    `formation_drop = true`.
  - Both start at/after `MID_BOSS_END = 32.0`, so they sit outside the 23-32 s
    mid-boss window, do not overlap each other, start before the 46.0 s end and
    stay in the top lanes away from the turret floor (`y = 0.97`) and the
    weaver/dart lanes. `count = 1` keeps rank from adding extra members.
- No enemy `.tres`, autopilot, sim or existing wave was edited.

## Placements tried (count 1, `formation_drop = true` unless noted)

1. **splitter 13.5 @ y 0.2, lancer 17.0 @ y 0.15** (mirrorable default)
   - hookup test 3/3 passing.
   - autopilot v2 FAIL: seed 0, cleared sector 1, died in sector 2.
2. **splitter 40.5 @ y 0.2, lancer 43.5 @ y 0.15** (mirrorable default)
   - autopilot v2 FAIL: seed 7, cleared sector 2, died in sector 3.
3. **splitter 13.5 @ y 0.2, lancer 43.5 @ y 0.15** (mirrorable default)
   - autopilot v2 FAIL: seeds 0 and 2, both died in sector 3.
4. **splitter 13.5 @ y 0.15, lancer 16.5 @ y 0.3, `mirrorable = false`**
   - off-tree probe (reusing the run sim) FAIL: seeds 0 and 5.
5. **splitter 32.5 @ y 0.2, lancer 33.5 @ y 0.15, `mirrorable = false`**
   - off-tree probe: all seeds 0..7 win (seed 5 closest, 1 life left).
   - This is the placement shipped in `stage_1`.

The off-tree probe also confirmed the unmodified 20-wave baseline wins seeds
0..7 (seeds 0 and 2 finish with 1 life, so the extra capsule drops help).

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_stage_1_b18_hookup.gd`
  - 1 script, **3 tests, 3 passing, 219 asserts**, exit code 0.
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=
  -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
  - **3 tests, 3 passing, 12 asserts** (seeds 0..7 + determinism).
- `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig=
  -gtest=res://tests/sim/test_run_sim.gd -gexit`
  - **3 tests, 3 passing, 7 asserts** (seed-7 weapon draft wins; first draft a
    weapon card).
- `timeout 900 tools/run_tests.sh` (whole suite)
  - **118 scripts, 430 tests: 428 passing, 2 pending, 0 failing, 10457
    asserts**, exit code 0. Both pending tests are pre-existing, non-owned
    markers (`test_mid_boss_stages.gd`, `test_stage_2_b18_hookup.gd`).

## Assumptions / notes

- The import pass generated untracked `*.import` files under `assets/level1`
  and `assets/level2`; they were removed, so only the assigned files changed.
- `mirrorable = false` is deliberate: it keeps both waves in the tuned top
  lanes on every sector instead of letting the director flip them onto busier
  lanes.
- The hookup test's append-only snapshot covers the first 20 waves; the two
  new waves are appended after the existing mine wave.
- Changes are uncommitted for the launcher (`git diff HEAD`).
