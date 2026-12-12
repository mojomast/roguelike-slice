# ART-L4E2 progress note

## Done

- Added `assets/level4/build_enemies_b.py`, a new deterministic procedural Blender
  build for the Level 4 toon/cel enemy batch:
  - `enemy_paint_can` — parked paint-can turret with chunky splat muzzle, paint
    drops, cartoon brows/eyes, feet, cyan label and halftone print dots.
  - `enemy_comic_bubble` — unarmed speech-bubble drifter with one continuous
    wobbly inked outline, trailing tail, pop/burst ticks, face, cyan cel shade
    and violet halftone dots.
  - `enemy_balloon_bomber` — slow hot-pink balloon bomber with fins, saturated
    envelope panels, gondola, slung bomb, spark, eye and halftone dots.
- Rendered all three sprites at exactly 48x44 to `assets/level4/` and copied the
  byte-identical PNGs to `assets/level1/extras/` so the neon fallback skin can
  resolve the same keys.
- Added `assets/level4/enemies_b_contact.png` showing all three sprites at 1x
  and 3x on dark toon panels.
- Added `tests/assets/test_level4_enemies_b.py` with the required
  `sizes_and_format` and `keys_resolve` entry points plus unittest methods.

## Render notes

- Blender 4.5.17 LTS, headless, factory startup, Eevee Next.
- Orthographic side-view camera, transparent film, 8 Eevee samples.
- Rendered at 4x supersample (192x176) and downsampled with premultiplied alpha
  to 48x44 RGBA PNGs.
- No external textures, addons, network access or image assets. Geometry,
  outlines, cel materials and halftone dots are procedural.
- The build imports the approved toon/cel helpers from
  `assets/auditions/toon_cel/build.py` and PNG/compositing helpers from
  `assets/level3/build_enemies.py`; neither existing script was edited.
- Deterministic fixed-seed trigonometric shapes; no runtime randomness.
- Orientation assumption: the ticket text mentions left-facing enemies, but the
  explicit render instruction and the project sprite convention both say source
  art faces right. These PNGs therefore face right; gameplay can use the
  established `flip_h` path for left-moving enemies.

## Test results seen

- `timeout 1500 python3 -m unittest tests.assets.test_level4_enemies_b -v`
  - 2 tests run, 2 passed (`test_keys_resolve`, `test_sizes_and_format`), OK in
    17.762 s. The test re-rendered all sprites into a temporary directory and
    validated exact dimensions, RGBA 8-bit format, transparent backgrounds,
    non-empty centred subjects, identical level4/extras copies, contact sheet,
    and neon fallback key resolution.
- `timeout 900 tools/run_tests.sh`
  - GUT summary: 194 scripts, 745 tests, 745 passing, 16799 asserts, 178.607 s.
  - All tests passed.
- `python3 -m py_compile assets/level4/build_enemies_b.py` passed.
- Byte comparisons passed for all three `assets/level4/` PNGs against their
  `assets/level1/extras/` copies.

## Left / open issues

- Nothing left for ART-L4E2.
- No known open issues.
