# HOOK-2B: data-driven mid-boss hook

## Done

- `src/stage/stage_def.gd`: new exports `mid_boss: BossDef` (default null)
  and `mid_boss_time: float` (default 0). Leaving `mid_boss` null keeps the
  mechanism off.
- `src/stage/stage_director.gd`: new signal
  `mid_boss_requested(boss: BossDef)`. During `Phase.WAVES` the director
  emits it exactly once, at or just after `mid_boss_time`, using the stage's
  `mid_boss`. It never fires when `mid_boss` is null and uses no RNG, so
  schedules and sims are unchanged for existing stages. The flag resets in
  `start()`.
- `src/core/game_world.gd`: connects `mid_boss_requested` to
  `_spawn_mid_boss`. A shared `_build_boss` composes through `BossFactory`,
  attaches hitboxes and wires the brain's beam hit, exactly like the real
  boss. The mid-boss emits `boss_spawned`, drives `boss_health_changed` and
  sheds salvage like a boss. Its death cancels enemy bullets and emits
  `boss_defeated`, but clears only `mid_boss`: it does not call `_finish`, so
  the wave phase, real boss warning and real boss request continue. The real
  boss keeps its existing clear flow byte-for-byte.
- `tests/stage/test_mid_boss.gd` (new): the three named tests.
  - `test_mid_boss_requested_once_at_time`: a test-local `StageDef` with
    `data/bosses/gatekeeper.tres` fires once at 3.0 s, never before, never
    again, and the real boss is still requested at the end.
  - `test_stage_without_mid_boss_unchanged`: `stage_1.tres` has a null
    mid-boss; its schedule matches a seed-for-seed build, all waves spawn,
    the warning plays and the boss arrives. Setting `mid_boss_time` alone
    (with the def null) never requests a mid-boss.
  - `test_mid_boss_death_does_not_clear_stage`: spawns through `GameWorld`,
    opens the gates, kills the mid-boss, then asserts `finished` is false,
    `sector_finished` was not emitted and the director is still in WAVES;
    the real boss then arrives once.
- Godot generated `tests/stage/test_mid_boss.gd.uid`; it is kept.

## Test results

- `tools/run_tests.sh -gselect=test_mid_boss.gd`: **3/3 tests, 211 asserts**.
- Full `tools/run_tests.sh`: **93 scripts, 355 tests, 355 passing,
  0 failing, 4618 asserts**. `tests/sim/*` and the existing stage, boss and
  level-track suites stay green.

## Left / assumptions

- No stage data assigns a `mid_boss`; the later placement ticket owns that.
- The mid-boss shares the single boss health bar and `boss_spawned`/
  `boss_defeated` events, per the spec ("same factory/bar/events").
- A stage that sets `mid_boss` but leaves `mid_boss_time` at 0 requests it
  on the first WAVES tick. `mid_boss` null is the off switch.
- The mid-boss has no time-limit escape; `BOSS_TIME_LIMIT` still applies only
  to the real boss.
