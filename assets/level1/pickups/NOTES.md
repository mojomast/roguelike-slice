# Level 1 pickups notes

- `powerup_capsule.png`: two-cell Gradius-style capsule strip; normal cyan/magenta frame, then a hotter white/orange flash frame.
- `icon_speed`: triple chevrons and motion ticks for the speed slot.
- `icon_missile`: right-facing missile with fins, nose, core stripe and exhaust trails.
- `icon_double`: forking split-shot symbol; `icon_laser`: capped horizontal beam with brackets.
- `icon_option`: orb with orbit ring and satellite; `icon_shield`: crest-shaped shield; `icon_bomb`: round bomb with cap, fuse and spark.
- `pickup_score_gem`: faceted crystal; `pickup_extra_life`: tiny right-facing hero ship in a hex halo; `pickup_chip`: octagonal currency coin with circuit traces.
- All slot icons share the same dark rounded-hex badge, neon rim language and transparent corners.
- Tweak shared palette, glow, samples and material strengths in `STYLE` near the top of `build.py`; pickup-only sizes and line widths are in `STYLE["pickups"]`.
- Asset dimensions and frame counts come only from `assets/level1/_shared/level1_assets.py`; `LEVEL1_OUT` redirects output.
- Full build renders in about 46 seconds here with Eevee at 4 samples, well below the 12-minute budget.
