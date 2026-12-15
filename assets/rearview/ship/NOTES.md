# Rear-view protagonist notes

EVO-ART-1 supplies the same neon synthwave player ship seen from behind for the
rear-camera flight mode. This is original procedural art derived from this
project's own level 1 protagonist, not a recreation of any outside ship.

## Outputs

- `ship_rear.png`: neutral 512x512 RGBA rear view.
- `ship_bank_left.png` / `ship_bank_right.png`: the same model rolled 25 degrees
  in opposite directions. The ship and lights are bilaterally symmetric so the
  pair reads as a mirrored left/right manoeuvre.
- `ship_pitch_up.png` / `ship_pitch_down.png`: 15 degree pitch poses.
- `ship_thruster_glow.png`: a separate 256x256 additive cyan/magenta engine
  glow sprite for the twin exhausts.
- `contact_sheet.png`: the approved side-view sprite beside every rear pose and
  the thruster glow on a dark neon review background.

## Model and palette

`build.py` imports `assets/level1/_shared/neon_style.py` and reuses its void,
hull, cyan, magenta, violet, orange and white palette. It adds only the same
panel/panel-light/canopy colours used by the level 1 player builder. The ship is
a faceted dart fuselage with a cyan canopy, broad rear-swept wings, dorsal fin,
ventral keel, twin nacelles, cyan nozzle rings and magenta panel lines. The
longitudinal stations and planform constants at the top half of `build.py` keep
the nose/tail proportions and sharp silhouette recognizable from the approved
side sprite while giving the flat side view enough depth for a rear camera.

## Camera and lighting

The orthographic camera sits behind the ship on negative X, looking toward +X,
with a slight top-down elevation. The orthographic scale, camera height and all
pose angles are in the `CONFIG` block. Two symmetric softboxes and a weak rear
fill keep the dark hull readable; the neon look comes primarily from emissive
rim and panel materials plus the same kind of low-quality fog-glow compositor
pass used for level 1 art.

## Re-rendering

From the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/ship/build.py
```

Set `REARVIEW_OUT` to another output folder to redirect the PNGs. No random numbers,
network access or external art are used, so repeated renders are deterministic
up to Blender's own encoder output. The Python acceptance test normally renders
into a temporary directory; set `REARVIEW_SKIP_RENDER=1` to validate the
committed PNGs without requiring Blender.
