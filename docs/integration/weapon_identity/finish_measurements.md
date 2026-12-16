# WI-FINISH — production campaign comparison

Measured gameplay revision: `237dd44f` (subsequent commits during collection
were documentation only). Godot 4.8 stable, unchanged
`tools/weapon_identity_baseline.gd` observer, fresh read-only profiles, normal
difficulty, pressure 0, classic deck, stock Autopilot, typing enabled, no gameplay
resource or input substitutions. The frozen comparison remains `3fa0b009`;
its reports and hashes were not changed. See `baseline_report.md` for that
revision's measurement bounds and pre-typing-fix status.

## Outcomes

Three unique seeds plus one deterministic repeat; this is a small comparison
batch, not a statistical balance certification or a human skill evaluation.

| Seed | Frozen outcome / final score | Integrated outcome / final score | End-boss kills | Deaths, old → new | Tunnel returns | Typing segments, old → new |
|---|---|---|---|---|---|---|
| 7 | boss kill / 1,913,369 | boss kill / 1,729,462 | 5 → 5 | 0 → 0 | 5/5 | 21 → 21 |
| 11 | boss kill / 1,187,948 | boss kill / 987,824 | 5 → 4 | 0 → 1 | 5/5 | 21 → 19 |
| 23 | boss kill / 1,726,150 | boss kill / 1,580,381 | 5 → 5 | 2 → 2 | 5/5 | 21 → 19 |

All three integrated runs cleared five sectors and killed the final boss.
Seed 11's Heart of the Vein escaped at the existing 75-second limit: that is
an earlier-sector escape, not an all-boss-kills pass. Final lives were 8, 7 and
6. There were no timeouts or invalid terminal outcomes. Seed 7's repeat matched
its entire normalized gameplay report, including choices, damage observations,
typing, tunnel results and boss timings. No script/parse/compile/load diagnostics
appeared in the four observer logs; baseline shutdown diagnostics remain.

## End-boss time, seconds (frozen → integrated)

| Boss | Seed 7 | Seed 11 | Seed 23 |
|---|---:|---:|---:|
| Core Warden | 6.367 → 9.033 | 6.483 → 8.300 | 6.950 → 8.283 |
| Dreadnought | 9.333 → 14.233 | 37.267 → 13.483 | 32.217 → 22.867 |
| Heart of the Vein | 7.000 → 11.200 | 8.000 → **75.000 escape** | 8.133 → 8.633 |
| Ink Tyrant | 6.533 → 19.850 | 8.883 → 9.017 | 9.650 → 16.500 |
| Forge Core | 8.800 → 9.517 | 10.983 → 20.400 | 69.067 → 30.350 |

The live acquisition policies change the selected weapons/cards, and the
integration includes earlier typing/targeting corrections. These are whole-run
outcomes, not an isolated damage-multiplier experiment. No enemy health, boss
threshold, difficulty or encounter timing was retuned from this batch.

## Acquisition and bot limits

- Seed 7: Storm Harvester → Solar Lance → Heliocentric Oath → Thunder Cathedral;
  a real shop purchase also installed Reflect to Charge.
- Seed 11: Prismatic Choir → Mirror Engine → Scatter Rounds → Graviton Well.
- Seed 23: Blood Bloom → Solar Lance → Heliocentric Oath → Graviton Well.

This records normal automatic acquisition, including real evolution cards. The
stock pilot still supplies no side parry, staged charge, swap or Overdrive
activation; every corresponding observer count is zero. The six deliberate-input
lab demonstrations and the separate evolved-campaign pilot own that acceptance.
In particular an empty Mirror is not a useful stock-bot loadout. These runs do
not justify weakening charge/reflection identities to accommodate that bot.

## Damage bounds and timing

Seed 7 rail accepted damage is 900.479, effective-HP bounds [409.779, 900.479],
overkill upper bound 490.700, 143 kills across all tunnels, and 204 incomplete
observation ticks. The frozen corrected seed-7 report has accepted 1,214.527,
bounds [288.900, 1,214.527], overkill upper bound 925.627 and 145 kills. Neither
aggregate establishes exact effective rail damage or overkill. Side observations
retain the original newly-spawned-target visibility limitation and no per-weapon
attribution claim.

Integrated seed-7/repeat/11/23 headless mean step costs were 8.482/5.932/5.183/
1.757 ms on a shared host running concurrent tests and software-rendered movies.
The repeated seed's different cost with identical gameplay demonstrates host
contention. These are not rendered frame times or a performance regression
estimate. No human listening/playtesting claim follows from these measurements.

## Reproduction and hashes

```sh
XDG_DATA_HOME=/tmp/opencode/wi-finish-baseline-7 godot --headless --path . \
  -s res://tools/weapon_identity_baseline.gd -- --autoplay --seed=7 \
  --max-steps=120000 --output=res://docs/integration/weapon_identity/finish_seed7.json
```

Use a new profile per invocation; repeat with seeds 11 and 23. Logs from the
recorded batch are `/tmp/opencode/wi-finish-baseline-{7,7_repeat,11,23}.log`.
Normalize using the observer's `fingerprint` exclusions, then serialize sorted,
compact UTF-8 JSON. Both seed-7 gameplay fingerprints are:

`3b28b4c515830b7336260645b7321ed4656b8d500b06c8613583ac72bae15886`

| Raw artifact | SHA-256 |
|---|---|
| `finish_seed7.json` | `fbaf6a83fdfc2a119561943d24c6e84969e6583e43d8bc416566385a08dcdaf7` |
| `finish_seed7_repeat.json` | `c2344c003a2d0a328bf65ed7a4ca51bcba681c3cefa40dc38a8453a258baae38` |
| `finish_seed11.json` | `99fd32c9770da0b40153ed25dcdfa3e26052f86c1387413cf984bdcf71124d13` |
| `finish_seed23.json` | `321feb034d8fe22ba6242235f05793658b91325a097e35b3f59896d8b28dd90b` |
