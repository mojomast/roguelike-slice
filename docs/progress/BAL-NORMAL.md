# BAL-NORMAL: NORMAL campaign floor

## Done

- `data/bosses/forge_core.tres` `hp` 420 -> 380. `core_radius` stays 4.
  Gatekeeper stays at 114. Heart of the Vein `core_radius` (the #513 change)
  stays 4. Difficulty multipliers are unchanged; NORMAL is still the identity.
- `tests/boss/test_forge_core.gd` now pins 380: equal to the Heart of the Vein
  and 4 below the Dreadnought, within 0.001. The old pin was Heart + 40 and
  Dreadnought + 36, which encoded 420.
- `docs/BALANCE.md` has the December 14, 2026 entry with the measured tables.

## Campaign (seeds 0-7, random policy, sectors 1-5)

Command, run on the before tree and again after the hp edit:

```sh
godot --headless --path . -s tools/campaign_report.gd -- \
  --seeds=0-7 --policy=random --sectors=1-5
```

| Seed | Before (420) | After (380) |
|---:|---|---|
| 0 | loss, sector 5 | win |
| 1 | loss, sector 2 | loss, sector 2 |
| 2 | win | win |
| 3 | win | win |
| 4 | loss, sector 5 | loss, sector 5 |
| 5 | win | win |
| 6 | win | win |
| 7 | win | win |
| Campaign | 5/8 (62.50%) | 6/8 (75.00%) |

Sector 5 cleared 5/7 -> 6/7, mean length 182.74 -> 178.00 s, mean lives lost
1.14 -> 0.86. Sectors 1-4 were identical, including scrap. Seed 0 (required)
was the seed the 40 hp cut saved. Seed 7 already won and still wins.

Gatekeeper 114 -> 110 was not applied. The floor (>= 6/8, seeds 0 and 7
winning) was met by the Forge Core cut alone, and sectors 1-4 did not move,
so the sector 2 loss (seed 1) is unchanged on purpose.

## Tests

`tools/run_tests.sh` with `-gdir=res://tests/boss` plus the autopilot, level 2,
level 5, boss-duel, boss-data lint and campaign-report lib scripts:

33 scripts, 120 tests, 120 passing, 2463 asserts, 334.24 s. Exit 0.
`test_autopilot_v2.gd` still has seeds 0-7 winning. `test_forge_core.gd` is 3/3.
`test_level5_autopilot.gd` is 2/2 (every seed still defeats Forge Core).

## Left

Nothing for this ticket. Core radius stays 4 px. Gatekeeper stays at 114.

## Failed

Nothing in the sim or the test run. Seed 4 still dies in sector 5 and seed 1
still dies in sector 2. Both are inside the 6/8 floor.
