# ART-L3HUD progress: Crimson Vein HUD

## Done

- Added `assets/level3/ui_hud/build.py`, a deterministic procedural build for the
  complete level 3 HUD set. It uses fixed-seed/trigonometric detail, no network,
  no external textures and no Blender scene assets; system Python re-enters
  headless Blender Python only for bundled numpy.
- Rendered all required PNG deliverables:
  - `hud_frame.png` (1920x1080)
  - `hud_life_icon.png` (32x32)
  - `hud_power_bar.png` (768x64)
  - `hud_power_slot_lit.png` (128x64)
  - `hud_boss_bar_frame.png` (1024x48)
  - `hud_boss_bar_fill.png` (64x32)
  - `contact_sheet.png` (1600x900)
- Added `assets/level3/ui_hud/NOTES.md` with sizes, layout compatibility,
  palette, transparency and rebuild notes.
- Added `tests/assets/test_level3_hud.py` with exactly the ticketed test names.
- The level 1 PNGs are used only as layout references. Their alpha support is
  preserved exactly, while the RGB artwork is repainted in the Crimson Vein
  palette. Reference brightness is used only to distinguish opaque inset fill
  from emissive structural strokes, not copied as colour. This keeps the play area transparent, the text inset panels dark,
  the six power slots aligned and the boss fill horizontally tileable.
- The contact sheet composites the frame over the level 3 parallax background
  and shows each isolated HUD piece.

## Test results observed

Command run from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_level3_hud -v
```

Result: **OK**, 4 tests passed in 9.337 s:

- `test_build_is_deterministic` ... ok
- `test_frame_play_area_transparent` ... ok
- `test_power_slots_line_up` ... ok
- `test_sizes_match_level1` ... ok

Per the ticket instructions, the GUT suite was not run; GitHub CI runs it on the
PR.

## Left / open work

- Nothing left inside this art-only ticket.
- No data, source or HUD-layout wiring was changed. If level 3 does not already
  prefer these keys through recursive `assets/level3` resolution, that belongs
  to a separate data ticket.

## Assumptions

- Preserving the level 1 alpha support exactly is the safest interpretation of
  "same transparent mask as level 1 within a few px" and "slot positions must
  line up with level 1's exactly". Only the level 1 alpha/layout information is
  reused; the visible pixels are newly painted procedural blood/flesh art.
- `LEVEL3HUD_OUT` is the output redirect variable named by the ticket.
- A static PNG cannot literally animate, so the "pulsing-red" lit slot is
  represented by concentric hot-crimson/wet-pink pulse rings.
