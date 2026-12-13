# ART-TYP-3: Boss-Fight Typing Phase Word Plates & Lock Slots

## What is done
- Created procedural generator script `assets/ui/typing/plates/build_typing_plates.py` (pure stdlib + numpy, importing `neon_style` from `assets/level1/_shared/neon_style.py`, data-driven `ASSETS` and `STYLE` configuration at top, 2x supersampled SDF rendering).
- Generated all 11 RGBA 8-bit PNG assets plus the 1x/2x contact sheet:
  - `assets/ui/typing/plates/l1_plate.png` (192x56) & `l1_slot.png` (64x64): Level 1 neon glass with cyan and magenta glowing rim (no brown, tan, or rust), 14 px 9-slice margins, empty-centre round neon socket.
  - `assets/ui/typing/plates/l2_plate.png` (192x56) & `l2_slot.png` (64x64): Level 2 riveted steel plate with beveled gunmetal frame and corner rivets, octagonal riveted steel socket with empty centre.
  - `assets/ui/typing/plates/l3_plate.png` (192x56) & `l3_slot.png` (64x64): Level 3 dark crimson flesh with braided organic vein rim and wet specular highlights, matching fleshy crimson socket with empty centre.
  - `assets/ui/typing/plates/l4_plate.png` (192x56) & `l4_slot.png` (64x64): Level 4 flat-colour comic speech-bubble plate with thick black ink outline and bottom-left tail, comic round badge socket with empty centre.
  - `assets/ui/typing/plates/l5_plate.png` (192x56) & `l5_slot.png` (64x64): Level 5 chrome and ivory bone elongated hex plate with green-amber glowing bevel, matching hex socket with empty centre.
  - `assets/ui/typing/plates/plate_cleared.png` (192x56): Shared dimmed, cracked, mostly transparent plate (mean alpha 65.9) with chipped rim notches and jagged fracture lines.
  - `assets/ui/typing/plates/typing_plates_contact.png` (1024x1040): All 11 assets on a dark background at both 1x and 2x scale.
- Created stdlib-only unittest suite `tests/assets/test_typing_plates_art.py` implementing the exact named acceptance tests:
  - `sizes_and_format` (`TypingPlatesArtTest.test_sizes_and_format`)
  - `plates_have_clear_text_area` (`TypingPlatesArtTest.test_plates_have_clear_text_area`)

## Central text-area readability metrics (140x28 region)
- `l1_plate.png`: mean alpha `233.3` (> 200), mean luminance `7.0` (< 90)
- `l2_plate.png`: mean alpha `255.0` (> 200), mean luminance `26.0` (< 90)
- `l3_plate.png`: mean alpha `255.0` (> 200), mean luminance `11.9` (< 90)
- `l4_plate.png`: mean alpha `255.0` (> 200), mean luminance `23.0` (< 90)
- `l5_plate.png`: mean alpha `255.0` (> 200), mean luminance `15.4` (< 90)
- `l1_slot.png`..`l5_slot.png`: centre pixel alpha `0` (empty transparent centre)

## Test results
- `timeout 900 python3 -m unittest tests.assets.test_typing_plates_art -v`:
  - **2 passed, 0 failed** (`test_sizes_and_format`, `test_plates_have_clear_text_area`; both named entry points `sizes_and_format` and `plates_have_clear_text_area` verified).
- `timeout 900 tools/run_tests.sh`:
  - **225 scripts, 864 tests, 863 passing, 1 pending (`test_impulse_semantics_match_cpu`, headless RenderingDevice unavailable), 0 failures, 28769 asserts, exit code 0** (181.994s).

## What is left
- Nothing; all deliverables and acceptance criteria for ART-TYP-3 are complete.

## Assumptions
- `build_typing_plates.py` follows the exact same pure stdlib + numpy pattern as `assets/ui/typing/build_typing_ui.py` (runnable via `/opt/blender/4.5/python/bin/python3.11` or `blender -b --factory-startup -noaudio -P`), since system `python3` has no third-party packages installed while Blender's Python includes `numpy`.
- Luminance in `plates_have_clear_text_area` is computed with standard Rec. 601 weights (`0.299*R + 0.587*G + 0.114*B`); all five plates have luminance <= 26.0, well below the 90 threshold under any luminance formula.
- Untracked `.import` files generated across unrelated asset folders by Godot's first-run import were removed so only the 15 assigned files appear in `git status`.
