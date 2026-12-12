# UPG-4 — Spin-Up

## What is done

- `src/upgrades/rule_set.gd`: added two rule keys with classic defaults:
  - `spin_up_max` (float, `0.0` = off)
  - `spin_up_time` (float seconds, `2.0`)
  Both are additive floats (not in `MULTIPLY_KEYS`), so a card value of `0.6`
  stacks additively onto the `0.0` default.
- `src/weapons/weapon_system.gd`: tracks continuous held-fire time and short
  release gaps. While the trigger is held the cooldown multiplier ramps
  linearly from `1.0` to `1 / (1 + spin_up_max)` over `spin_up_time`. A release
  gap longer than `SPIN_UP_RELEASE_RESET` (0.25 s) resets the ramp. With
  `spin_up_max == 0.0` the tick and multiplier short-circuit and the original
  cooldown math (`cooldown / fire_rate_mult`) runs unchanged.
- `data/upgrades/spin_up.tres`: Uncommon (`rarity = 1`), `tags = ["weapon"]`,
  effects `spin_up_max = 0.6`, `fire_rate_mult = 0.9`.
- `data/art/level1_keys.tres`: one alias `card_icon_spin_up` inserted directly
  after `card_icon_chain_reaction`, reusing `mut_rapid_fire`.
- `tests/upgrades/test_spin_up.gd` (+ generated `.uid`) with exactly the named
  tests: `test_spin_up_default_off`, `test_spin_up_ramps_fire_rate_while_holding`,
  `test_spin_up_resets_when_fire_released`.

## Test results

- `tools/run_tests.sh -gselect=test_spin_up.gd`: **3/3 tests passed, 10 asserts.**
- `tools/run_tests.sh` (whole suite): **354/355 passing, 4423/4424 asserts,
  93 scripts.** The single failure is the pre-existing
  `tests/sim/test_run_sim.gd::test_autopilot_wins_a_full_run_with_a_weapon_draft`
  (line 33), described below.

## Blocker: existing seeded draft test

The full suite has one failure that the ticket's SPEC makes unavoidable without
editing a read-only test. That test plays seed 7 and asserts the run's tracked
draft picks include `arc_coil` or `rail_driver`:

```
tests/sim/test_run_sim.gd:33
assert_true(picks.has("arc_coil") or picks.has("rail_driver"), "first draft took a weapon card")
```

`RunState.roll_draft` guarantees one `weapon`-tagged card in the first offer and
draws it with `SeededRng.weighted_pick` over the sorted list of weapon cards.
Before this ticket the weapon pool was `arc_coil` (weight 3), `rail_driver` (1),
`ripple_laser` (1), `scatter_rounds` (1) — total 6. Seed 7's first draft roll is
`0.52303 * 6 = 3.14`, which lands on `rail_driver`, so the test passed.

Adding the required Uncommon `spin_up` card (weight 3, sorted last among weapon
cards) makes the total 9, so the same roll becomes `0.52303 * 9 = 4.71`, which
lands on `ripple_laser`. The tracked picks change from
`["rail_driver", ...]` to `["ripple_laser", "head_start"]`, and the stale
assertion fails.

Per the worker rules, existing tests are read-only, so this test was **not**
edited, skipped or weakened. A real fix belongs to the owner of
`tests/sim/test_run_sim.gd`: the assertion should accept any weapon card (or be
re-derived from the current pool) instead of hard-coding two ids.

Two data-only workarounds would force the suite green but both contradict the
SPEC, so neither was used:

- `rarity = 2` (Rare instead of the required Uncommon) changes the tagged
  weight so seed 7 lands back on `rail_driver`.
- `tags = []` keeps Spin-Up out of the guaranteed weapon draw, but the SPEC
  explicitly says `tags weapon`.

Keeping the specified card is the reason the full suite reports 354/355 rather
than a falsely green result.

## Assumptions

- The ramp is fed by the `firing` flag passed to `WeaponSystem.update`, so any
  source of held fire (human, autofire, bot) spins the weapon up.
- `spin_up_time` is clamped to `>= 0`; a zero time means full spin-up
  immediately.
- The ramp applies to cooldown-based weapons (projectiles, rail, chain, ripple,
  missiles); continuous beams and charge releases are unchanged.
- `card_icon_spin_up` intentionally reuses `mut_rapid_fire` so no new art is
  required.

## Files changed

- `src/upgrades/rule_set.gd`
- `src/weapons/weapon_system.gd`
- `data/upgrades/spin_up.tres`
- `data/art/level1_keys.tres`
- `tests/upgrades/test_spin_up.gd`
- `tests/upgrades/test_spin_up.gd.uid`
- `docs/progress/UPG-4.md`
