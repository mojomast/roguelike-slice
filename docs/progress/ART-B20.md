# ART-B20 Progress Note

## Status
Complete. All nine assigned deliverables exist, pass acceptance tests, and the full GUT suite remains green.

## What Is Done
- **Level 1 Neon Synthwave (`assets/level1/extras/build_b20.py`, seed `1020`):**
  - Imports helpers from `assets/level1/extras/build.py` (`extras_build`) and `assets/level1/_shared/neon_style.py` (`neon_style`) without modifying existing scripts.
  - Rendered `assets/level1/extras/enemy_sower.png` (`80x56`, RGBA 8-bit, facing `+X` like `enemy_sniper`): dark indigo tapered seeder hull with magenta/cyan neon trim, swept dorsal/ventral stabilizer fins, forward cyan canopy visor and needle nose, and a prominent glowing translucent amber seed hopper at the tail (`-X`) packed with six glowing orange/white energy seeds and a rear ejection chute.
  - Rendered `assets/level1/extras/enemy_brood_pod.png` (`96x96`, RGBA 8-bit, facing `+X` like `enemy_sniper`): bulbous ovoid organic-mechanical egg pod with magenta/violet carapace clamps, upper and lower translucent cyan/violet incubator panels framed by mechanical ribs, three miniature swarmling silhouettes with buzzing wing arcs and bright eyes suspended inside, an armored forward hatching prow with optic sensor (`+X`), and rear bio-thruster vents (`-X`).
  - Render setup: Blender 4.5.17 LTS headless (`BLENDER_EEVEE_NEXT`, 4 samples, orthographic side camera, transparent film, FOG_GLOW compositor glare). Total render time: ~24s.
- **Level 2 Hard-Surface Pixel (`assets/level2/build_b20.py`, seed `2020`):**
  - Imports helpers from `assets/level2/build.py` (`level2_build`) and `assets/auditions/hardsurface_pixel/build.py` (`hs`) without modifying existing scripts.
  - Rendered `assets/level2/enemy_sower.png` (`80x56`, RGBA 8-bit, facing `+X`): chunky hard-surface gunmetal/steel tapered seeder with swept red stabilizer fins, forward cyan glass cockpit visor, light-steel nose cone, heavy dark waist collar, and a caged glowing amber/hot-yellow tail seed hopper with rear dispersion nozzle.
  - Rendered `assets/level2/enemy_brood_pod.png` (`96x96`, RGBA 8-bit, facing `+X`): bulbous gunmetal/steel ovoid egg pod with red mechanical carapace clamps, recessed glowing cyan glass incubator panels divided by a central spine rib, three chunky high-contrast miniature swarmlings (`enemy_hot`/`hot`/`light`) visible inside the panels, an armored red hatching prow with glowing optic (`+X`), and rear bio-thruster vents (`-X`).
  - Rendered `assets/level2/b20_contact.png` (`1200x640`, RGBA 8-bit): side-by-side review contact sheet (Left = Level 1 neon synthwave, Right = Level 2 hard-surface pixel) displaying all four B20 sprites (`enemy_sower` on top row, `enemy_brood_pod` on bottom row) at both 3x and 1x scales.
  - Render setup: Blender 4.5.17 LTS headless (`BLENDER_EEVEE_NEXT`, 1 sample, default `pixel_scale = 0.25` matching sibling Level 2 enemies, orthographic side camera, transparent background). Total render time: 9.16s.
- **Acceptance Tests (`tests/assets/test_b20_art.py`):**
  - Implements `B20Art.test_sizes_and_format` / `sizes_and_format` (AC-001) and `B20Art.test_keys_resolve` / `keys_resolve` (AC-002).
  - Verifies both build scripts import their sibling helpers, every owned PNG is 8-bit RGBA with exact dimensions, transparent background and corners, non-empty subject, centred bounding box (within `0.15` of `(0.5, 0.5)`), and both `enemy_sower.png` and `enemy_brood_pod.png` resolve via `data/art/neon_synthwave.tres` and `data/art/hardsurface_pixel.tres`.

## Render Metrics
| Asset | Size | Format | Bytes | Clear | Solid | BBox Center |
|---|---|---|---|---|---|---|
| `assets/level1/extras/enemy_sower.png` | 80x56 | RGBA 8-bit | 8350 | 0.639 | 0.239 | (0.481, 0.491) |
| `assets/level1/extras/enemy_brood_pod.png` | 96x96 | RGBA 8-bit | 15915 | 0.514 | 0.429 | (0.500, 0.495) |
| `assets/level2/enemy_sower.png` | 80x56 | RGBA 8-bit | 1037 | 0.718 | 0.282 | (0.469, 0.491) |
| `assets/level2/enemy_brood_pod.png` | 96x96 | RGBA 8-bit | 2163 | 0.493 | 0.507 | (0.495, 0.495) |
| `assets/level2/b20_contact.png` | 1200x640 | RGBA 8-bit | 59538 | 0.000 | 1.000 | — |

## Test Results
1. `timeout 1500 python3 -m unittest tests.assets.test_b20_art -v`
   - **Result:** PASS (`Ran 2 tests in 0.363s — OK`; both `test_sizes_and_format` and `test_keys_resolve`, plus module-level `sizes_and_format()` and `keys_resolve()` entry points, passed).
2. `timeout 900 tools/run_tests.sh`
   - **Result:** PASS (exit 0; `Scripts: 116`, `Tests: 424`, `Passing Tests: 422`, `Risky/Pending: 2` pre-existing pending tests in `test_mid_boss_stages.gd` and `test_stage_2_b18_hookup.gd`, `Asserts: 10313`, `Time: 64.113s`).
   - Cleaned untracked Godot `*.import` files created during import so only the nine assigned files appear in `git status`.

## What Is Left
Nothing.

## Assumptions
- Level 2 `enemy_sower` (80x56) and `enemy_brood_pod` (96x96) keep the default `pixel_scale = 0.25` (4x chunky pixel grid) used by all other medium/large Level 2 enemies (`enemy_sniper`, `enemy_pulsar`, `enemy_carrier`, `enemy_mine`) for uniform texel density.
- Both enemies face `+X` (right), matching `enemy_sniper` in both art sets.
- `assets/level2/b20_contact.png` uses `1200x640` to fit all four sprites at both 3x and 1x scales without crowding.
