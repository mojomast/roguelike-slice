# HOOK-5A: stage_1 splitter/lancer hookup + Gatekeeper mid-boss

## Done

- **`data/stages/stage_1.tres`**
  - Added `ext_resource` lines for `data/enemies/splitter.tres`,
    `data/enemies/lancer.tres` and `data/bosses/gatekeeper.tres`; no existing
    `ext_resource` was changed.
  - Appended exactly two waves to the `waves` array (existing entries keep
    their order and values):
    - `20.5 s`: one Splitter, `y = 0.55`.
    - `21.8 s`: one Lancer, `y = 0.45`, `mirrorable = false`.
  - Both new waves start after t = 20 s, do not overlap each other (the
    splitter spawns at 20.5 s, the lancer at 21.8 s) and finish before the
    mid-boss window opens at 23 s.
  - `mid_boss = gatekeeper.tres`, `mid_boss_time = 23.0`. The final boss is
    untouched (`core_warden`).
- **`tests/stage/test_mid_boss.gd`** (HOOK-3's proposed fix)
  - `test_stage_without_mid_boss_unchanged` now builds a synthetic
    `StageDef` with `mid_boss = null` (plus two dart waves so the "every wave
    still spawns" assertion stays meaningful) instead of hard-asserting the
    shipped `stage_1.mid_boss` is null. Every other assertion is preserved.
- **`tests/levels/test_stage_1_b18_hookup.gd`** (new) with exactly the named
  tests:
  - `test_stage_1_has_splitter_and_lancer_waves`: one of each, after 20 s,
    inside the duration, non-overlapping, outside the 23-32 s mid-boss window.
  - `test_stage_1_has_gatekeeper_mid_boss`: stage_1 carries the Gatekeeper at
    23 s and still ends with the Core Warden.
  - `test_stage_1_existing_waves_unchanged`: the first 20 waves match a full
    snapshot (time, enemy id, count, interval, lane, formation, spacing,
    formation drop, mirroring) and exactly two waves were appended.
- Godot generated `tests/levels/test_stage_1_b18_hookup.gd.uid`; it is kept.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_stage_1_b18_hookup.gd`
  - 1 script, **3 tests, 3 passing, 219 asserts**, exit code 0.
- `timeout 600 tools/run_tests.sh -gselect=test_mid_boss.gd`
  - 3 tests, 3 passing, 40 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_mid_boss_stages.gd`
  - 3 tests, 2 passing, 1 pending (the non-owned HOOK-3 marker, unchanged).
- `timeout 600 tools/run_tests.sh -gselect=test_autopilot_v2.gd`
  - 3 tests, 3 passing (seeds 0..7 full runs + determinism), 12 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_run_sim.gd`
  - 3 tests, 3 passing, 7 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite, at the end)
  - **111 scripts, 409 tests: 408 passing, 1 pending (the non-owned HOOK-3
    marker), 0 failing, 9501 asserts**, ~74 s.

## Notes / assumptions

- **Sim balance.** The first draft used two members in each new wave; with
  rank scaling this broke the v2 sims on seeds 5 and 7 (died in sector 3).
  Thinning each new wave to a single member removes rank-based extra members
  and the sims win again. No existing wave or sim was changed.
- **Pending marker left alone.** `tests/levels/test_mid_boss_stages.gd` still
  has HOOK-3's pending `test_stage_1_has_gatekeeper_mid_boss`; that file is
  outside this ticket's lease and existing tests are read-only, so it was not
  edited. It remains pending and does not fail.
- **Import side effect.** The import pass creates untracked `*.import` files
  under `assets/level1` and `assets/level2`; they were removed after the runs,
  so only the assigned files are changed.
- Files are left uncommitted for the launcher (`git diff HEAD`).

## Reviewer follow-up (MR.INDIA)
CI on PR #102 failed: with the two new waves, the seed-7 autopilot v2 run loses in sector 3 (also with Hive Mind removed from the pool, and with the waves moved after the mid-boss a different seed lost). The Gatekeeper mid-boss alone keeps seeds 0..7 winning, so the splitter and lancer waves are held back and their named test is pending until the autopilot or the waves are tuned.
