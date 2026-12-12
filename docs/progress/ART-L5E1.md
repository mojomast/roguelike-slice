# ART-L5E1 progress note

## Done

- Added `assets/level5/build_enemies_a.py`, a deterministic procedural Blender
  build for the first three level 5 biomech enemies.
- Rendered these 48x44 RGBA sprites to `assets/level5/` and copied the exact
  same bytes to `assets/level1/extras/`:
  - `enemy_piston_crawler.png` — squat ribbed-bone walker with wet sinew
    underbody, copper/chrome piston legs, steam vents, green eye, and a short
    aimed-burst cannon.
  - `enemy_sinew_whip.png` — thick sine-sweeping red sinew with sparse bone and
    copper bindings, chrome vertebrae, armored head, green eye, and single-shot
    barrel.
  - `enemy_chrome_wasp.png` — narrow-waisted chrome wasp with open framed wings
    (negative space inside both wing loops), copper/patina abdomen bands, green
    eye, spray nozzle, stinger, and a small cyan neon-compatibility glint.
- Rendered `assets/level5/enemies_a_contact.png` at 760x420. It shows all three
  sprites at 3x over broad biomech pipe/panel swatches and at 1x over split
  dark-metal/red-brown swatches. The contact sheet uses a transparent surround;
  only labels, pipes, panels, and sprites are opaque.
- Added `tests/assets/test_level5_enemies_a.py` with the required acceptance
  entry points `sizes_and_format` and `keys_resolve` plus unittest-discoverable
  test methods.

## Render notes

- Blender 4.5.17 LTS, headless, `--factory-startup -noaudio`.
- Eevee Next, 8 render samples, orthographic side camera, transparent film.
- Rendered at 3x supersampling and area-downsampled with premultiplied alpha,
  then given a 1 px dark silhouette outline for readability over busy biomech
  backgrounds.
- Camera margin is 1.28. Final visible-pixel margins are about 4-5 px left/right
  and 8-11 px top/bottom for the enemy sprites, keeping them centred without
  touching the frame.
- Style uses ribbed bone, wet red sinew, chrome, oxidised copper/patina,
  green-amber emission, and restrained cyan accents. Lines are deliberately few
  and thick; the wasp wings are open frames rather than filled noise.
- Geometry is deterministic (`SEED = 5101`, fixed contact-sheet seed). No
  textures, network access, addons, or external assets are used.
- The script imports PNG, geometry, rendering, outline, text, and blitting
  helpers from `assets/level3/build_enemies.py` and imports the shared neon
  palette from `assets/level1/_shared/neon_style.py`; neither existing script
  was edited.

## Test results

- `timeout 1500 python3 -m unittest tests.assets.test_level5_enemies_a -v`
  - 2 tests run, 2 passed (`test_sizes_and_format`, `test_keys_resolve`) in
    15.873 s, including a clean temporary-directory Blender re-render. The test
    checks both the fresh render and every committed PNG.
  - Direct AC entry points `sizes_and_format()` and `keys_resolve()` also pass.
- `timeout 900 tools/run_tests.sh`
  - 194 scripts, 745 tests, 745 passing, 16,799 asserts.
  - Final run time observed: 118.938 s.

## Assumptions and constraints

- The ticket text describes the enemies as facing left in gameplay, while the
  procedural-art instruction and `docs/ASSET_CONTRACT.md` require source art to
  face right (+X) because the game mirrors enemies at runtime. These sprites
  follow the source-art contract: they face +X, so they face left after the
  runtime mirror.
- No level 5 art-set `.tres` or shared asset list was edited because those
  paths are outside this lease. `keys_resolve` therefore verifies the mandated
  byte-identical copies through the existing `neon_synthwave` search folders
  (`res://assets/level1` and `res://assets/level1/extras`).

## Left

Nothing known. No blocking test failures or open implementation issues.
