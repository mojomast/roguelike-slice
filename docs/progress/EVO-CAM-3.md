# EVO-CAM-3 — Neon Reef sequence

`NeonReefSequence.new().plan(run_seed)` compiles the pending JSON into a
48-second preview (2,880 ticks at 60 Hz). Beat and opportunity intervals
are start-inclusive, end-exclusive. Spawns use absolute ticks, with ties in
authored order. Positions are fractions of the flight area's half-extents.

| Seconds | Beat |
| --- | --- |
| 0–5 | Coral Chevron |
| 5–10 | Current Weave |
| 10–17 | Pylon slalom and gate |
| 17–23 | Reflectable shot, followed by three seconds to charge |
| 23–27 | Fork signs and gate |
| 27–32 | Storm Conduit gates or Upper Reef interceptors |
| 32–37 | Crown Guard |
| 37–48 | Reef Guardian |

The preview includes both route-tagged alternatives. Supply `storm_conduit`
or `upper_reef` as the second argument to retain only that branch. Unknown
options return an empty dictionary. Formation mirroring uses a separate
seed salt for each formation; the choice does not change subsequent cues.

Godot 4.8: `tests/rearview/test_neon_reef_sequence.gd` passed 5/5 checks
(208 assertions). `python3 tools/site/test_extract_data.py` passed 8/8,
including the 87-enemy catalog check. No targeted failures. The sequence
is pending content; mode integration and playtesting remain separate work.
