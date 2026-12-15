# Hive Forge · The Crucible Stag

The Hive Guardian’s bone ribs and piston joints frame a seven-cell furnace.
Copper shells, dark legs and acid green lights follow `biomech`. During windup
the horns spread, the side vents change from amber to green and the cells
merge into one bright hexagon. Damage removes two legs and splits the shell.

`miniboss_idle.png`, `miniboss_windup.png` and `miniboss_damaged.png` share
a core pivot (512, 512). Centre `miniboss_weakpoint.png` there at native size
with additive blending. The contact sheet shows those poses left to right;
below are a thumbnail, `ship/ship_rear.png` for scale and the overlay.

Rebuild from the repository root with Blender 4.3.2:

```sh
blender -b --factory-startup -noaudio -P assets/rearview/hive_forge_miniboss/build.py
```

Set `REARVIEW_OUT` to redirect all five PNGs. The shared procedural studio uses
Cycles CPU and the elevated −X ship camera axis, looking at the guardian’s front.
