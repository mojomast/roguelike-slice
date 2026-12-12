# HOOK-5B: B13/B14/B18 enemies in stage_2 (Dreadnought blocked)

## Done

- **`data/stages/stage_2.tres`** appends four new waves after the shipped
  timeline. Existing twenty waves are untouched (no time, enemy, count or
  array-order changes); four new `ext_resource` lines and four new
  `sub_resource` blocks were added.
  - `bomber` at 8.6 s, 2 members, high lane (`y = 0.25`).
  - `shieldbearer` at 20.2 s, 1 member, centre lane.
  - `splitter` at 27.2 s, 2 members, `y = 0.45`.
  - `lancer` at 42.3 s, 2 members, `y = 0.55`.
  - All starts are inside the 48 s stage, outside the Gatekeeper window
    (`31.5..40.0 s`) and at least `2.0 s` from both carrier waves
    (15.5 s and 33.0 s), matching the HOOK-2A clearance. They are spread
    before and after the mid-boss.
- **`tests/levels/test_stage_2_b18_hookup.gd`** (new) with exactly the three
  named tests:
  - `test_stage_2_uses_new_enemies`: each of bomber, shieldbearer, lancer
    and splitter has at least one wave; every new wave starts inside the
    stage, is never inside the Gatekeeper window, stays `2.0 s` clear of
    each carrier, and the set spans both sides of the mid-boss.
  - `test_stage_2_ends_with_dreadnought`: **pending**, see the blocker.
  - `test_stage_2_existing_waves_unchanged`: the first twenty waves match
    the pre-ticket id/time/count signature in authoring order and the new
    waves are appended after them.
- Godot generated `tests/levels/test_stage_2_b18_hookup.gd.uid`; it is kept.

## Blocker: Dreadnought finale cannot land without breaking read-only tests

The ticket asks to point `stage_2.boss` at `data/bosses/dreadnought.tres`
(BOS-4) and update `tests/levels/test_level_2.gd` to match. Two existing
tests outside this ticket's lease hard-assert the opposite and are
read-only under the worker rules:

- `tests/levels/test_stage_new_enemies.gd:56`
  `assert_eq(STAGE_2.boss.id, &"core_warden", ...)`;
- `tests/levels/test_mid_boss_stages.gd:35`
  `assert_eq(STAGE_2.boss.id, WARDEN_ID, ...)` with
  `WARDEN_ID = &"core_warden"`.

Both preload `stage_2.tres` directly, so any switch to the Dreadnought makes
the full suite fail. Existing tests may only be changed when the contract
names them, and this lease names only `tests/levels/test_level_2.gd`.
Following the ticket's fallback and the hard rule to stop when an existing
test blocks, stage_2 keeps the Core Warden, `tests/levels/test_level_2.gd`
is left unchanged, and `test_stage_2_ends_with_dreadnought` is pending.

**Proposed follow-up ticket** (owner of the two tests above): change their
stage_2 boss expectation to `dreadnought` (and the boss art key checked in
`test_level_2.gd` from `boss_core_warden` to `boss_dreadnought`, which
already resolves from `assets/level2`). Then stage_2 can switch its boss
resource and the pending named test becomes a normal assertion.

Sims are not the blocker: `tests/helpers/run_sim.gd` only plays
`stage_1.tres`, so the stage_2 waves and boss choice do not affect the
autopilot seed runs.

## Test results (this sandbox)

- Baseline before edits: `timeout 900 tools/run_tests.sh` -> 110 scripts,
  406 tests, 405 passing, 1 pending (HOOK-3), 0 failing, 9372 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_stage_2_b18_hookup.gd`
  -> 1 script, 3 tests: **2 passing, 1 pending (AC-002), 0 failing,
  112 asserts**, exit code 0.
- Final `timeout 900 tools/run_tests.sh` -> **111 scripts, 409 tests,
  407 passing, 2 pending (the older HOOK-3 pending plus AC-002), 0 failing,
  9672 asserts**, exit code 0. All sim, autopilot seed, boss, level and
  stage suites stay green.

## Assumptions / left

- "Never during the Gatekeeper window" is interpreted as the wave **start**
  time, the value the director schedules waves by.
- Wave tuning is deliberately small (1-2 members each) because this is a
  data hookup ticket, not a difficulty pass.
- The import pass creates untracked `assets/**/*.import` files; they were
  removed after the runs, so only this ticket's files remain changed.
- Dreadnought acceptance (AC-002) is pending until the two read-only tests
  are updated by their owner; see the proposed follow-up above.
- Files are left uncommitted for the launcher (`git diff HEAD`).
