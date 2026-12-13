# Level 3 ambient particle notes

- `ambient_a_strip.png`: eight 32x32 frames of small, dim blood-cell motes. They drift only a pixel or two, squash subtly, and carry a tiny wet glint; intended as the most numerous background specks.
- `ambient_b_strip.png`: eight 32x32 frames of medium irregular tissue flecks. The fleck makes one complete gentle revolution over the loop, with pale sinew marks and a slight warm flicker.
- `ambient_c_strip.png`: eight 32x32 frames of a larger spore-like blood-cell accent. Layered translucent discs make a soft crimson halo while the amber nucleus orbits inside the cell.
- Every animation is periodic by construction: motion, rotation, glints and pulses use `2*pi*frame/8`, so frame 7 flows into frame 0 without a jump.
- Palette and flat vector/painted treatment follow the Level 3 track and boss backdrops: maroon shadows, rich crimson flesh, wet rose highlights, pale sinew and bile-amber accents.
- Rebuild from the repository root with `blender -b -P assets/level3/ambient/build.py`; `LEVEL3_AMBIENT_OUT` redirects output. The strips render in Eevee through an orthographic camera at 4x, then area-downsample to 256x32 RGBA. The 1600x900 contact sheet shows each strip at 1x and 4x nearest-neighbour over dark and mid-grey panels.
- Full rebuild time in this sandbox: about 8 seconds after Blender startup, using 2 Eevee samples. No textures, addons, network access, data files or scenes are used.
