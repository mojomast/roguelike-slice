# TRK-NEON Progress Note — Level 1 Track Neon Synthwave Revision Pass

## Summary
Completed the TRK-NEON neon synthwave revision pass across all four Level 1 track build scripts (`_build_sky`, `_build_farmid`, `_build_near`, `_build_terrain`), re-rendered every track PNG, set piece, and contact sheet, added `tests/assets/test_level1_track_neon.py`, and verified all five asset test suites plus the full GUT suite.

## Changes per layer

### 1. Sky (`assets/level1/track/_build_sky/build.py`)
- Replaced soot-brown / furnace-orange sky gradients and brown smoke banks in `s03_foundry_intake`, `s04_foundry_stacks`, and `s05_coolant_trench` with deep night indigo/violet (`s03`–`s04`) and dark indigo-teal (`s05`) gradients, glowing magenta/cyan haze bands, and diagonal neon light shafts. Warm furnace amber is restricted to sparse emissive ember sparks/streaks.
- Deepened all 8 sky backing gradients so every tile sits comfortably below `0.30` mean HSV value (`0.224–0.276`) while maintaining `horizon_z = -0.85` and neighbour brightness jumps `<= 0.04` for clean 384 px crossfades.
- Render time: **58.7 s** (8 tiles + contact sheet).

### 2. Far & Mid (`assets/level1/track/_build_farmid/build.py`)
- Replaced rust/brown silhouette fills and wires in `s03`–`s05` with deep night indigo/near-black metal fills and neon violet, hot magenta, and electric cyan emissive rims.
- Added bright magenta and electric cyan lower-deck conduit rails and industrial vent/pipe strips below the bullet lane (`z < -3.85`, art `y > 900`) so `s03`–`s05` carry `5.9%–6.5%` bright neon pixels while keeping the bullet lane (`y 180..900`) strictly `<= 180/255` (~70% value).
- Render time: **53 s** (2 far tiles + 4 mid tiles + 16 chunks + contact sheet).

### 3. Near (`assets/level1/track/_build_near/build.py`)
- Replaced rust/brown industrial silhouettes and dim orange-brown cables in `s01`–`s05` with deep night indigo/near-black metal silhouettes and bright neon violet, hot magenta, and electric cyan rims, louvers, trusses, and coolant pipes.
- Retained warm furnace amber exclusively for small circular smokestack warning beacons in `s04_foundry_stacks`.
- Render time: **38.2 s** (8 tiles + 8 chunks + contact sheet).

### 4. Terrain & Set Pieces (`assets/level1/track/_build_terrain/build.py`)
- Replaced burnt-iron brown rock in `s03`–`s06` with near-black indigo rock (and dark night-indigo slate for `s06`), bringing terrain mean HSV value to `0.169–0.209` (`< 0.30`) with `0.0%` brown pixels.
- Upgraded collision edges to bright hot magenta on ceiling edges and electric cyan on floor edges (`~5.8` art px core + Fog Glow), backed by a `~16` px soft neon glow band into the rock and sparse glowing circuit ticks along both edge bands.
- Rebuilt `vent_turret`, `stack_light`, and `coolant_valve` as dark indigo bodies with cyan/magenta neon trim and sparse glowing amber furnace vents (eliminating tan boxes); kept `billboard`, `holo_tower`, and `storm_pylon` faithful to the first pass.
- Render time: **36 s** (4 terrain tiles + 4 chunks + 6 set pieces + contact sheet).

## Before / After Metrics (Selected Industrial & Key Assets)

| Asset | Before Brown % | After Brown % | Before Mean Val | After Mean Val | Before Neon % | After Neon % |
|---|---:|---:|---:|---:|---:|---:|
| `s03_foundry_intake/sky.png` | 71.6% | 0.0% | 0.41 | 0.266 | 0.00% | 2.05% |
| `s04_foundry_stacks/sky.png` | 85.5% | 0.0% | 0.43 | 0.267 | 0.00% | 1.64% |
| `s05_coolant_trench/sky.png` | 53.9% | 0.0% | 0.37 | 0.257 | 0.42% | 1.46% |
| `s03_foundry_intake/far.png` | 42.7% | 0.0% | 0.20 | 0.356 | 0.00% | 5.94% |
| `s04_foundry_stacks/far.png` | 62.3% | 0.0% | 0.21 | 0.361 | 0.00% | 5.98% |
| `s05_coolant_trench/far.png` | 49.5% | 0.0% | 0.21 | 0.364 | 0.00% | 5.97% |
| `s03_foundry_intake/mid.png` | 17.0% | 0.0% | 0.23 | 0.432 | 0.14% | 5.95% |
| `s04_foundry_stacks/mid.png` | 19.9% | 0.0% | 0.23 | 0.472 | 0.04% | 6.41% |
| `s05_coolant_trench/mid.png` | 16.4% | 0.0% | 0.24 | 0.553 | 0.24% | 6.53% |
| `s03_foundry_intake/near.png` | 52.1% | 0.0% | 0.26 | 0.411 | 0.07% | 6.93% |
| `s04_foundry_stacks/near.png` | 45.6% | 0.0% | 0.24 | 0.369 | 0.06% | 7.18% |
| `s05_coolant_trench/near.png` | 40.5% | 0.0% | 0.26 | 0.380 | 1.47% | 8.20% |
| `s03_foundry_intake/terrain.png` | 95.7% | 0.0% | 0.33 | 0.184 | 0.00% | 4.23% |
| `s04_foundry_stacks/terrain.png` | 94.2% | 0.0% | 0.35 | 0.202 | 0.01% | 5.39% |
| `s05_coolant_trench/terrain.png` | 94.1% | 0.0% | 0.36 | 0.209 | 0.25% | 5.46% |
| `s06_storm_front/terrain.png` | 78.0% | 0.0% | 0.31 | 0.169 | 0.01% | 2.82% |
| `s04_foundry_stacks/vent_turret.png` | 47.5% | 0.0% | 0.68 | 0.528 | 0.00% | 19.28% |
| `s04_foundry_stacks/stack_light.png` | 47.9% | 1.2% | 0.70 | 0.711 | 0.00% | 24.41% |
| `s05_coolant_trench/coolant_valve.png` | 41.0% | 0.0% | 0.64 | 0.537 | 9.38% | 18.74% |

## Test Results
- `python3 -m unittest tests.assets.test_level1_track_neon -v`: **3/3 passed** (27.0 s).
- `python3 -m unittest tests.assets.test_level1_track_sky -v`: **2/2 passed** (57.8 s, full Blender re-render).
- `python3 -m unittest tests.assets.test_level1_track_farmid -v`: **2/2 passed** (20.4 s).
- `python3 -m unittest tests.assets.test_level1_track_near -v`: **3/3 passed** (53.9 s, full Blender re-render).
- `python3 -m unittest tests.assets.test_level1_track_terrain -v`: **2/2 passed** (12.7 s).
- `tools/run_tests.sh`: **315/315 passed** across 79 scripts (3850 asserts, 69.2 s).

## What is left / Assumptions
- None. All deliverables are rendered and verified; no existing tests were modified; no untracked `.import` files remain.
