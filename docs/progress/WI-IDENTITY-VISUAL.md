# WI-IDENTITY-VISUAL — accepted-contact presentation

Author Astra, `astra/wi-identity-visual`, lease at `88b1ed06`. Independent
review and CI pending.

`HorizontalArchetypeSpace.apply_damage` and `apply_region_damage` forward the
actual authority outcomes to `ArchetypeWeaponView.contacts.direct/region` and
return those same results. Only accepted positive HP loss with a finite native
position creates a contact trace. Rays mirror the authoritative start, aim,
length clamp and width. Circle edges use the authored radius. A bounded pool
of 16 traces, each with up to eight contact markers, retains source owner,
slot, tick, sequence and optional cause ID. It cannot take executor construct
slots or refuse damage. Existing view tick ages traces, erase retires matching
causes and context reset/close clears them. Quiet mode under either reduced
motion or flash reduction dims strokes and fixes the animated collars/rings.
No additional clock, random draws or gameplay routes.

## Evidence

Directory `/home/mojo/projects/pew-wi-rail/build/wi-demo-captures/` (ignored).

- Focused GUT **4/4, 63 assertions** (`vfx-focused.log`). Combined
  `tools/run_tests.sh -gdir=res://tests/vfx,res://tests/weapons/archetypes,res://tests/integration`
  **357/357, 12,265 assertions, 85 scripts**, including all six live demos
  (`vfx-folders.log`). No script or load errors. Intentional unknown VFX test
  warning and existing shutdown diagnostics (2 ObjectDB instances, 1 resource).
- Standalone headless fixed-60 demonstration entry `after.json` and prior
  `live.json` both SHA-256
  `b5a8a07c5c3eb3a187b1607d8e6941f709011c176d61628a473fa82ee45f2a97`.
- `visual-compare.png` SHA-256
  `95b97c0d523e5c16d09319c3b42ed61e91c1122058b1dc51b7fa2d04f2b15afb`.
  Left: prior `six.mp4` crops at frames 318, 382, 580, 651, 673, 1250.
  Right: `singularity-{106,170}.png`, `engineer-{111,182,204}.png`,
  `risk-92.png`. Inspected both columns. Compression now reads as a long
  pinching lane, the well has a dark center and broken inner arcs, guards are
  hexagons with diamond cores, the prism is a pair of opposing triangles,
  and the two distinct angled rays reach the flanking targets. Lightning
  visibly connects the ship to the distant target, with a separate local
  segmented shockwave. The first capture had an opaque GUT overlay; reran
  with `-gopacity=0` and verified the entire lane is visible.

Reproduce Compatibility screenshots after import (set GODOT to pinned 4.8):

```sh
WI_VISUAL_CAPTURE_DIR="$PWD/build/wi-demo-captures" XDG_DATA_HOME=/tmp/opencode/wi-demo-vfx-render LP_NUM_THREADS=6 xvfb-run -a -s '-screen 0 1280x720x24' "$GODOT" --path . --rendering-method gl_compatibility --resolution 1280x720 --fixed-fps 10 --audio-driver Dummy -s addons/gut/gut_cmdln.gd -gopacity=0 -gselect=test_identity_effect_presentation.gd -gunit_test_name=test_live_lab_tapes_reach_each_distinct_contact_view
```

The capture path samples the original 60 Hz gameplay tapes in batches of six
ticks; it is a still-frame comparison, not human playtesting or listening.
