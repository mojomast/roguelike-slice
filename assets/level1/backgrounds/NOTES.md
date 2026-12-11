# Level 1 backgrounds

- `bg_l1a_sky`: opaque deep-violet starfield, horizon glow and striped synthwave sun for the level opening.
- `bg_l1a_far`: transparent wireframe mountain ridges with a faint silhouette fill.
- `bg_l1a_mid`: transparent neon city skyline; tower positions, widths, heights and antennae are in `STYLE["stage_a"]`.
- `bg_l1a_near`: transparent foreground floor grid, rails, cross-bracing, pylons and energy cables.
- `bg_l1b_sky`: opaque darker red-magenta data storm with a subdued grid, cloud traces and lightning for the boss approach.
- `bg_l1b_far`: transparent broken megastructure arches, fractured columns and base rails.
- `bg_l1b_mid`: transparent industrial tower skyline with orange warning lights and a suspended cable.
- `bg_l1b_near`: transparent heavy foreground cables, hanging lines, junctions and cross-braced girders.
- All layers are 1920x1080 and one 20-unit horizontal period; edge columns are normalized after rendering for seamless wrapping.
- Tweak palette, line widths, glow and layout constants in the single `STYLE.update(...)` block in `build.py`; shared colors come from `neon_style.py`.
- Build with `blender -b -P assets/level1/backgrounds/build.py`; the full eight-layer build and contact sheet took about 45 seconds here with 4 Eevee samples.
