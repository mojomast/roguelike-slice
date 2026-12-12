# ART-L4B progress note: Level 4 track, segments 3-4

## Done

- Added `assets/level4/track/_build_b/build.py`, a deterministic procedural Blender
  renderer for the Cel Shock track layers. It imports the shared
  `assets/level1/_shared/neon_style.py` style block, extends it with a level-local
  toon palette, and uses no network, addons, external textures or image inputs.
- Rendered all eight owned PNGs:
  - `s03_comic_city/sky.png`, `far.png`, `mid.png`, `near.png`
  - `s04_candy_chasm/sky.png`, `far.png`, `mid.png`, `near.png`
- Added `assets/level4/track/_build_b/contact_sheet.png` with sky, far, mid, near
  and stacked composites for both segments.
- Added `tests/assets/test_level4_track_b.py` with the acceptance entry points
  `sizes_and_format` and `keys_resolve` plus unittest methods covering the same
  contract.

## Render notes

- Blender 4.5.17 LTS, headless, `BLENDER_EEVEE_NEXT`, 2 samples, transparent film
  for STRIP layers and opaque film for sky LOOP tiles.
- Orthographic side camera using the same 96 art px/world unit scale as the Level 3
  track builders; geometry is flat procedural mesh plates and bevelled curve ink.
- The look is flat-shaded toon/cel: heavy black ink plates and wires, saturated
  violet/cyan/hot-pink/sunny-yellow fills, cel-shadow side planes, halftone dot
  fields, starbursts and bouncy silhouettes.
- `s03_comic_city` contains speech-bubble clouds, a comic skyline with windows,
  antennas, rooftop wires, action starbursts and halftone shading.
- `s04_candy_chasm` contains cotton-candy clouds, jelly cliffs, striped lollipop
  trees, syrup falls and candy transition confetti.
- Each STRIP layer was rendered as one continuous panorama across both segments
  and quantized before slicing. The neighbouring chunks therefore share the required
  192 art px overlap byte-for-byte. Panorama widths were 1728 px (far), 3264 px
  (mid) and 4800 px (near).
- Sky tiles are periodic 1920x1080 renders; their final left and right columns are
  forced to match. Overall sky brightness is close between the two segments.
- Bullet-lane mean value measured from the final PNGs:
  - comic city: sky 0.697, far 0.545, mid 0.547, near 0.554
  - candy chasm: sky 0.689, far 0.566, mid 0.552, near 0.594
- Alpha coverage measured from the final PNGs:
  - comic city: sky opaque; far 62.0% clear / 37.2% solid, mid 44.4% clear /
    54.4% solid, near 56.0% clear / 43.1% solid
  - candy chasm: sky opaque; far 59.3% clear / 40.2% solid, mid 42.5% clear /
    56.8% solid, near 50.7% clear / 48.6% solid

## Test results seen

- `timeout 1500 python3 -m unittest tests.assets.test_level4_track_b -v`
  - pass, 2 tests run (`test_sizes_and_format`, `test_keys_resolve`)
- `timeout 900 tools/run_tests.sh`
  - pass, 180 scripts, 702 tests, 702 passing, 15,879 asserts, 197.948 s
- Direct acceptance aliases `sizes_and_format()` and `keys_resolve()`
  - both pass

## Failures and fixes during iteration

- The first asset-test run failed because both skies and the candy near layer were
  too bright in the bullet lane (sky means about 0.85, candy near about 0.77).
  I darkened the sky gradients while preserving the white cloud shapes and added a
  hue-preserving near-layer value cap. The next run passed.
- The first test implementation could report an `IndexError` after a sky subtest
  failure because failed lanes were not appended to the brightness-continuity list.
  The test now records the lane mean before assertions.

## Left / assumptions

- Nothing is left for ART-L4B.
- Assumption: both assigned segments are regular non-final track chunks, so their
  widths are the standard 960/1728/2496 px sizes without the last-segment extension.
- Godot's import pass generated `.import` files and unrelated `.uid` files during
  the test run; those generated files were removed afterwards. Only the assigned
  ART-L4B files remain changed.
