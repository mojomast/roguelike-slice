# Level 1 boss asset notes

- `boss_mid.png`: two same-framed phases of the crab/turret mid-boss; intact armour, then broken armour with the red-hot core exposed.
- `boss_final.png`: three same-framed phases of the ringed final boss; shields up, shields shattered with cannons extended, then white-hot overload with cracks.
- `boss_final_core.png`: the detached weak-point eye for hit feedback or exposed-core gameplay.
- `boss_final_cannon.png`: one detachable cannon arm, facing +X like the other sprites.
- Rebuild everything from the repo root with `blender -b -P assets/level1/bosses/build.py`; set `LEVEL1_OUT` to redirect output.
- Palette, emission strengths, line weights, glow and boss camera framing are collected in the `STYLE` block near the top of `build.py`.
- Geometry proportions live in the individual builder helpers; strip spacing is controlled by `boss_mid_spacing` and `boss_final_spacing`.
- The full build takes about 15 seconds on this machine with Eevee at 4 samples and writes the four assets plus `contact_sheet.png`.
