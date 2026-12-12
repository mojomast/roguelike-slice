# BAL-2: seed-5 autopilot balance fix

## Done

- Changed only `data/weapons/rail.tres`: Rail damage **9.0 -> 10.0**. Cooldown,
  width, upgrades, Synapse Chain, levels, autopilot and tests are unchanged.
- This raises Rail's nominal single-target DPS per firing origin from
  `9.0 / 0.55 = 16.36` to `10.0 / 0.55 = 18.18` (+11.11%).
- All eight full-run seeds now win, and the complete suite stays green.

## Reproduction and root cause

The unmodified test reproduced the reported result:

```text
seed 5: cleared 2, outcome false, lives 0, kills 191, deaths 3,
ticks 13863, picks [rail_driver, synapse_chain]
```

A temporary instrumented run under `test_results/` recorded the lethal collision,
boss health, slot purchases and weapon output without changing production or test
code. The probe was removed after use.

One important harness detail: `tests/helpers/run_sim.gd` preloads `stage_1.tres`
for every sector and increases the rank by sector. Thus the failing third sector
is the ranked stage-1 simulation, including its **Gatekeeper** mid-boss at 23 s;
it does not load `level_3.tres`. The separate real blood-level autopilot test was
also run in the full suite and passes.

All three baseline deaths were **body contact with Gatekeeper**, not enemy
bullets, beams or a wave pattern:

| Sector | Sector time | Gatekeeper HP after contact | Consequence |
|---|---:|---:|---|
| 2 | 27.317 s | 56.691875 | First death; power reset |
| 2 | 35.350 s | 11.691875 | Second death; one life remains |
| 3 | 29.033 s | 37.976000 | Final death; run lost |

Sector 3 buys DOUBLE at 0.017 s, selecting Synapse Chain, then MISSILE at 6.533 s
and one OPTION at 28.317 s. Its relevant nominal slot DPS values are:

| Weapon | Calculation | DPS |
|---|---|---:|
| Base shot after a death reset | data default | 9.09 |
| Synapse Chain, one target per origin | `2.2 / 0.238` | 9.24 |
| Synapse Chain, five targets per origin | `5 * 2.2 / 0.238` | 46.22 |
| Rail before the fix, per entity per origin | `9.0 / 0.55` | 16.36 |

Synapse Chain's aggregate multi-target damage is therefore good, but an exposed
single boss core receives only the 9.24 DPS row per origin. Rail has much better
single-target pressure. Improving Rail's sector-2 Gatekeeper timeline preserves
more resources for the Synapse Chain sector instead of weakening the chain weapon
or changing the bot.

## Tuning attempts

1. **Synapse Chain damage 2.2 -> 2.3** kept its DPS within Arc's 5% contract
   (9.66 vs Arc's 9.23), but seed 5 still died on the same sector-3 tick with
   Gatekeeper at 35.384 HP. Reverted.
2. **Rail damage 9.0 -> 9.5** still lost seed 5: the second sector-2 contact left
   Gatekeeper at 9.691875 HP, followed by a sector-3 contact at 27.833 s.
   Reverted.
3. **Rail damage 9.0 -> 10.0** is the shipped one-field change. The instrumented
   seed-5 run clears all three sectors with one life, two total deaths, 246 kills
   and 12,421 ticks; sector 3 has no death.

## Verification

- Baseline: `timeout 170 tools/run_tests.sh -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
  - 2/3 tests passed; `test_seeds_zero_to_seven_win` failed only on seed 5.
- Fixed targeted test: `timeout 170 godot --headless --path . -s addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/player/test_autopilot_v2.gd -gexit`
  - **3/3 tests passed, 12 assertions**; all seeds 0..7 win and determinism passes.
- Full suite: `timeout 900 tools/run_tests.sh`
  - **179 scripts, 700/700 tests passed, 15,782 assertions**, 101.293 s.
  - This includes `test_synapse_chain.gd`, `test_run_sim.gd` and the real
    `test_level3_autopilot.gd` blood-level guard.

Token usage: approximately **38,000 tokens** including diagnostic and test output;
the runtime does not expose an exact token meter.
