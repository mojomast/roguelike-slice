# BAL-2D: Dreadnought Broadside fire interval

## Ticket

The BAL-SURVEY probe found the level-2 Dreadnought Broadside phase overlapping
the Gatekeeper typing phase: 2 lives lost and the two slowest level-2 clears,
with incoming volley density too high while docked. This ticket changes exactly
one value:

- `data/bosses/dreadnought.tres`, subresource `Phase_broadside`,
  `fire_interval`: `1.4` -> `1.8`.

Pin test: `tests/bosses/test_dreadnought_probe.gd::test_dreadnought_fire_interval_is_pinned`.

## Method

Command (from the repo root), seeds 0-7, level 2:

```sh
godot --headless --path . -s tools/balance_report.gd -- --level=2 --seeds=0-7
```

`lives left` is `RunState.START_LIVES` (3) minus the report's `Lives lost`, so
no upgrade in these seeds changed the starting count.

## Before (fire_interval = 1.4)

| Seed | Won | Ticks | Clear (s) | Lives lost | Lives left | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 7390 | 123.17 | 0 | 3 | 0 | 0 | 2 | 20 |
| 1 | true | 7609 | 126.82 | 0 | 3 | 0 | 0 | 2 | 20 |
| 2 | true | 7954 | 132.57 | 1 | 2 | 1 | 0 | 2 | 20 |
| 3 | true | 8379 | 139.65 | 1 | 2 | 3 | 2 | 2 | 17 |
| 4 | true | 7052 | 117.53 | 0 | 3 | 0 | 0 | 2 | 23 |
| 5 | true | 8758 | 145.97 | 1 | 2 | 1 | 0 | 2 | 21 |
| 6 | true | 8360 | 139.33 | 0 | 3 | 0 | 0 | 2 | 19 |
| 7 | true | 7684 | 128.07 | 0 | 3 | 0 | 0 | 2 | 12 |

- Clears: 8/8
- Total lives lost: 3
- Lives left mean: 2.625, min: 2
- Mean clear: 131.64 s, max clear: 145.97 s

## After (fire_interval = 1.8)

| Seed | Won | Ticks | Clear (s) | Lives lost | Lives left | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 7408 | 123.47 | 0 | 3 | 0 | 0 | 2 | 20 |
| 1 | true | 7902 | 131.70 | 0 | 3 | 1 | 1 | 2 | 20 |
| 2 | true | 7245 | 120.75 | 1 | 2 | 1 | 0 | 2 | 20 |
| 3 | true | 9076 | 151.27 | 2 | 1 | 4 | 2 | 1 | 17 |
| 4 | true | 6881 | 114.68 | 0 | 3 | 0 | 0 | 2 | 23 |
| 5 | true | 7545 | 125.75 | 0 | 3 | 0 | 0 | 2 | 21 |
| 6 | true | 8175 | 136.25 | 0 | 3 | 0 | 0 | 2 | 19 |
| 7 | true | 7054 | 117.57 | 0 | 3 | 0 | 0 | 2 | 12 |

- Clears: 8/8
- Total lives lost: 3 (unchanged from before)
- Lives left mean: 2.625, min: 1
- Mean clear: 127.68 s, max clear: 151.27 s

## Decision: reverted to the original 1.4

The retune met the raw balance gates: 8/8 clears, no increase in total lives
lost (3 both before and after), and mean clear time improved from 131.64 s to
127.68 s. However, it broke an existing contract test.
`tests/sim/test_level2_boss_defeats.gd::test_level2_dreadnought_defeated_on_seeds_0_to_7`
failed on seed 3:

```
seed 3: outcome=true lives=1 deaths=2 kills=99 ticks=9076
spawned=["Gatekeeper", "Dreadnought"] defeated=["Gatekeeper"]
boss={ "hp": 324.7, ... }
```

With `fire_interval = 1.8` the Dreadnought survived on seed 3, so the ticket's
"every existing test stays green" gate fails. Per the ticket the value was
reverted to the original `1.4` in `data/bosses/dreadnought.tres`; only this
progress note and the pin test remain. The pin test now asserts the original
`1.4`.

## Tests

- Named test: `tests/bosses/test_dreadnought_probe.gd::test_dreadnought_fire_interval_is_pinned`
  - 1/1 passed, 3 asserts.
- Whole suite with the reverted value: `timeout 900 tools/run_tests.sh`
  - Scripts 264, Tests 1079, Passing 1078, Failing 0, Risky/Pending 1
    (the pending test is the GPU-only `test_impulse_semantics_match_cpu`),
    Asserts 40533/40533.
  - Before reverting, the suite was 1077 passing / 1 failing on the level-2 boss
    seed-3 case above.

## Left / assumptions

- `data/bosses/dreadnought.tres` is unchanged (kept at the original `1.4`).
- Boss "clear times" are reported as the balance report's clear time, which
  covers the whole sector run (boss included), since the tool does not break out
  a boss-only duration for level 2.
- No other files changed and no existing test was edited.
