# BB-01 / 06 / 09 — Focus and Overdrive input

Contract: `src/player/{human_intent,player_intent,player_controller,precision_view}.gd`,
`src/core/{input_setup,input_profiles,input_recording}.gd`, `src/ui/{replay_intent,how_to_play}.gd`
and only `MetaShell.note_input_frame` for recording. Hold Left Alt / right stick down
for 40% movement (120 px/s cap), live hitbox and no speed ghosts. Press H /
right stick up for Overdrive (G is Reflect parry). Countdown must survive
reduced motion. Keep replay v1 bits stable.

Contract tests in `tests/player/test_precision_flight.gd`: `test_controls`,
`test_replay`, `test_precision_speed`, `test_live_radius_and_countdown`.
Parent handles GameWorld activation, UID import and GUT.

Implemented controls in both profiles, How to Play copy, speed cap (dash takes
priority), hitbox-local contrast dot, draining invulnerability arc and reduced
motion suppression of blinking, banking and speed ghosts. Replay v1 uses bits
8 (held focus) and 9 (Overdrive press); legacy bits and layout are intact.

Left Alt was free in both profiles. The focus binding checks the key location
so Right Alt stays free. Godot 4.8: 497/497 player, core, UI and tutorial
tests passed, including the four precision flight tests. Browser shortcuts
were not tested.
