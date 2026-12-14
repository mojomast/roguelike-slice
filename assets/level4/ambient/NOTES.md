# Level 4 ambient notes

- `ambient_a_strip.png`: eight 32x32 frames of a small cyan/lavender ink mote. It breathes and drifts subtly for slow background or foreground specks.
- `ambient_b_strip.png`: eight frames of a magenta confetti scrap with a yellow stripe, cyan fold, dark ink outline and a gentle rocking/flicker motion.
- `ambient_c_strip.png`: eight frames of a larger bouncy halftone accent dot with a soft cyan/violet glow, cream highlight and orbiting yellow speck.
- All strips are 256x32 RGBA PNGs with transparent backgrounds. Motion is driven by periodic sine/cosine terms, so frame 7 loops back into frame 0.
- The shapes are flat cel fills, thick near-black ink outlines, halftone dots and saturated cyan/magenta/yellow/violet colours matching the existing Level 4 track, boss backdrop and VFX art.
- `contact_sheet.png` is 1600x900 and places the complete 1x strip and the complete 4x nearest-neighbour strip across both dark and mid-grey panels for readability checks.
- Rebuild from the repository root with `blender -b -P assets/level4/ambient/build.py`; set `LEVEL4_AMBIENT_OUT` to redirect output. The builder uses Blender Eevee, an orthographic camera, two samples, transparent film and deterministic procedural geometry; no external textures, addons or network access.
- Full rebuild time on this machine: about 28 seconds (the first strip includes Eevee shader compilation; later strips take about 2-3 seconds each).
