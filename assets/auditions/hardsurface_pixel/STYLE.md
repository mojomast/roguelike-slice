# hardsurface_pixel

Look: bevelled hard-surface metal, dense greebles, cool steel panels, warm orange accents, and red enemy hardware in a Gradius/R-Type side-view language.
Palette: blue-grey steel and gunmetal against deep space blue; amber exhausts, hazard lights, player fire, and hot enemy cores.
Render: Eevee at one sample, transparent film, orthographic side camera, then nearest-neighbour upscale by `pixel_scale` for crisp 4x pixel blocks.
Tweak the look in the single `STYLE` table in `build.py`: named palette colors, metalness/roughness/emission, bevel size, rim-light energy, camera margins, engine, samples, and pixel scale.
Geometry is procedural only: prism hulls, low-sided cylinders, boxes, spheres, cloned greebles, and deterministic periodic background structures.
Backgrounds use one horizontal period with wrapped duplicate geometry; the final edge column is copied in post to guarantee clean horizontal tiling.
`BUILDERS` maps each asset name to one function, so a new asset is a shared-table row plus a new builder.
Expected runtime is about a minute on two CPU cores, dominated by the three 1920x1080 background layers.
