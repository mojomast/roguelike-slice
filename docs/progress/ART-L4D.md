# ART-L4D progress note

## Done

- Added `assets/level4/track/_build_d/build.py`, a deterministic Blender 4.5/Eevee procedural renderer for the Cel Shock track segments `s07_pop_canyon` and `s08_toon_arena`.
- Rendered all eight owned layer PNGs:
  - `s07_pop_canyon`: pop-art canyon with striped buttes and boulders, star bursts, halftone dot fields, inked cloud/action accents, and a circus-gate transition into the next biome.
  - `s08_toon_arena`: circus boss arena with a striped big top, tent body and entrance, side curtains, spotlights, string lights, bunting, confetti cannons, confetti, and a ring barrier.
- Added `assets/level4/track/_build_d/contact_sheet.png` showing sky/far/mid/near plus a stacked composite for both segments.
- Added `tests/assets/test_level4_track_d.py` with the required `sizes_and_format` and `keys_resolve` acceptance entry points.

## Render notes

- The renderer uses one continuous panorama per STRIP layer and slices it into per-segment chunks, so the shared 192 art px overlap between `s07_pop_canyon` and `s08_toon_arena` is byte-identical.
- The final boss-arena segment uses the wider final-segment sizes from the established track spec: far 2400x1080, mid 2688x1080, near 2976x1080. `s07` uses the normal sizes: far 960x1080, mid 1728x1080, near 2496x1080. Both sky loops are 1920x1080.
- Sky tiles are opaque RGBA and forced to wrap seamlessly. Far/mid/near are transparent RGBA, keep the top row clear, and receive a hue-preserving value cap in the bullet lane for readability.
- The look is flat cel-style geometry rather than a shaded realistic render: saturated hot pink, sunny yellow, cyan and violet fills; heavy ink plates and outlined curves; hand-placed flat shadow shapes; halftone dots made from small deterministic geometry discs.
- Blender was run headless with an orthographic side-view camera, transparent film for STRIP layers, Eevee, and two render samples. No network, addons, external textures, or external images were used.
- PIL is not present in the sandbox Python/Blender Python, so compositing and post-processing use numpy plus Blender image IO. That is within the ticket's Blender-Python PIL/numpy allowance.
- Determinism comes from fixed trigonometric hash seeds in the build script; there are no calls to nondeterministic random APIs.
- Render time observed: about 77 seconds for all skies, three far tiles, four mid tiles, five near tiles, and the contact sheet.

## Test results observed

- `timeout 1500 python3 -m unittest tests.assets.test_level4_track_d -v`
  - 2 tests run, 2 passed, 0 failed (`OK`, about 7.5 s).
- `timeout 900 tools/run_tests.sh`
  - 189 scripts, 730 tests, 730 passing, 16,368 asserts, about 120 s.
  - GUT ended with `All tests passed!`.
  - Godot printed non-fatal shutdown leak/resource warnings after the green summary; these were present in the harness output and did not affect the exit code.

## Workspace cleanup

- The Godot import pass generated untracked `.import` and `.uid` side-effect files across the repo. Those generated artifacts were removed after the successful suite run. None of them are part of this ticket's diff.

## Assumptions

- `s08_toon_arena` is the final/boss segment of the level 4 track, so it follows the same widened final-segment formula used by level 1 and level 3.
- Segment directory names are exactly the contract names and were not renamed.
- Level data integration belongs to the separate LVL-4 ticket; this ticket only verifies that the conventional `res://assets/level4/track/<segment>/<layer>.png` keys resolve.

## Left

- Nothing known for ART-L4D.
