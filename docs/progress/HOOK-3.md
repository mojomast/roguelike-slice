# HOOK-3: Gatekeeper mid-boss in the shipped stages

## Done

- **`data/stages/stage_2.tres`** now ships the Gatekeeper as its mid-boss:
  - new `ext_resource` line `data/bosses/gatekeeper.tres` (`id="13_gatekeeper"`);
  - `mid_boss = ExtResource("13_gatekeeper")`;
  - `mid_boss_time = 31.5` (65.6% of the 48 s stage, inside the middle third).
  - The final boss is untouched: `boss` still points at `core_warden`.
- **Timing rationale.** stage_2's exact middle (~24 s) is crowded by the
  23.5 s sniper pair, the 25 s spinner and the 26.5 s mine group, so per the
  ticket ("if the gap is crowded, choose a later time") the mid-boss moves to
  the first clear gap after it. At 31.5 s the nearest authored wave starts
  are 1.5 s away on both sides (30.0 s dart V and 33.0 s carrier), and the
  turret wave's last member spawns at ~30.2 s. No existing wave was moved.
- **`tests/levels/test_mid_boss_stages.gd`** (new) with exactly the three
  named tests:
  - `test_stage_2_has_gatekeeper_mid_boss`: stage_2 assigns a non-null
    mid-boss whose id is `gatekeeper`, a positive `mid_boss_time` below the
    stage duration, and the Core Warden is still the final boss.
  - `test_stage_1_has_gatekeeper_mid_boss`: **pending** (see the blocker
    below for the exact reason).
  - `test_mid_boss_time_inside_waves`: every shipped stage that carries a
    mid-boss must arrive after 0 s and before its duration, inside the
    middle half (`0.25..0.75`) of the stage, and at least `1.0 s` from every
    authored wave start. It also asserts at least one stage actually runs a
    mid-boss, so the check cannot pass vacuously.
- Godot generated `tests/levels/test_mid_boss_stages.gd.uid`; it is kept.

## Blocker: stage_1 cannot be turned on under the read-only tests

The ticket's primary goal is the Gatekeeper in *both* stages. stage_1 was
wired first and exercised:

- `mid_boss = gatekeeper.tres`, `mid_boss_time = 23.0` (clear of the 21 s
  weaver and 24 s turret waves).
- `tests/player/test_autopilot_v2.gd`: **3/3 passed**, seeds 0..7 across three
  sectors each, so the bot still wins with a stage_1 mid-boss.
- **But** the existing, read-only `tests/stage/test_mid_boss.gd` fails its
  `test_stage_without_mid_boss_unchanged` because that test hard-asserts the
  shipped fixture `stage_1.mid_boss` is null:
  - `assert_null(STAGE.mid_boss, "shipped stages leave the mid-boss off")`
    (`tests/stage/test_mid_boss.gd:54`);
  - `assert_null(stage.mid_boss, "duplicating keeps it off")` (line 56);
  - `[1] expected to equal [0]` for "a null mid-boss is never requested"
    (line 80).

`tests/stage/test_mid_boss.gd` is not in this ticket's lease, and existing
tests are read-only, so stage_1 was reverted to keep the suite green. Per the
ticket's fallback, `mid_boss` is set only in stage_2 and
`test_stage_1_has_gatekeeper_mid_boss` is pending in the ticket's own test
file with this reason.

**Proposed follow-up ticket** (owner of `tests/stage/test_mid_boss.gd`): make
the "mechanism off" negative case use a synthetic `StageDef` with
`mid_boss = null` instead of the shipped `stage_1.tres`, then a later data-only
change can assign the Gatekeeper to stage_1 (23.0 s works for the autopilot).

## Test results (run in this sandbox)

- `timeout 600 tools/run_tests.sh -gselect=test_mid_boss_stages.gd`
  - 1 script, **3 tests: 2 passing, 1 pending, 0 failing, 50 asserts**;
    process exit code **0**.
- `timeout 600 tools/run_tests.sh -gselect=test_autopilot_v2.gd`
  - 3/3 passing (seeds 0..7 plus determinism), exit 0.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - **96 scripts, 364 tests: 363 passing, 1 pending (the AC-002 check),
    0 failing, 8155 asserts**, ~124 s, exit code 0.
  - `tests/stage/test_mid_boss.gd`, `tests/levels/test_level_2.gd`,
    `tests/levels/test_stage_new_enemies.gd`, `tests/sim/*` and
    `tests/player/test_autopilot_v2.gd` all stay green.

## Assumptions / left

- The Gatekeeper is authored data (`data/bosses/gatekeeper.tres`, BOS-3); this
  ticket only wires it into a stage and does not touch the boss resource.
- `data/stages/stage_1.tres` is intentionally unchanged (reverted) until the
  read-only HOOK-2B fixture is relaxed; AC-002 stays pending for that reason.
- The mid-boss shares the boss health bar and `boss_spawned` / `boss_defeated`
  events, so stage_2 shows the Gatekeeper on the same bar mid-stage; the wave
  phase and Core Warden fight continue afterwards (HOOK-2B behaviour).
- The import pass creates untracked `*.import` files under `assets/level1`
  and `assets/level2`; they were removed after the runs, leaving only this
  ticket's files changed. No `.godot/` or test output is included.
- Files left uncommitted for the launcher (`git diff HEAD`).
