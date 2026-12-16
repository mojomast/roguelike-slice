# Iron Lattice rear-view art

Built the level 2 collar and truss ribs, furnace approach, gate, pylon,
fork boards, four-unit segment and review sheet in `assets/rearview/iron_lattice/`.
The folder includes the Blender generator and rebuild notes.

The first sheet overflowed the stack panel; reducing the nearest thumbnail
fixed the crop. Disabled indirect lamp sampling to remove speckles from
the flat metal shading. Rebuilt with Blender 4.3.2 on CPU.

`REARVIEW_SKIP_RENDER=1 python3 -B -m unittest tests.assets.test_rearview_iron_lattice -v`
passed both checks. GLB bounds are 6.7 × 6.7 × 4 after export. No remaining
asset blockers. Gameplay integration and in-engine review are outside this ticket.
