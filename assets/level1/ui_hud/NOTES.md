# Level 1 ui_hud notes

- `hud_frame.png`: 1920x1080 transparent-centre screen overlay with neon corner brackets, a score strip, power slots and life-strip inset panels.
- `hud_power_bar.png`: six empty Gradius-style power meter slots; `hud_power_slot_lit.png` is the matching highlighted slot.
- `hud_life_icon.png`: tiny right-facing hero-ship silhouette for spare lives.
- `hud_boss_bar_frame.png`: long segmented boss-health frame; `hud_boss_bar_fill.png` is the horizontally tileable magenta/orange fill segment.
- Sizes and file names come only from `level1_assets.py`; do not hard-code them when editing.
- Tune palette, line radii, panel opacity, glow strengths and contact-sheet scale in the single `STYLE` block in `build.py`.
- Rebuild from the repository root with `blender -b -P assets/level1/ui_hud/build.py`; `LEVEL1_OUT` redirects output.
- Full rebuild time on this machine: about 22 seconds with Eevee at 4 samples.
