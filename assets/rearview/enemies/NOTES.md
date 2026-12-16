# Rear-view Neon Reef enemy notes

EVO-ART-3A supplies original procedural enemies for Program H's first
rear-camera Neon Reef section. They are front views of craft approaching the
player down the tunnel. The designs echo this project's own level 1 enemy
families — rotor drone, dart/gunship, mine-like hazard geometry and armoured
turret — without recreating any outside game's ships or enemies.

## Outputs

- `drone_a.png`: 512x512 RGBA ringed rotor drone with a central eye.
- `drone_b.png`: 512x512 RGBA triangular three-blade swarm drone.
- `interceptor.png`: 512x512 RGBA narrow nose-on interceptor with wide canard
  wings and vertical fins.
- `turret_pod.png`: 512x512 RGBA bulky octagonal armoured weapons pod with a
  forward cannon bore.
- `shot_reflectable.png`: 128x128 RGBA enemy projectile. Its interaction class
  is carried first by a round core and a complete bright circular ring.
- `shot_unreflectable.png`: 128x128 RGBA enemy projectile. Its interaction
  class is carried first by a jagged eight-point angular silhouette and hazard
  outline.
- `contact_sheet.png`: 1280x720 opaque review sheet with all six sprites over a
  dark procedural tunnel backdrop.

## Camera, model scale and lighting

The enemies use the same rear-view axis convention as the protagonist: X is
tunnel depth, Y is lateral, Z is vertical, and an orthographic camera sits on
negative X looking toward positive X. This means the visible geometry is the
enemy front as it comes toward the player. The camera has a slight top-down
elevation (`camera_height` in `CONFIG`) but remains near enough to head-on that
the sprites can be billboarded or projected in the lane without extra pose
correction.

One Blender unit is one rear-view world unit for the source models. The
orthographic width is 3.15 units at 512 pixels, so the enemies are intentionally
large in frame for inspection; gameplay can scale them down by depth. Two large
front softboxes and a low tunnel fill keep the dark hull plates readable. The
neon identity comes primarily from emissive cyan/magenta/violet/orange/white
materials and a low-quality fog-glow compositor pass.

## Palette and interaction shapes

`build.py` imports the shared palette from `assets/level1/_shared/neon_style.py`
and adds only local panel/glass colours. The projectile class language follows
`docs/evolution/CONTRACTS.md`: shape and outline come before colour. The
reflectable shot is circular even if converted to grayscale; the unreflectable
shot remains spiky and angular under the same treatment. Colour only reinforces
that distinction.

## Re-rendering

From the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/enemies/build.py
```

Set `REARVIEW_OUT` to another output folder to redirect the PNGs. No random
numbers, network access or external art are used. Repeated renders are
deterministic up to Blender's own encoder output.

Run the acceptance test from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_rearview_enemies -v
```

The test normally re-renders into a temporary directory. To validate the
committed PNGs without requiring Blender, use `REARVIEW_SKIP_RENDER=1`.

## Tuning

Keep art-direction numbers in the `CONFIG` dictionary at the top of `build.py`:
sprite sizes, camera distance/height/orthographic width, glow, wire widths,
depth and contact-sheet placement. Geometry-specific dimensions are grouped in
the individual builders. Do not scatter additional magic numbers through the
file when adjusting the set.
