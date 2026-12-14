# Level 2 ui_hud notes

- `hud_frame.png`: 1920x1080 transparent-centre Iron Lattice overlay in riveted blue-grey steel, with corner brackets, a score strip, power-meter inset, life-strip inset, warning stripes and amber/red status lights.
- `hud_power_bar.png`: 768x64 six empty Gradius-style power meter slots; `hud_power_slot_lit.png` is the matching 128x64 lit amber/red slot.
- `hud_life_icon.png`: 32x32 right-facing chunky ship silhouette for spare lives.
- `hud_boss_bar_frame.png`: 1024x48 segmented boss-health frame; `hud_boss_bar_fill.png` is the 64x32 horizontally tileable reactor fill.
- `contact_sheet.png`: 1600x900 specimen sheet over a procedural Iron Lattice backdrop.
- Everything is generated procedurally in `build.py` with Blender primitives, Eevee, an orthographic side camera, one sample, transparent film and nearest-neighbour pixel upscaling (4x, or 2x for the tiny life icon). Palette, alpha, rivet size, slot count and segment count are constants in the `HUD` table.
- Rebuild from the repository root with `blender -b -P assets/level2/ui_hud/build.py`; `LEVEL2_UI_HUD_OUT` redirects output. No network, addons or external textures are used.
- Full rebuild time on this machine: about 23 seconds with Eevee at 1 sample.
