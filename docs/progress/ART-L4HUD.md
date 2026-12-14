# ART-L4HUD progress: Level 4 Cel Shock HUD

## Done

- Created `assets/level4/ui_hud/build.py`, a deterministic standard-library Python builder using fixed seed constants and `LEVEL4HUD_OUT` redirection.
- Rendered all required HUD PNGs with the same file names and pixel sizes as `assets/level1/ui_hud/`:
  - `hud_frame.png` (1920x1080)
  - `hud_life_icon.png` (32x32)
  - `hud_power_bar.png` (768x64)
  - `hud_power_slot_lit.png` (128x64)
  - `hud_boss_bar_frame.png` (1024x48)
  - `hud_boss_bar_fill.png` (64x32)
- Painted the set in the level 4 Cel Shock language: thick near-black ink contours, flat cyan/magenta/yellow/violet cel fills, paper-white accents and halftone dots. Text-bearing panels remain dark for white game text.
- Kept the frame play area fully transparent in rows 120-960; the builder explicitly clears rows 116-962, matching the level 1 transparent centre. Frame edge registration is within one pixel of the level 1 active-row extremes.
- Matched the six power-slot centres to the level 1 construction measurements (`89.6 + 117.76 * slot` px). The test's measured centres are within 1 px of the level 1 reference.
- Made the boss-fill tile horizontally seamless: left and right edge columns are byte-identical.
- Created `assets/level4/ui_hud/NOTES.md` and a 1600x900 `contact_sheet.png` showing the frame composited over the level 4 parallax background stack, all individual pieces, palette swatches and tile/registration checks.
- Added `tests/assets/test_level4_hud.py` with exactly the ticket-named unittest methods.

## Test results seen

Command run from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_level4_hud -v
```

Result:

```text
test_build_is_deterministic ... ok
test_frame_play_area_transparent ... ok
test_power_slots_line_up ... ok
test_sizes_match_level1 ... ok

Ran 4 tests in 10.164s

OK
```

Per ticket instructions, the GUT suite was not run locally.

## Left / open issues

- None known for this ticket.
- This ticket intentionally did not edit `data/levels/level_4.tres`, `data/ui/`, `data/art/` or `src/`. If a separate wiring ticket is needed to point level 4 at a bespoke HUD layout, that remains outside this lease.

## Assumptions

- The level 1 HUD construction measurements are the authoritative registration reference, per the ticket. The power-bar centres were therefore copied from those measurements rather than re-centered on equal 128 px visual cells.
- The contact sheet may read the committed level 4 background PNGs as review context; the six HUD pieces themselves are generated procedurally and deterministically.
- Crisp pixel edges are intentional and match the existing level 4 procedural toon art better than smooth neon anti-aliasing.
