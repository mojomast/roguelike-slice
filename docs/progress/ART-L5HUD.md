# ART-L5HUD progress — Level 5 Hive Forge HUD

## Done

- `assets/level5/ui_hud/` painted in the Hive Forge biomech palette (riveted
  iron, brass trim, honey-amber glow, sickly green accents, organic cable
  shading, honeycomb emboss): `hud_frame.png`, `hud_life_icon.png`,
  `hud_power_bar.png`, `hud_power_slot_lit.png`, `hud_boss_bar_frame.png`,
  `hud_boss_bar_fill.png`, plus `contact_sheet.png` (1600x900, frame composited
  over the level 5 sky/mid background, every piece on labelled plates).
- `assets/level5/ui_hud/build.py`: deterministic pure-numpy painter run through
  Blender's bundled python (no scene render). Fixed seed (`"seed": 7150`), no
  network, `LEVEL5HUD_OUT` redirects output. Full build ~1.5 s. All tuning
  lives in the single `STYLE` block.
- `assets/level5/ui_hud/NOTES.md`: layout contract, rebuild instructions,
  tuning pointers.
- `tests/assets/test_level5_hud.py` with exactly the named tests:
  `test_sizes_match_level1`, `test_frame_play_area_transparent`,
  `test_power_slots_line_up`, `test_build_is_deterministic`.

## Layout approach (assumption)

The ticket demands the same filenames, sizes, transparency layout and
functional regions as level 1 "within a few px". Rather than re-deriving the
geometry and risking drift, `build.py` loads the committed level 1 HUD PNGs as
shape templates: each asset's alpha channel is copied pixel-for-pixel (so the
transparent play area, slot positions and boss-bar tiling match level 1
exactly — stronger than the required tolerance), while every visible colour is
repainted biomech. Template brightness/hue choose the material: bright wires
become brass/amber/bile/molten trim, dim neon panel plates become riveted
iron. Text inset panels stay dark. The level 1 files are only read, never
written; `assets/level3/ui_hud/` does not exist on this base, so no style
reference was available from it.

The emission/panel split threshold (`val >= 0.38`) was tuned after the first
render misclassified the dim violet bloom of the neon panel plates as glowing
trim (large green blobs); after the fix the panels read as riveted iron with
brass/amber trim and small sickly green accents, verified visually on the
contact sheet.

## Test results seen

`timeout 900 python3 -m unittest tests.assets.test_level5_hud -v` — all 4
tests OK in ~4.5 s:

```
test_build_is_deterministic ... ok
test_frame_play_area_transparent ... ok
test_power_slots_line_up ... ok
test_sizes_match_level1 ... ok
Ran 4 tests in 4.469s — OK
```

The determinism test rebuilds twice into temp dirs through Blender and
compares sha256 of every PNG; the builds genuinely run (each ~1.5 s, verified
by timing and by the build's own checksum output). The GUT suite was not run,
per the ticket instructions (art-only ticket; CI runs it).

## Left / open issues

- Nothing blocking. Cosmetic only: at 32x32 the life icon is a small but
  readable biomech ship silhouette; the contact sheet plates overlap slightly
  where the lit slot is scaled up — both are intentional trade-offs, not
  defects.
- The boss fill seam columns are forced identical in the build, so the fill
  tiles horizontally exactly like level 1.
