# Iron Lattice · Portcullis Nine

The Gatekeeper’s two red rails become a head-on lock with four sliding plates.
Steel ribs, step-like lights and the orange inspection slot follow `hardsurface_pixel`.
On windup the plates withdraw, both light banks turn amber and the bars retract
from a white-hot octagon. Damage strips two opposite plates and exposes cables.

Use `miniboss_idle.png`, `miniboss_windup.png` and `miniboss_damaged.png` at the
same pivot (512, 512). Centre `miniboss_weakpoint.png` there at native scale with
additive blending. The contact sheet shows these three states left to right;
below are a thumbnail, `ship/ship_rear.png` for scale and the overlay.

Rebuild from the repository root with Blender 4.3.2:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/iron_lattice_miniboss/build.py
```

Set `REARVIEW_OUT` to redirect all five PNGs. The shared procedural studio uses
Cycles CPU and the elevated −X ship camera axis, looking at the guardian’s front.
