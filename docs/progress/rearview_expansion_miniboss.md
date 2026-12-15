# Rearview expansion: miniboss art

Four original guardians use the same slightly elevated −X camera axis as the rear ship.
`assets/rearview/_guardian_studio.py` provides the procedural geometry helpers,
Cycles lighting, additive overlay and contact-sheet compositor. Each level has a
`build.py` and `NOTES.md` in `assets/rearview/<level>_miniboss/`. Run each build
with Blender 4.3.2 in background mode. Give each a separate `REARVIEW_OUT` when
redirecting output because all four sets use the same five filenames.

Independent Pillow measurements: mean luma over the central 144×144 pixels (0–255).

| Level | Guardian | Idle | Windup |
| --- | --- | ---: | ---: |
| Iron Lattice | Portcullis Nine | 140.0 | 255.0 |
| Crimson Vein | Coronary Orchid | 131.4 | 255.0 |
| Cel Shock | Tempo Imp | 138.0 | 254.8 |
| Hive Forge | The Crucible Stag | 169.7 | 251.7 |

The parent task owns `tests/assets/test_rearview_<level>_miniboss.py` and CI.
