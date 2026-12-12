# ART-SHB Progress Note

## What Is Done
- Created procedural Blender 4.5 build script `assets/level1/extras/build_b14.py` (importing helpers from `assets/level1/extras/build.py` and `assets/level1/_shared/neon_style.py` without modifying them) and rendered:
  - `assets/level1/extras/enemy_shieldbearer.png` (`96x64`, RGBA 8-bit, transparent background, facing `+X` to match `enemy_sniper`)
  - `assets/level1/extras/pickup_medal.png` (`32x32`, RGBA 8-bit, transparent background)
- Created procedural Blender 4.5 build script `assets/level2/build_b14.py` (importing helpers from `assets/level2/build.py` and `assets/auditions/hardsurface_pixel/build.py` without modifying them) and rendered:
  - `assets/level2/enemy_shieldbearer.png` (`96x64`, RGBA 8-bit, transparent background, facing `+X` to match `enemy_sniper`)
  - `assets/level2/pickup_medal.png` (`32x32`, RGBA 8-bit, transparent background)
  - `assets/level2/b14_contact.png` (`960x560`, RGBA 8-bit review sheet showing all four sprites at zoomed and 1x native scales)
- Created acceptance test suite `tests/assets/test_b14_art.py` implementing `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).

## Render Notes
- **Environment**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P ...`), Eevee Next, orthographic side camera (`+X` forward, `-X` rear), deterministic geometry with fixed seeds (`SEED = 1014` for Level 1, `SEED = 2014` for Level 2), no addons, no network, no external textures.
- **Facing convention**: Both `enemy_shieldbearer` sprites face right (`+X`), matching `enemy_sniper` and `enemy_splitter` in both folders: the stubby armored gunship chassis and dual rear thrusters sit on the left (`-X` to center), forward projector arms clamp the top and bottom tips of a large curved cyan energy shield arcing across the front (`+X`).
- **Level 1 (`neon_synthwave`)**:
  - `enemy_shieldbearer`: dark indigo hull with magenta rim outline, violet structural ribs and projector arms, orange cockpit visor/cannons/thrusters, translucent glowing cyan energy shield field with bright cyan outer arc, radial energy ribs, and white-hot leading edge. BBox `(5,5)-(89,58)`, center `(0.490, 0.492)`, clear `0.503`, solid `0.127`.
  - `pickup_medal`: warm dark amber-gold recessed coin disc, bright gold raised outer rim and inner bezel, upper-left specular gleam arc, and a bold centered 5-pointed star. Emission strengths and glare mix (`-0.78`) were tuned so the gold hue stays rich and the star stays crisp at `32x32`. BBox `(2,2)-(28,29)`, center `(0.469, 0.484)`, clear `0.383`, solid `0.451`.
- **Level 2 (`hardsurface_pixel`)**:
  - `enemy_shieldbearer`: chunky beveled gunmetal/steel stubby hull with red enemy armor shoulders, steel emitter arms, enemy-hot cockpit slit, warm accent rear thrusters, and a bold curved cyan energy barrier with bright leading crest (`pixel_scale = 0.25`, 24x16 upscaled 4x to `96x64`). BBox `(8,4)-(87,59)`, center `(0.495, 0.492)`, clear `0.500`, solid `0.500`.
  - `pickup_medal`: dark bronze-gold outline disc, metallic gold raised rim, recessed amber-gold face, upper-left shine glint, and raised 5-pointed bright gold star. Rendered at `pixel_scale = 0.5` (16x16 upscaled 2x to `32x32`) so the 5-pointed star and circular rim remain clearly readable at small size while keeping crisp pixel-art blocks. BBox `(2,2)-(29,29)`, center `(0.484, 0.484)`, clear `0.359`, solid `0.641`.
- **Contact sheet (`assets/level2/b14_contact.png`)**: `960x560` dark two-column review panel (Left: Level 1 neon with cyan header bar; Right: Level 2 pixel with red header bar), showing `enemy_shieldbearer` at 3x and 1x on top and `pickup_medal` at 4x and 1x below.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_b14_art -v`: **2/2 passed** (`test_sizes_and_format`, `test_keys_resolve`) in `0.277s`.
- `timeout 900 tools/run_tests.sh`: **97 scripts, 367/367 tests passed, 8189 asserts** in `78.334s`.
- Cleaned untracked Godot `*.import` files generated during headless import so only the 9 assigned files are modified/added.

## What Is Left
- Nothing; all deliverables and acceptance criteria are complete and verified.

## Assumptions
- Both `data/art/neon_synthwave.tres` (`res://assets/level1/extras`) and `data/art/hardsurface_pixel.tres` (`res://assets/level2`) already list these folders in `search_dirs`, so no edits to `data/art/*.tres` or shared asset lists were needed.
- Custom gold and shield energy materials are scoped locally inside each `build_b14.py` script so shared palettes and existing build scripts remain untouched.
