# ART-AMB-L1 Progress Note

## What is done

- Created `assets/level1/ambient/build.py`, a deterministic headless Blender 4.5 procedural generator. It configures the required low-sample Eevee, orthographic-camera, transparent-film context and rasterises the particle vector shapes with Blender's bundled numpy; it uses no network, addons or external textures.
- Generated the three looping 8-bit RGBA strips, each exactly 256x32 (eight 32x32 frames), transparent and centred in every frame:
  - `ambient_a_strip.png`: small cyan plankton-mote cluster with faint cyan/magenta satellite specks and subtle drift.
  - `ambient_b_strip.png`: medium magenta/violet fleck with cyan tip sparks, gentle oscillating spin and flicker.
  - `ambient_c_strip.png`: rarer larger cyan light-ring with magenta arc accents, violet-white core and soft glow.
- Generated `contact_sheet.png` exactly 1600x900. Every strip is shown complete at 1x and complete at 4x nearest-neighbour, once on a dark panel and once on a mid-grey panel.
- Wrote `assets/level1/ambient/NOTES.md` with asset descriptions, palette/style notes and rebuild instructions.
- Wrote `tests/assets/test_level1_ambient.py`. `test_sizes_and_format` checks exact PNG dimensions, non-interlaced RGBA 8-bit format, transparent per-frame corners, non-empty centred subjects in all eight frames, pairwise frame differences, first/last-frame loop similarity and the exact contact-sheet size. The module-level `sizes_and_format()` AC alias was also verified.
- Did not edit data, scenes, shared art contracts or any existing test. Gameplay wiring is intentionally left for the later wiring ticket.
- Removed the untracked Godot `.import` files and unrelated generated `.uid` files produced by the import pass, so the remaining untracked files are only this ticket's deliverables.

## Test results

- Final art rebuild: `blender -b --factory-startup -noaudio -P assets/level1/ambient/build.py` — **passed**, 0.87 seconds on this machine. Re-running the build reproduced byte-identical PNG hashes (**deterministic: true**). The first cold run was slower because it coincided with the full Godot test import; the script itself is sub-second warm.
- `timeout 1500 python3 -m unittest tests.assets.test_level1_ambient -v` — **passed**, 1/1 test (`test_sizes_and_format`) in 0.541 seconds.
- `timeout 900 tools/run_tests.sh` — **passed with exit code 0**:
  - Scripts: 370
  - Tests: 1589
  - Passing tests: 1586
  - Risky/pending: 3 (`tests/gpu_fx/test_neon_storm.gd`, pending because headless RenderingDevice is unavailable)
  - Asserts: 85075
  - GUT time: 687.673 seconds

## What is left

- None for this art ticket. The strips are not referenced by data or scenes, per the ticket; a later wiring ticket can choose how to spawn and layer them.

## Assumptions

- The host `python3` does not ship Pillow, and no new dependency may be installed. The test therefore uses PIL when it is importable and falls back to the repository's existing stdlib PNG decoder otherwise; the assertions are identical either way.
- The animations use sinusoidal/cyclic-ease motion rather than rotating through a full turn. This keeps frame 7 close to frame 0 while preserving visible frame-to-frame motion, which is the seamless-loop requirement for these ambient particles.
