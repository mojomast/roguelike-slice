# ART-L5E5 Progress Note — Level 5 Biomechanical Enemies (Batch E)

## Status: Done

## Deliverables Created
- `assets/level5/build_enemies_e.py` — procedural headless Blender build script (imports shared PNG I/O, downsampling, dark outline, camera framing, geometry, and contact-sheet helpers read-only from `assets/level3/build_enemies.py`).
- `assets/level5/enemy_marrow_pump.png` & `assets/level1/extras/enemy_marrow_pump.png` (48x44 RGBA 8-bit, byte-identical).
- `assets/level5/enemy_slag_spitter.png` & `assets/level1/extras/enemy_slag_spitter.png` (48x44 RGBA 8-bit, byte-identical).
- `assets/level5/enemy_synapse_node.png` & `assets/level1/extras/enemy_synapse_node.png` (48x44 RGBA 8-bit, byte-identical).
- `assets/level5/enemies_e_contact.png` (920x420 RGBA 8-bit contact sheet showing all three sprites at 1x and 3x over dark and biomech swatches).
- `tests/assets/test_level5_enemies_e.py` — unittest suite with `sizes_and_format` (AC-001) and `keys_resolve` (AC-002).
- `docs/progress/ART-L5E5.md` — this progress note.

## Render Notes
- **Toolchain**: Blender 4.5.17 LTS headless (`blender -b --factory-startup -noaudio -P assets/level5/build_enemies_e.py`), `BLENDER_EEVEE_NEXT`, 8 TAA samples, 2x premultiplied supersample downsample, ortho camera (`margin = 1.14`), transparent film, deterministic `SEED = 5305`.
- **Palette & Style**: Biomechanical world — ribbed ivory bone, deep wet sinew, bright chrome pistons/gunmetal, oxidised verdigris/bronze copper, and vivid green-amber glow, framed with a crisp 1px dark outline `(10, 14, 13, 255)` for clear readability against busy biomech backgrounds while sitting cleanly alongside the neon protagonist.
- **Readability & Silhouette Notes**:
  - `enemy_marrow_pump` (48x44): Hydraulic biomech heart-pump (`clear=0.52`, `solid=0.40`, center `0.490, 0.489`) with vertical twin chrome pistons, ribbed bone cradle, recessed glowing green-amber marrow core, rear `-X` steam intake flange, and 5 radial pulse-ring emitter ports led by a heavy forward `+X` pulse barrel.
  - `enemy_slag_spitter` (48x44): Low-slung armored crawler (`clear=0.57`, `solid=0.34`, center `0.490, 0.477`) with segmented patina/bone/copper carapace, bulging glowing dorsal slag sac caged by bone ribs, 3 thick articulated chrome piston-legs, upturned 3-barrel arcing mortar snout facing `+X`, and rear `-X` steam exhaust stack.
  - `enemy_synapse_node` (48x44): Floating neural relay (`clear=0.61`, `solid=0.27`, center `0.490, 0.489`) with an open oxidised-copper & bone gyroscopic halo ring framing a glowing green-hot core, 4 chrome dipole antennae with glowing tips, rear `-X` nerve stabilizer tendril, and a sleek extended `+X` chrome sniper rail-lance.

## Test Results
- `timeout 1500 python3 -m unittest tests.assets.test_level5_enemies_e -v`
  - **Passed**: 2/2 tests (`test_keys_resolve`, `test_sizes_and_format`) in 15.750s (renders fresh PNGs into a temp dir via Blender, checks exact 48x44 dimensions, RGBA 8-bit format, transparent background & corners, non-empty centered subject, byte-identity between `assets/level5/` and `assets/level1/extras/`, and key resolution).
- `timeout 900 tools/run_tests.sh`
  - **Passed**: 214 scripts, 810 total tests (809 passed, 1 pending: `test_impulse_semantics_match_cpu` due to headless RenderingDevice unavailability), 18875 asserts in 169.559s (exit 0).

## What Is Left
- Nothing remaining for `ART-L5E5`.

## Assumptions
- All three sprites use exact pixel dimensions `48x44` ("about 48x44").
- Sprites are rendered in side view facing `+X` (right), matching `assets/level1/extras/enemy_sniper.png` and existing Level 3/5 enemy sprites so `SkinnedSprite` `flip_h` faces them left in-game.
- Untracked Godot `.import` and `.uid` files generated during headless `tools/run_tests.sh` import outside this ticket's lease were cleaned up so only the 10 assigned files appear in the working tree diff.
