# STATUS-1 — Status effects model

## Done

- `src/combat/status_effects.gd`: new `StatusEffects` (`class_name`, extends
  `RefCounted`). Standalone and unwired. Kinds `BURN`, `SLOW`, `SHOCK`.
  - `apply(kind, source_power, duration_s)`: burn treats `source_power` as DPS;
    slow adds a stack (per-stack slow = `SLOW_PER_STACK * power` scaled by
    `pow(SLOW_STACK_FALLOFF, stack_index)`, capped at `MAX_SLOW_STACKS`) and
    refreshes the longest duration; shock stores the base power and duration.
  - `tick(dt) -> {damage, speed_mult, expired}`: burn damage is prorated to the
    remaining lifetime so a long frame cannot overpay; `expired` lists the kinds
    that ended on this step.
  - `is_active(kind)`, `clear()`, `shock_power()`, `to_dict()` / `from_dict()`
    (instance round trip, unknown/missing keys become zero).
  - `chain_targets(origin_pos, neighbours) -> [{id, damage_mult}]`: deterministic
    greedy nearest-neighbour walk, at most `CHAIN_COUNT` hops within `CHAIN_RADIUS`
    of the previous hop, ties broken by the lower id, multipliers falling off by
    `CHAIN_HOP_FALLOFF` per hop. Returns `[]` while SHOCK is inactive. Input
    order cannot change the result; no RNG, no time reads.
  - All tuning lives in consts at the top of the file.
- `tests/combat/test_status_effects.gd`: exactly the four named tests.
  - `test_burn_ticks_and_expires`
  - `test_slow_stacks_with_cap`
  - `test_shock_chains_to_neighbours_deterministically`
  - `test_clear_removes_everything`
- `.uid` files for both new `.gd` files were created by the Godot import pass
  and are kept for the diff.

## Test results

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_status_effects.gd`
  -> 1 script, 4/4 tests passed, 40 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 288 scripts, 1149 tests, 1146 passed, 3 pending (GPU/Neon Storm tests that
  need a RenderingDevice in this headless sandbox), 49113 asserts, exit code 0.

## Assumptions / notes

- Not wired to anything: no `EventBus` signals, no `GameWorld` step, no scenes.
  A later WIRE ticket owns hooking `tick()` results into enemy health/speed.
- `expired` carries the `Kind` int values, not strings.
- Slow stacks reset to zero when the slow expires. Re-applying while active
  refreshes duration and adds a stack (until the cap) but never removes stacks.
- Shock chain damage is a query: the caller multiplies `damage_mult` by
  `shock_power()` and applies it to whatever ids it supplied.
- Only the assigned files were created; no existing file was edited.

## Left

- Nothing for STATUS-1. Wiring, HUD/icons and art for statuses are future tickets.
