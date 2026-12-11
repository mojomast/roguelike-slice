# Toon / cel audition

Bright Saturday-morning cartoon shooter assets: saturated blue, coral, yellow,
green and violet shapes with heavy near-black ink contours. Sprites use Eevee
Shader-to-RGB constant color ramps for two/three-tone cel shading. Solidify
inverted hulls plus expanded ink backing plates keep polygonal silhouettes dark;
backgrounds use flatter emission color so the parallax shapes stay graphic.

Every style knob lives in the `STYLE` dict in `build.py`: palette hex colors,
ramp tones, outline width, lights, camera padding, Eevee samples and background
repeat period. Edit those values, then rerun `blender -b -P assets/auditions/toon_cel/build.py`.
Geometry is procedural primitives and extruded side-view polygons; no textures,
fonts, addons or network resources are used. Eevee Next at 8 samples finishes in
a few minutes on two CPU cores. Backgrounds render one 16-unit period and have
their edge columns reconciled for tiling; `player_ship_n.png` is the ship normal map.
