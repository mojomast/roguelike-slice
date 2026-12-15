# Cel Shock · Tempo Imp

A spring toy in the Windup Giant family, with a double-loop key, pink mitts,
cyan visor and lightning badge. The `toon_cel` colour blocks use dark inset
borders. It lifts both fists and flashes the entire gear hub on windup. A
missing glove, crossed eye, broken teeth and split badge mark damage.

The contact sheet shows `miniboss_idle.png`, `miniboss_windup.png` and
`miniboss_damaged.png` from left to right. Below: a thumbnail, `ship/ship_rear.png`
for scale and the five-point `miniboss_weakpoint.png`. Composite the latter
additively at native size over the shared pivot (512, 512).

Rebuild from the repository root with Blender 4.3.2:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/cel_shock_miniboss/build.py
```

Set `REARVIEW_OUT` to redirect all five PNGs. The shared procedural studio uses
Cycles CPU and the elevated −X ship camera axis, looking at the guardian’s front.
