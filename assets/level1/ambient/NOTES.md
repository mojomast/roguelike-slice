# Level 1 ambient notes

- `ambient_a_strip.png`: eight 32x32 frames of a small cyan plankton-mote cluster with two faint satellite specks; slow, subtle drift for dense foreground/background scatter.
- `ambient_b_strip.png`: eight frames of a medium magenta/violet fleck with cyan tip sparks and a gentle oscillating spin/flicker.
- `ambient_c_strip.png`: eight frames of the rarer larger light-ring accent: cyan ring, magenta arc segments, violet-white core and soft glow.
- All strips are exactly 256x32, 8-bit RGBA, transparent, deterministic and loop as sinusoidal one-cycle animations (frame 7 flows back toward frame 0).
- Art direction follows the shared level 1 neon synthwave palette (`cyan`, `magenta`, `violet`, `white` over deep blue-purple) and the crisp vector/painted look of the existing backgrounds.
- `contact_sheet.png` is exactly 1600x900. Each strip is shown complete at 4x nearest-neighbour and complete at 1x, once over a dark panel and once over a mid-grey panel.
- Tune all sizes, radii, pulse amounts, colours usage and contact-sheet layout in the `CONFIG` block at the top of `build.py`.
- Rebuild from the repository root with `blender -b -P assets/level1/ambient/build.py`; `LEVEL1_OUT` redirects output.
