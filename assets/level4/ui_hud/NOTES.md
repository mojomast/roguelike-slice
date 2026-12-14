# Level 4 ui_hud notes: Cel Shock

- `hud_frame.png`: 1920x1080 transparent-centre screen overlay. Thick black comic-panel ink shapes sit only in the top and bottom screen-edge bands; rows 116-962 are fully transparent, matching the level 1 play-area mask within one pixel at the tapered corner ticks. Score/sector, lives and power inset regions remain dark enough for white game text.
- `hud_power_bar.png`: 768x64 six-slot Gradius power meter. Slot centres use the same registration measurements as level 1 (`89.6 + 117.76 * slot` px), with slanted comic panels, black ink contours, cyan/yellow edges and magenta ticks.
- `hud_power_slot_lit.png`: 128x64 highlighted cell. Flat yellow/magenta cel fill, black ink outline, paper flash and halftone dots; transparent corners match the level 1 cell footprint.
- `hud_life_icon.png`: 32x32 right-facing cartoon ship spare-life icon with a black ink outline, paper-white hull, cyan nose and magenta cockpit.
- `hud_boss_bar_frame.png`: 1024x48 comic boss-health frame. The dark fill track is aligned to the layout's normalized `boss_fill_area` (x 0.07-0.96, y 0.31-0.71), with angled ink caps and segment ticks.
- `hud_boss_bar_fill.png`: 64x32 horizontally tileable fill segment. Constant edge bands make the left and right edge columns byte-identical; interior slash accents never touch the edges.
- Palette follows the level 4 Cel Shock backgrounds and enemies: saturated cyan, magenta, violet and yellow, paper white/cream, and near-black ink. No neon bloom or gradient glow is used; the marks are flat cel shapes plus halftone dots.
- Sizes, output names, slot registration, palette, halftone spacing and the transparent play rows are constants near the top of `build.py`. The script uses fixed integer seed material only; there is no network, wall-clock or external image dependency for the HUD pieces. The contact sheet additionally reads the committed level 4 background PNGs as review background art.
- Rebuild from the repository root with `python3 assets/level4/ui_hud/build.py`; `LEVEL4HUD_OUT` redirects output for reproducibility checks. PNG writing is deterministic (no timestamps or platform-dependent metadata).
- `contact_sheet.png` is 1600x900. It shows the frame composited over the level 4 parallax background stack, every individual HUD piece, palette swatches, native-scale power slots and a repeated boss-fill tile check.
