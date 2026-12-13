# ART-AMB-L3 Progress Note

## What is done

Created the Level 3 "Vein Choir" ambient foreground particle set in `assets/level3/ambient/` with a deterministic headless Blender builder:

- `ambient_a_strip.png`: 256x32 RGBA 8-bit strip, eight 32x32 frames of small dim blood-cell motes. The mote drifts by only a pixel or two, squashes subtly, and carries a tiny orbiting wet glint.
- `ambient_b_strip.png`: 256x32 RGBA 8-bit strip, eight 32x32 frames of medium irregular tissue flecks. The fleck rotates once over the loop, with darker flesh underneath, pale sinew strokes and a gentle warm flicker.
- `ambient_c_strip.png`: 256x32 RGBA 8-bit strip, eight 32x32 frames of a larger spore-like blood-cell accent. Layered translucent crimson discs form a soft halo while a bile-amber nucleus orbits inside the pulsing cell.
- `contact_sheet.png`: exactly 1600x900 RGBA, showing all three strips at 1x and 4x nearest-neighbour over a dark panel and a mid-grey panel.
- `build.py`: procedural Blender-only generator. It uses Eevee, an orthographic camera, transparent film, 2 samples, deterministic trigonometric animation, no textures, no addons and no network. Strips render at 4x and are area-downsampled with Blender's bundled numpy; the contact sheet is composited in numpy.
- `NOTES.md`: short art and rebuild notes.
- `tests/assets/test_level3_ambient.py`: unittest coverage for exact sizes, RGBA 8-bit non-interlaced PNG format, transparent corners/backgrounds, visible solid centred subjects in every frame, edge margins, frame-to-frame differences, first/last loop similarity, exact contact-sheet size and dark/mid-grey panels.

All motion is periodic by construction (`2*pi*frame/8`), so frame 7 flows into frame 0. The flat graphic shapes, maroon/crimson flesh colours, wet rose highlights, pale sinew and bile-amber accents were matched to the existing Level 3 track and boss backdrop PNGs.

## Test results observed

| Command | Result |
|---|---|
| `blender -b -P assets/level3/ambient/build.py` | PASS, exit code 0; repeated rebuild produced byte-identical PNG hashes |
| `timeout 1500 python3 -m unittest tests.assets.test_level3_ambient -v` | PASS: 2 tests ran, 0 failures/errors, about 0.66 s |
| direct `sizes_and_format()` alias invocation | PASS |
| `timeout 900 tools/run_tests.sh` | PASS, exit code 0: 370 scripts, 1589 tests, 1586 passing, 3 pending because RenderingDevice is unavailable headless, 85,075 asserts, 668.921 s |

Blender rebuild time observed: about 8-10 seconds for all three strips plus the contact sheet after Blender startup (first cold render in the sandbox took about 22.7 seconds).

## What is left

None for this ticket. Data and scene wiring are intentionally untouched and left for the later wiring ticket.

## Assumptions and cleanup

- The ticket text mentioned PIL, but neither system Python nor Blender's bundled Python has Pillow installed and network access is forbidden. The test therefore follows the repository's existing asset-test convention and uses the stdlib PNG decoder in `tests.assets.audition_check`; it still validates the same PNG facts.
- The exact strip filenames requested by the ticket do not include a numeric `_strip<N>` suffix, so no gameplay wiring or art-set assumptions were inferred from them.
- Godot's import pass generated unrelated untracked `.import` and `.uid` files while the suite ran. Those generated files were removed afterward; no `.import` files are part of this ticket's changes.
