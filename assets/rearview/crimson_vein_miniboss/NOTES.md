# Crimson Vein · Coronary Orchid

The Leech Queen’s segmented folds and pale sacs blossom into a radial feeding
organ. Wet garnet, pink and ivory come from `blood_flesh`. Its slit pupil
disappears under a hot cream flash as the lobes swell and the teeth pull away.
The damaged state loses tendrils, teeth and three lobes, leaving ragged veins.

`miniboss_idle.png`, `miniboss_windup.png` and `miniboss_damaged.png` share the
same pivot (512, 512). Centre the ten-point `miniboss_weakpoint.png` there,
additive at native size. The contact sheet shows those poses in order, with
a thumbnail, `ship/ship_rear.png` for scale and the overlay below.

Rebuild from the repository root with Blender 4.3.2:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/crimson_vein_miniboss/build.py
```

Set `REARVIEW_OUT` to redirect all five PNGs. The shared procedural studio uses
Cycles CPU and the elevated −X ship camera axis, looking at the guardian’s front.
