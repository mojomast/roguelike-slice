# Rear-view Neon Reef miniboss notes

EVO-ART-3B supplies the culminating Neon Reef rear-camera miniboss: an original
neon reef guardian seen head-on as it fills the tunnel. The design is procedural
and uses only this project's level 1 synthwave palette and shape language. It
is not based on any outside game's ship, enemy, character or environment.

## Outputs

- `miniboss_idle.png`: 1024x1024 RGBA front view. Eight dark armour petals are
  closed around a compact cyan eye, with four orange/violet reef jaws and a
  segmented cyan/magenta halo filling most of the frame.
- `miniboss_windup.png`: 1024x1024 RGBA telegraph pose. The petals rotate and
  slide outward, the central aperture opens, the iris becomes a large orange
  and white-hot charge, and bright spokes connect the core to the opened
  plates. The silhouette and centre luminance are intentionally much stronger
  than idle so the attack windup reads at gameplay speed.
- `miniboss_damaged.png`: 1024x1024 RGBA damaged pose. The iris is broken into
  ember arcs, one upper-right petal is displaced, fractures glow through the
  armour, and small broken plate shards drift beside the halo.
- `miniboss_weakpoint.png`: 256x256 RGBA additive weak-point overlay. It is a
  cyan/magenta/orange reticle with a hot centre, transparent corners and no
  opaque backing so it can sit over the exposed core.
- `contact_sheet.png`: 1600x900 review sheet. It shows all three guardian
  frames, the weak-point overlay, and the approved rear-view player ship beside
  them for scale.

## Design and camera

The guardian uses bilateral/radial symmetry because the rear-camera encounter
reads as a face-on target at the end of the tunnel. The large silhouette comes
from nested annular reef halo segments, eight petal-shaped armour plates, four
long jaw tusks and a central lens. Internal veins, orange warning nodes and
broken concentric iris rings keep it in the same neon-coral-mechanical family
as the Neon Reef rings and level 1 bosses without copying either asset.

The orthographic camera looks along +Y at the X/Z plane, matching the frontal
billboard treatment used by the rear-view tunnel obstacles. Camera width,
camera distance, render size, sample count, glow and all halo/petal scale
controls are collected in `STYLE["miniboss"]` near the top of `build.py`.
Pose-specific aperture, radius, luminance and jaw-opening controls are in the
`POSES` block directly below it.

## Palette and rendering

`build.py` imports `assets/level1/_shared/neon_style.py` and uses its void,
hull, cyan, magenta, violet, orange and white palette. The only additions are
dark panel colours and dimmed versions of the same neon hues used for depth in
the rear-view reef set. Materials are emission-driven with dark translucent
armour fills; two front softboxes and one low fill provide just enough hull
shape for the non-emissive plate interiors. A low-quality fog-glow compositor
pass matches the other level 1 and rear-view art.

## Re-rendering

From the repository root:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/miniboss/build.py
```

Set `REARVIEW_OUT` to another output folder to redirect the PNGs. The script
uses fixed procedural constants and deterministic numpy compositing; it does
not use random numbers, external textures, fonts, models or network access.
A full rebuild takes well under a minute in the ticket sandbox with Eevee at
four samples.

Run the acceptance test from the repository root:

```sh
timeout 900 python3 -m unittest tests.assets.test_rearview_miniboss -v
```

The test normally rebuilds into a temporary directory. To validate the
committed PNGs without invoking Blender, use `REARVIEW_SKIP_RENDER=1`.
