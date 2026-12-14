# ART-L3-GORE

Crimson Vein was reading as a clean red cathedral: grey bone arches, black valve
mouths, and a screen of white neon motes. The HUD counted gibs, but the gore
kit in `assets/level3/gore/` was never drawn.

## Done

- Rebuilt the four parallax layers with wet sinew, ceiling drips, floor pools,
  deep-red valve throats, bone-ivory highlights, and a sparse crimson sky.
- Graded the boss arches, set pieces, and enemy bullets off muddy grey/brown
  onto deep red, maroon, and bone ivory. Bullets keep an ivory core and a
  maroon rim.
- A flesh-pulse shader runs on the level 3 backdrop and set pieces only.
- Gore decals, pools, drips, gibs, and the damage vignette sample the existing
  gore textures. Deaths leave splats on the body. Pools and decals share the
  existing cap. Gibs stay in the existing gib budget.
- On level 3 the neon field draws one red mote in ten (and at most 160 on the
  GPU path). Other levels are unchanged.

## Tests

- `tests/vfx/test_crimson_vein_gore.gd`
- `python3 -m unittest tests.assets.test_level3_backgrounds`
- `python3 -m unittest tests.assets.test_level3_boss_bg`
- `python3 -m unittest tests.assets.test_level3_bullets` (`keys_resolve` only;
  the render test needs Blender)
