# BAL-TOOL-A progress

## Done

- Added `BalanceDetailLib`, a scene-free static helper for 10-second density
  buckets, empty-stretch detection, cause counts, per-seed aggregation,
  cross-seed summaries, and Markdown formatting.
- Added the optional `--detail` flag to `tools/balance_report.gd`. Without the
  flag, the original `GameWorld` script, table header, row format, summary line,
  and simulation path are unchanged.
- Added detail recording for kills, final score, deaths and shield hits by
  damaging id, live-enemy density at 0 s and every 60 simulation ticks, empty
  stretches, and paired mid-boss/end-boss spawn and defeat times.
- Added the four required tests with the exact ticket names and retained the
  Godot-generated `.uid` files for both new scripts.
- No gameplay, data, asset, or existing test files were changed. No sprite keys
  were added.
- Removed untracked `.import`/`.uid` metadata generated outside the lease by the
  required import pass; the two new leased `.uid` files remain.

## Damage attribution and metric assumptions

- Bullet causes are reported as `bullet:<BulletDef.id>`. The recorder predicts
  each existing enemy bullet's next fixed-step position with the same pure
  kinematics functions as `BulletField`, then matches the current player hitbox
  in slot order. This also works for `player_died`, whose signal carries the
  player position rather than the bullet impact position.
- Body contact and boss beams are reported as `enemy:<Entity.entity_id>`.
  Terrain is reported as `terrain:<segment id>`, with `terrain` as the fallback
  when no current segment exists. `unknown` is reserved for an event for which
  none of those collision/source routes can be identified.
- Boss-beam observation is connected only in detail mode and delegates to the
  original `GameWorld._player_hit` implementation. The original world class is
  used in both modes.
- Density counts every non-dead entity in `WorldContext.enemies`, including
  bosses and live off-screen entities. Summary means are weighted by the number
  of samples in each bucket; summary maxima are the maxima across all seeds.
- An empty stretch starts at a qualifying sample and ends at the next sample
  with an enemy or live boss (or the final simulation tick). Only durations of
  at least 4 s are emitted.
- Kills are `GameWorld.stats.kills`, which includes defeated bosses. Score is
  the final `ScoreKeeper.score`, including its normal kill, graze, cancel, and
  overflow scoring.
- A boss with no recorded defeat prints `-` for defeat time. Mean defeat time
  uses only recorded defeats and the table also prints defeated/spawned counts.

## Tests run

The full GUT suite was deliberately not run locally, per the ticket's velocity
rule. Each focused command below exited successfully.

| Command | Tests | Asserts | Result |
|---|---:|---:|---|
| `timeout 600 tools/run_tests.sh -gselect=test_balance_detail_lib.gd` | 4 | 19 | 4/4 passed |
| `timeout 600 tools/run_tests.sh -gselect=test_balance_report.gd` | 4 | 15 | 4/4 passed |
| `timeout 600 tools/run_tests.sh -gselect=test_tool_scripts_smoke.gd` | 5 | 16 | 5/5 passed |
| `timeout 600 tools/run_tests.sh -gselect=test_asset_contract.gd` | 4 | 456 | 4/4 passed |
| `timeout 600 tools/run_tests.sh -gselect=test_level_one_art.gd` | 16 | 530 | 16/16 passed |
| `timeout 600 tools/run_tests.sh -gselect=test_modules_doc.gd` | 1 | 120 | 1/1 passed |
| `timeout 600 tools/run_tests.sh -gselect=test_content_report.gd` | 3 | 19 | 3/3 passed |
| `timeout 600 tools/run_tests.sh -gselect=test_sim_sweep_lib.gd` | 4 | 18 | 4/4 passed |

The two focused balance files were rerun while iterating; the counts above are
the final observed results for each file.

Additional real probes:

- Level 2, seed 2 with `--detail`: two lives lost, attributed as one
  `bullet:enemy_round` and one `bullet:enemy_violet`, with no `unknown` cause.
- The same level/seed without `--detail` produced the identical base row and
  summary as its detail run: 8167 ticks, 136.12 s, two lives lost, two bosses,
  20 peak enemies.
- Level 2 seed 0 and level 3 seed 0 were also run singly while checking boss
  times and density before the required final sweep.

## Fixed during iteration

The first real detail run used a statically declared tool-only `GameWorld`
subclass. Godot's `-s` startup compiled that dependency before the `EventBus`
and `VFX` autoload identifiers existed, so the run produced compile errors and
no valid sample. The subclass was removed. Recording now observes the original
world after startup; subsequent real runs and all focused tests passed. No
existing test blocked the ticket.

## Required real tool output

Command:

```sh
timeout 600 godot --headless --path . -s tools/balance_report.gd -- --level=2 --seeds=0-1 --detail
```

Output:

```text
Balance report: level_2
| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 0 | true | 7995 | 133.25 | 0 | 0 | 0 | 2 | 20 |
| 1 | true | 7447 | 124.12 | 0 | 0 | 0 | 2 | 20 |
SUMMARY runs=2 wins=2 win_rate=100.0% mean_clear_s=128.68 max_clear_s=133.25

### Seed 0 detail

Kills: 100 | Score: 154524 | Lives lost: 0 | Shield hits: 0

**Lives lost by cause**
| Cause | Count |
|---|---:|
| none | 0 |

**Shield hits by cause**
| Cause | Count |
|---|---:|
| none | 0 |

**Enemy density (live count sampled every 1 s)**
| Level time (s) | Mean | Max |
|---|---:|---:|
| 0-10 | 1.5 | 5 |
| 10-20 | 2.8 | 9 |
| 20-30 | 0.0 | 0 |
| 30-40 | 2.2 | 6 |
| 40-50 | 11.6 | 19 |
| 50-60 | 7.6 | 12 |
| 60-70 | 4.2 | 8 |
| 70-80 | 1.2 | 2 |
| 80-90 | 1.0 | 1 |
| 90-100 | 1.0 | 1 |
| 100-110 | 1.0 | 1 |
| 110-120 | 1.0 | 1 |
| 120-130 | 1.0 | 1 |
| 130-140 | 0.25 | 1 |

**Empty stretches (>= 4 s, no boss)**
- Start 16.0 s, length 17.0 s

**Boss times**
| Boss | Role | Spawn (s) | Defeat (s) |
|---|---|---:|---:|
| Gatekeeper | mid-boss | 48.65 | 69.85 |
| Dreadnought | end-boss | 77.37 | 130.65 |

### Seed 1 detail

Kills: 103 | Score: 156643 | Lives lost: 0 | Shield hits: 0

**Lives lost by cause**
| Cause | Count |
|---|---:|
| none | 0 |

**Shield hits by cause**
| Cause | Count |
|---|---:|
| none | 0 |

**Enemy density (live count sampled every 1 s)**
| Level time (s) | Mean | Max |
|---|---:|---:|
| 0-10 | 1.6 | 5 |
| 10-20 | 3.4 | 10 |
| 20-30 | 0.0 | 0 |
| 30-40 | 2.7 | 10 |
| 40-50 | 13.4 | 21 |
| 50-60 | 10.4 | 13 |
| 60-70 | 6.8 | 10 |
| 70-80 | 1.8 | 2 |
| 80-90 | 1.1 | 2 |
| 90-100 | 1.0 | 1 |
| 100-110 | 1.0 | 1 |
| 110-120 | 1.0 | 1 |
| 120-130 | 0.4 | 1 |

**Empty stretches (>= 4 s, no boss)**
- Start 16.0 s, length 17.0 s

**Boss times**
| Boss | Role | Spawn (s) | Defeat (s) |
|---|---|---:|---:|
| Gatekeeper | mid-boss | 48.65 | 80.63 |
| Dreadnought | end-boss | 73.67 | 121.52 |

### Detail summary

Runs: 2 | Total kills: 203 | Mean kills: 101.5 | Total score: 311167 | Mean score: 155583.5

**Lives lost by cause**
| Cause | Count |
|---|---:|
| none | 0 |

**Shield hits by cause**
| Cause | Count |
|---|---:|
| none | 0 |

**Enemy density (live count sampled every 1 s)**
| Level time (s) | Mean | Max |
|---|---:|---:|
| 0-10 | 1.55 | 5 |
| 10-20 | 3.1 | 10 |
| 20-30 | 0.0 | 0 |
| 30-40 | 2.45 | 10 |
| 40-50 | 12.5 | 21 |
| 50-60 | 9.0 | 13 |
| 60-70 | 5.5 | 10 |
| 70-80 | 1.5 | 2 |
| 80-90 | 1.05 | 2 |
| 90-100 | 1.0 | 1 |
| 100-110 | 1.0 | 1 |
| 110-120 | 1.0 | 1 |
| 120-130 | 0.8 | 1 |
| 130-140 | 0.25 | 1 |

**Empty stretches (>= 4 s, no boss)**
- Count: 2 | Total length: 34.0 s

**Boss times**
| Boss | Role | Mean spawn (s) | Mean defeat (s) | Defeated / spawned |
|---|---|---:|---:|---:|
| Dreadnought | end-boss | 75.52 | 126.08 | 2 / 2 |
| Gatekeeper | mid-boss | 48.65 | 75.24 | 2 / 2 |
```

## Left / open issues

- No known local implementation or focused-test issues remain.
- AC-099 remains a CI gate: the full suite must run and pass on GitHub ubuntu
  and windows. It was not run in this sandbox, as required by the ticket.
