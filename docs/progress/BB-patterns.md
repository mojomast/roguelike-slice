# BB-11..20 — pattern contract

Own `src/bullets/pattern_def.gd`, `pattern_runner.gd`, shipped enemy and boss
`data/patterns/*.tres` and `tests/bullets/test_ballet_patterns.gd`. Exercise
moving openings, braided streams, mixed-size speed waves and turning flowers
in the live five-stage roster. Validate clearance, determinism and live field
output in the new test, alongside the existing bullet, boss and enemy suites.
Parent runs imports, UID generation and GUT.

## Implemented

`PatternDef` and `PatternRunner` now support split FAN banks whose opening
sweeps between fixed edges, opposing strand movement, rotating RING speed
petals, and a second BulletDef with an independent speed scale and stride.
The existing emitter's spin is the clock. `lock_aim` keeps follow-up volleys
on target even after a rotating pattern. All additions are opt-in. No extra
random draws, timers or per-projectile nodes. The changed resources are already
referenced by the stage roster, including multi-gun phases and parts.

| Stage | In play |
| --- | --- |
| 1 | Turret opens a lane, Spinner draws short spiral runs (rank speed corrected from 15 to 0.15), Gatekeeper crosses pairs, Core Warden rotates a four-tip flower and straight spiral arms. |
| 2 | Hatch weaves four timed pairs; Dreadnought batteries cross broadsides, mix big slow flak with small fast shots and finish with spiral bursts. |
| 3 | Fibrin and Clot sweep web openings. Heart pulses alternate heavy drops and quick small shots around a three-lobe ring. |
| 4 | Paint and Windup introduce moving gaps; Ink Tyrant widens the wash into banks and rotates a three-tip overpaint ring. |
| 5 | Piston pairs cross, Hive Guardian sweeps, Forge mixes fast sparks and slow slag in moving banks and spins a six-tip ring. |

## Validation and handoff

`tests/bullets/test_ballet_patterns.gd` adds five GUT tests: clearance and
spacing across eight live resources, ranks 0/1/2 and 24 volleys; reachable
space between Forge's two scaled guns over 12 volleys; timed Hatch crossings
and exact repeatability; Forge speed/size and aim recovery; Warden flower
rotation. Run `tools/run_tests.sh -gselect=test_ballet_patterns.gd`, then the
bullet, component, enemy, boss, typing and sim suites. Parent owns Godot
import, UID and test runs; engine results and visual balance are pending.

`git diff --check` passed for the pattern code and resources. A standalone
numeric check of the eight authored openings found at least 28px clearance
at 180px using a conservative 9px projectile radius. A separate sampled
geometry check retained reachable lanes through all 12 Forge volleys at
both six and seven shots per gun.

The geometry checks isolate each pattern or coordinated pair with fixed
muzzles. They do not establish full-stage survivability with moving bosses,
parts, beams, lingering shots or other enemies. Burst timing uses Emitter,
since BulletField.cancel_all clears live shots but not delayed generator
entries. Old replays may play differently with the retuned content; the
same new inputs and seed should reproduce the same pattern sequence.
