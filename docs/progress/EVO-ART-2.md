# EVO-ART-2 Progress Note

## What is done

- Created `assets/rearview/neon_reef/build.py`, a deterministic headless Blender 4.5 generator using the level 1 neon synthwave palette from `assets/level1/_shared/neon_style.py`. It uses procedural geometry, emission materials, numpy compositing, no network, no external textures and no new addons or dependencies.
- Rendered the complete rear-camera Neon Reef art set:
  - `tunnel_ring_a.png` and `tunnel_ring_b.png`: 1024x1024 RGBA head-on tunnel ribs with transparent centres and corners, one round/current-like variant and one octagonal/gate-like variant.
  - `tunnel_far.png`: opaque 1920x1080 vanishing-point vista down the luminous tunnel.
  - `obstacle_pylon.png` and `obstacle_gate.png`: 512x512 RGBA depth-readable hazards with strong neon outlines; the gate keeps its central flight opening transparent.
  - `route_sign_left.png` and `route_sign_right.png`: 512x256 RGBA fork signs using arrows, chevrons and abstract glyphs only, with no translatable text.
  - `tunnel_segment.glb`: glTF 2.0 binary, about 40 KB, low-poly repeatable 4-unit tunnel segment. Its exported materials use black base colour plus emissive factors/strengths, so the visible surface is emission-only and suitable for the Compatibility renderer.
  - `contact_sheet.png`: 1600x900 sheet with the rings, vista, obstacles, signs, a GLB segment preview and a mock composite of six alternating rings stacked in perspective.
- Wrote `assets/rearview/neon_reef/NOTES.md` documenting the asset list, scale, intended 4-unit depth spacing, six-ring stack, GLB tiling assumptions, tuning locations and rebuild/test commands.
- Wrote `tests/assets/test_rearview_neon_reef.py` with exactly the two required test methods. The test is stdlib-only, normally rebuilds through Blender into a temporary directory, and honours `REARVIEW_SKIP_RENDER=1` to check the committed files directly.
- Did not edit gameplay code, data, levels, music, existing tests, existing art folders or any file outside the ticket lease. No `.gd` files were created, so there are no new `.uid` files. Nothing was committed.

## Test results observed

- `timeout 900 python3 -m unittest tests.assets.test_rearview_neon_reef -v` — **passed**:
  - `test_sprites_exist_with_expected_sizes_and_alpha` — ok
  - `test_tunnel_segment_glb_is_valid_and_small` — ok
  - 2 tests run in 49.360 seconds on the final verification pass, final result `OK`, exit code 0.
- Final art regeneration with `blender -b --factory-startup -noaudio -P assets/rearview/neon_reef/build.py` completed successfully after the last script cleanup, exit code 0, with no Python traceback or Blender RNA warnings in the final log.
- Manual inspection of the committed PNGs showed the ring centres and gate opening have zero alpha, the vista and contact sheet are fully opaque, and the GLB header is `glTF` version 2 with declared length matching its file size.

## What is left

- Nothing for this art-only ticket. Gameplay wiring, rear-camera placement, depth scaling, collision use and any asset-contract/key-map integration belong to later gameplay tickets.

## Assumptions

- The billboard ring source radius is 3.48 world units, with rings intended to repeat every 4 world units; this is documented in `NOTES.md` rather than wired into data.
- `tunnel_segment.glb` represents the ring at its near end plus rails running forward. Copies placed every 4 units supply the next rib without duplicate z-fighting ring geometry.
- The GLB preview embedded in the contact sheet is a temporary render produced during the build and deleted after compositing; it is not an extra deliverable.
- The generic instruction mentioning `GutTest` does not apply here because the ticket explicitly requires a Python stdlib unittest; the test therefore extends `unittest.TestCase`, matching neighbouring Python asset tests.
