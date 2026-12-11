# Biomech audition

Salamander / R-Type organic biomech: wet red flesh, ivory bone, sickly green
bioluminescence, ribs, tendrils, cysts, veins and membrane wings. The player
ship is mechanical but overgrown; enemies, the boss core and the cavern layers
are living tissue. All look and lighting knobs are in the `STYLE` dict in
`build.py`; each asset is one builder function registered in `BUILDERS`.
Sprites render with Eevee at 8 samples and transparent film. Parallax layers
are periodic in X, render at 50% scale for speed, and are nearest-upscaled to
1920x1080 with the seam column matched. A complete build on the sandbox takes
only a few minutes. Tweak palette/material/camera values in `STYLE`, then run
`blender -b -P assets/auditions/biomech/build.py` to iterate.
