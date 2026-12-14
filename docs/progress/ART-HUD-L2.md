# ART-HUD-L2: Level 2 Iron Lattice HUD art set

## Done

- Created `assets/level2/ui_hud/build.py`, a deterministic headless Blender
  generator using the level 2 hard-surface pipeline: procedural primitives,
  Eevee at 1 sample, orthographic side cameras, transparent film and crisp
  nearest-neighbour pixel upscaling. No network, addons or external textures.
- Rendered the complete file-for-file level 1 HUD mirror at the required sizes:
  - `hud_frame.png` 1920x1080: transparent playfield centre, layered corner
    brackets, riveted steel header/footer, score strip, power-meter inset,
    life-strip inset, hazard stripes and amber/red status lights.
  - `hud_power_bar.png` 768x64: six empty armoured power-meter slots.
  - `hud_power_slot_lit.png` 128x64: lit red/amber power slot.
  - `hud_life_icon.png` 32x32: small right-facing ship silhouette.
  - `hud_boss_bar_frame.png` 1024x48: segmented steel boss-health frame with
    end jaws, rivets and warning lamps.
  - `hud_boss_bar_fill.png` 64x32: hot amber/red fill; the right edge is copied
    from the left edge after rendering as a deterministic tiling guarantee.
  - `contact_sheet.png` 1600x900 over a procedural Iron Lattice backdrop.
- Created `assets/level2/ui_hud/NOTES.md` with usage and tuning notes.
- Created `tests/assets/test_level2_ui_hud.py` with the required
  `test_sizes_and_format` unittest method and the module-level
  `sizes_and_format()` acceptance alias. It checks exact dimensions, 8-bit
  non-interlaced RGBA PNGs, a fully transparent HUD-frame centre, non-empty
  subjects, support files and the boss-fill edge seam.
- Did not create or edit `data/ui/*.tres`, level data, art-set data, or any
  files outside the assigned lease.

## Test results

- Final Blender rebuild:
  `timeout 280 blender -b -P assets/level2/ui_hud/build.py`
  - completed successfully in 22.6 seconds.
- Focused asset test:
  `timeout 1500 python3 -m unittest tests.assets.test_level2_ui_hud -v`
  - 1/1 test passed (`test_sizes_and_format`).
- AC alias check: importing `tests.assets.test_level2_ui_hud` and calling
  `sizes_and_format()` passed.
- Additional manual pixel audit: the central 50% x 60% rectangle of
  `hud_frame.png` has zero non-transparent pixels; the exact centre pixel is
  alpha 0. `hud_boss_bar_fill.png` left/right RGBA columns are identical
  (mean difference 0).
- Whole GUT suite: `timeout 900 tools/run_tests.sh`
  - exit code 0: 343 scripts, 1478 tests, 1475 passing, 0 failing,
    3 pending/risky (`RenderingDevice` is unavailable headless), 76883 asserts,
    684.883 s.
  - Godot printed its usual exit-time ObjectDB/resource-leak warnings; no
    test failed.
- The import pass generated untracked `.png.import` and `.uid` side files.
  They were removed after the suite, including the `.import` files Godot made
  for this new HUD folder; only the assigned deliverables remain untracked.

## Assumptions / notes

- Pillow is not installed in the offline sandbox Python or Blender Python.
  The test prefers PIL when present, as requested, and otherwise decodes the
  same non-interlaced RGBA PNG bytes through the repository's existing stdlib
  PNG reader. No dependency was installed.
- The tiny life icon uses the same Blender mesh/Eevee/ortho pipeline at 2x
  pixel blocks rather than 4x blocks; at 4x its nose taper was not readable.
  All other sprites use the level's 4x hard-surface pixel pipeline.
- Semi-opaque means gameplay-visible alpha rather than opaque black panels:
  the frame leaves the centre fully transparent and its main plates retain
  partial alpha while overlapping steel rails, rivets and lamps keep strong
  silhouettes.

## Left

- Nothing outstanding for this ticket. MR.INDIA still owns the future
  `HudLayoutDef` wiring, which is intentionally outside this lease.
