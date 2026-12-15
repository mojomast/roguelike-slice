# Iron Lattice: ore lock and orbital drydock

The lock alternates broad and upright diamond shutters. Recessed red housings, steel bolts and amber deck lamps follow the hard-surface pixel palette. Out in the drydock, split foreground girders pass in front of stacked foundries and a banded planet. The 512-square design grid doubles to 1024 without interpolation.

Run `blender -b --factory-startup -noaudio -P assets/rearview/iron_lattice_branch/build.py` from the root. `REARVIEW_OUT` redirects all seven renders. The shared `_fork_studio.py` uses Blender's bundled NumPy and Cycles. The orthographic view from -Y spans 8.35 units, Z up; one Blender unit equals one world unit.

Contact sheet: enclosed A, B and vista above; open vista, parallax and fork below. Slate indicates transparency. The two gate centres are at (256,512) and (768,512).
