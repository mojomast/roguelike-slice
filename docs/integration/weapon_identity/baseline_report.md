# Operation Weapon Identity — unchanged production baseline

**Frozen source:** `3fa0b009` (descendant of Bullet Ballet `136fbc7b`), **pre–Cel Shock Continue/bonus typing-modal UI fix**. The later `b2fe7656` release-base correction and all WI-RUNTIME/composer changes are excluded. `bb-camera` was revalidated directly against Git blobs at `3fa0b009`: **1,747/1,747 source/data/project files match, zero mismatches**.

This is a four-run initial measurement batch plus the two review-authorized paired v2 seed-7 runs, not a balance tuning experiment. No production gameplay/default/data or existing test was edited.

> **V1 measurement erratum:** the original JSON is preserved, but v1 rail effective/overkill values are bounds only, v1 rail kills is latest-tunnel-only, and v1 per-boss damage attribution is unreliable. V2 corrects these fields and the earlier-escape completion policy. See [`baseline_erratum.md`](baseline_erratum.md). Original gameplay outcomes and boss durations remain valid.

## Production-path result

Every run used the real `main.tscn`, normal `RunController` campaign, stock Autopilot and modals, classic deck, fresh read-only profile, Normal difficulty, pressure 0, dynamic difficulty off, typing inserts on, and five-region campaign order. All drafts, first-route choices, shops/rest/boons and tunnel inputs came from production policy.

| Seed | Outcome | End-boss kills | Sector clears | Typing segments | Tunnel entry/return | Player deaths | Boss escapes | Score | Final lives |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 7 | `boss_kill` | 5 | 5 | 21 | 5/5 | 0 | 0 | 1,913,369 | 8 |
| 11 | `boss_kill` | 5 | 5 | 21 | 5/5 | 0 | 0 | 1,187,948 | 8 |
| 23 | `boss_kill` | 5 | 5 | 21 | 5/5 | 2 | 0 | 1,726,150 | 6 |
| 7 repeat | `boss_kill` | 5 | 5 | 21 | 5/5 | 0 | 0 | 1,913,369 | 8 |

All runs also killed five mid-bosses. The corrected policy permits an earlier-sector escape when the sector-5 boss is killed; all-end/all-boss achievements are separate. No original outcome changes because every v1 run killed the final boss and had no escapes. Seed 23's two deaths were non-terminal and remain visible; they are not misclassified as a death outcome. All 20 tunnel sections returned to side view, selected `upper_reef`, and observed the authored charge and reflection opportunity latches. No run timed out or was invalid. The separate 12,000-step instrumentation probe correctly reports `timeout`, not completion.

Raw v1 data: [`baseline_seed7.json`](baseline_seed7.json), [`baseline_seed11.json`](baseline_seed11.json), [`baseline_seed23.json`](baseline_seed23.json), [`baseline_seed7_repeat.json`](baseline_seed7_repeat.json). Corrected v2 data: [`baseline_seed7_v2.json`](baseline_seed7_v2.json) and [`baseline_seed7_repeat_v2.json`](baseline_seed7_repeat_v2.json) (pair comparison below). Method and gaps: [`baseline_method.md`](baseline_method.md). Exact difficulty/economy math: [`baseline_difficulty.md`](baseline_difficulty.md).

## Paired determinism

### Corrected v2 pair

The two v2 runs produced equal complete gameplay fingerprints, including rail bounds/kill aggregation and independently attributed boss damage. Runtime entity IDs used only for observation identity, host timing and driver indices are excluded. Canonical JSON SHA-256 for both:

```text
062fb676f65c19a2316269e2bf6b1290d30db243dad1460f7ebcb4e6b6816471
```

Both v2 runs have 68,405 measured world samples and identical rail values: accepted 1214.5267692, effective bounds [288.90016656, 1214.5267692], overkill upper bound 925.626602640001, 145 kills, 179 incomplete ticks, 120 unresolved removals and 120 untracked targets. Outer driver steps are 69,321/69,320 for the same title-scheduling reason as v1.

### Original v1 pair

The original seed 7 and repeat also produced equal complete gameplay fingerprints after excluding only host performance/wall/output fields and driver scheduling indices. Canonical JSON SHA-256 for both:

```text
7255b3a88483f192337e3abafbf8addc31b91df3740f222522d9505b9d6010bb
```

The match includes every boss outcome/duration, damage total, draft/route/shop choice, resolved-difficulty sample, typing/tunnel count, score, kill/graze/death/capsule/volley total, economy and final rack. The first run took 69,320 outer driver steps and the repeat 69,321 because two real initial scene frames can advance the title timer by a host fraction; both took **68,405 measured world/RunController samples** and have identical world-tick results. Host wall time was 125.677 s vs 138.973 s and is excluded. This is one repeated seed, not proof across platforms or a seed distribution.

## Boss durations

Fixed-step seconds from spawn to actual kill; three unique seeds, with min–max used as a range rather than a confidence interval.

| End boss | Seed 7 | Seed 11 | Seed 23 | Mean | Min–max |
|---|---:|---:|---:|---:|---:|
| Core Warden | 6.367 | 6.483 | 6.950 | 6.600 | 6.367–6.950 |
| Dreadnought | 9.333 | 37.267 | 32.217 | 26.272 | 9.333–37.267 |
| Heart of the Vein | 7.000 | 8.000 | 8.133 | 7.711 | 7.000–8.133 |
| Ink Tyrant | 6.533 | 8.883 | 9.650 | 8.356 | 6.533–9.650 |
| Forge Core | 8.800 | 10.983 | 69.067 | 29.617 | 8.800–69.067 |

The Forge Core seed-23 fight ended in a real kill at 69.067 s, below the 75 s escape threshold. The large Dreadnought/Forge variance is baseline evidence for later paired experiments, not a license to retune in this ticket. Three seeds are insufficient for percentile or significance claims.

## Mechanic/event coverage

| Metric | Seed 7 | Seed 11 | Seed 23 |
|---|---:|---:|---:|
| Kills / grazes / deaths | 1,529 / 3 / 0 | 1,262 / 4 / 0 | 1,337 / 71 / 2 |
| Player volleys / cancels / capsules | 4,641 / 280 / 333 | 5,464 / 660 / 330 | 5,624 / 989 / 325 |
| Power activations | 11 | 10 | 20 |
| Side charge volleys/bullets | 0 / 0 | 0 / 0 | 0 / 0 |
| Side reflections / perfect | 0 / 0 | 0 / 0 | 0 / 0 |
| Actual swaps / requests | 0 / 0 | 0 / 0 | 0 / 0 |
| Overdrive activations / finishes | 0 / 0 | 0 / 0 | 0 / 0 |
| Rail charge rewards / reflection latches | 5 / 5 | 5 / 5 | 5 / 5 |
| Typing words / letters / mistakes | 166 / 987 / 22 | 169 / 984 / 29 | 170 / 975 / 18 |

The side zeros are a **stock-bot coverage limit**: side Autopilot supplies movement/fire/power but no side charge/parry/swap/Overdrive intent, and WeaponSystem bypasses staged charge for the bot. They are not claims that those mechanics are absent. The tunnel pilot exercises its own charge/parry path.

Draft picks were:

- Seed 7: `rail_driver`, `pop_art_barrage`, `hot_wire`, `overclock_bar`; shop `ripple_laser` for 32 scrap.
- Seed 11: `arc_coil`, `fifth_option`, `bulwark`, `quick_study`; shop `rail_driver` for 32.
- Seed 23: `arc_coil`, `gamblers_bar`, `steam_surge`, `second_helping`; shops `rail_driver` for 32 and `bounce_cursor` for 91.

Raw reports retain route offers/choices, beats, power slots/levels, relics, boons and earned-scrap reasons.

## Damage observations and bounds — corrected v2

These are observability scopes, **not DPS**. Lethal and noncombat despawn both erase rail `target_hp`, and newly spawned targets can be absent from the pre-tick snapshot. V2 therefore does not claim true rail overkill.

Both corrected seed-7 runs produced these identical bounds:

| Rail accepted | Effective HP lower | Effective HP upper | Overkill upper | Kills, all tunnels | Complete? |
|---:|---:|---:|---:|---:|---|
| 1,214.527 | 288.900 | 1,214.527 | 925.627 | 145 | No |

The v2 observer recorded 179 incomplete ticks, 120 unresolved removals and 120 untracked same-tick targets. Exact overkill is available only for a complete surviving-target tick, not for this aggregate. V1's rail kills value of 29 was the last tunnel only; 145 is the corrected sum of positive per-tick kill deltas.

For the unrepeated v1 runs, the original numbers may be read **only** as follows:

| V1 seed | Accepted, valid | Effective HP lower bound | Overkill upper bound | V1 kills field meaning |
|---|---:|---:|---:|---|
| 7 | 1,214.527 | 288.900 | 925.627 | Last tunnel only: 29 |
| 11 | 1,171.691 | 432.136 | 739.555 | Last tunnel only: 29 |
| 23 | 1,063.108 | 372.809 | 690.299 | Last tunnel only: 28 |

Side accepted/effective/overkill values describe observed `Health.damaged` calls only. Observer attachment after a world tick can miss a newly spawned entity damaged earlier in that tick, so this is not a complete combat ledger. V1 per-boss accepted/effective/overkill attribution is unreliable and must not be used. V2 instead binds every descendant Health component to its actual root boss entity row; corrected seed-7 values are in `baseline_seed7_v2.json`.

## Resolved difficulty observations

Normal/pressure-0/dynamic-off kept bullet speed, enemy fire, damage taken, invulnerability, telegraph, drop and game-speed channels at identity throughout all three unique runs. Overkill Heat remained active as builds changed:

- Sector enemy-HP scale ranged from **1.0 to 1.1940608** across sampled runs/sectors.
- Corresponding spawn-rate scale reached **1.03881216**.
- These are build-driven `H` and `S=1+0.2(H-1)`, not hidden health matching to current measured DPS.

Raw `build_power_last` is the resolved enemy-HP build scale H, not raw offense. Full composition and all consumers are audited in `baseline_difficulty.md`.

## Headless fixed-step cost and maxima

Observation cost is excluded from samples. These numbers include world plus RunController fixed-step work under headless dummy rendering on a shared host; they are **not rendered frame times or budgets**.

| Run | Samples | Mean ms | p50 ms | p95 ms | Max ms | Max entities | Max bullets | Max pickups |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 7 | 68,405 | 1.685 | 1.550 | 3.815 | 234.690 | 8 | 57 | 524 |
| 11 | 70,271 | 4.997 | 3.133 | 16.312 | 215.470 | 14 | 131 | 494 |
| 23 | 73,456 | 1.457 | 1.012 | 4.451 | 167.075 | 20 | 169 | 527 |
| 7 repeat | 68,405 | 1.918 | 1.587 | 5.222 | 261.985 | 8 | 57 | 524 |

Host contention was visibly large (seed-11 wall time 357.879 s); do not compare these as gameplay changes. Pickup maxima are live `PickupField` child counts.

## Verification

Godot `4.8.stable.official.6b1d9928d`, frozen cache, isolated user profiles:

- `test_weapon_identity_baseline.gd`: **14/14 tests, 56 assertions passed**. Covers final-kill completion with earlier escapes, all-boss achievement separation, terminal escape/death/invalid policy, two-tunnel kill aggregation, lethal/noncombat despawn bounds, same-tick spawn uncertainty, stable same-name boss attribution, nearest-rank perf and fingerprint exclusions.
- `test_run_sim.gd`: **3/3 tests, 7 assertions passed**. Existing same-sector determinism, sector clear and five-sector draft run regression; this helper disables typing and is not substituted for the production baseline.
- `test_campaign_tunnels.gd`: **8/8 tests, 164 assertions passed**. All five campaign launch/return paths plus transition, collision, damage and exit lifecycle checks.
- All four v1 and two v2 production JSON files parse. Final production/test logs contain no `SCRIPT ERROR`, parse/load/collection errors or ignored scripts. Console shutdown retains the known two-ObjectDB/one-resource warning.
- Full-suite CI and independent parent review remain pending; no commit or push was made.

## Frozen raw hashes

| Artifact | SHA-256 |
|---|---|
| `baseline_seed7.json` | `99936aa9ae1d6cf7591982d5fdbf48f108f39de2d4d8503a37f0d40497b0c197` |
| `baseline_seed11.json` | `cd7c46a40969ee515f19ad5e75a57210f5801f51c2344331cbaf67342c4819f9` |
| `baseline_seed23.json` | `8ee2981d47849f91896f393a1ad7f1322009e2dec0a7e481439d86d2f73525a4` |
| `baseline_seed7_repeat.json` | `4bb549ad048a4fed6ba16aa3c1b8576f711228bb346aa64e6f322729fac9712e` |
| `baseline_seed7_v2.json` | `6ebcbad9ea002f3936517fd4d54393f8cdafd98bcee6f88df4621f74aaa6ed1b` |
| `baseline_seed7_repeat_v2.json` | `34e1da4ab2d7a69a1271ec427e41d68c3e8916159b3e15d2111768841a542008` |

Final observer SHA-256: `d5b48780c2a523096234f0d018c70c0d559f39384546ad3a0f6922e8c5746793`. Final metric-policy SHA-256: `e4e2c71a475f9ed3ab66ca8e742462ef1a0ee8e72c4f6d7bb6d6365cc65556db`.

## Explicit limits / next measurement boundary

No audio-listening, human-play, rendered visual, cross-platform, per-weapon attribution, generic staged-charge, side parry/swap/Overdrive, or statistically adequate seed-sweep claim is made. Difficulty extrema are sampled every 15 driver steps, not exported every tick. Rail charge/reflection are authored opportunity latches. This baseline must be compared later against the **new** runtime with separately scheduled paired runs; it does not validate the Cel UI fix or any later runtime/composer change.
