# lowpoly_flat style

Chunky low-poly silhouettes made from a few large flat-shaded plates, octahedra,
and triangular facets. The 10-color palette uses saturated player blues, enemy
reds, orange/yellow energy, purple cores, and dark blue rocks.
Sprites render in Workbench studio lighting with material colors, flat shading,
light cavity shading, and 5x antialiasing; the optional normal map uses Eevee at
the same low sample count. The camera is orthographic, transparent, side-on, +X.
All look knobs live in the `STYLE` block in `build.py`: palette, material response,
shading, outline defaults, engine, samples, render scale, camera, and background
colors. Tune those values first, then edit the small `build_<asset>()` functions.
Background ridges are periodic across one 32-unit camera period, so the left and
right edge columns tile. A full headless build takes seconds here; the three
1920x1080 layers dominate the time and remain far below the ten-minute budget.
