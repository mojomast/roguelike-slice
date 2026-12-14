# AUD-1 progress: music intensity layers (engine side)

## Done
- `src/audio/music_def.gd`:
  - Added optional `layers: Array[AudioStream]` in canonical stem order (`LAYER_PAD`, `LAYER_BASS`, `LAYER_DRUMS`, `LAYER_LEAD`) and per-layer default gains `layer_gains_db: PackedFloat32Array`.
  - Added `is_layered()` and `layer_gain_db(index)` helpers.
  - Updated `validate()` to validate layered cues (non-null stems and valid `loop_offset`) while keeping existing single-stream cues (`layers` empty) unchanged.
- `src/audio/music_director.gd`:
  - Added exported/const timings and intensity constants at the top (`DEFAULT_CROSSFADE`, `DEFAULT_LAYER_FADE`, `STING_FADEOUT`, `DUCK_DB`, `DUCK_TIME`, `SILENT_DB`, `INTENSITY_PAD`..`INTENSITY_LEAD`, `@export var layer_fade`).
  - Added synced dual-deck stem playback on the `Music` bus (`active_layer_players()`, `set_intensity()`, `is_layer_active()`, `layer_target_db()`): all stems of a layered cue start together at `0.0` so muted layers remain phase-locked when faded in, and A/B crossfades work cleanly between layered and single-stream cues (including LVL-2 segment music cues).
  - Wired EventBus intensity transitions: `sector_started` brings in bass, `boss_warning` brings in drums, `boss_spawned` brings in lead, and `player_died` ducks the `Music` bus by `DUCK_DB` (-12 dB) for `DUCK_TIME` (1.0 s) relative to its pre-duck volume (preserving Settings volume).
  - Kept single-stream cues 100% unchanged (no layer players created, `boss_warning` sting + `boss` loop flow preserved).
- `tests/audio/test_music_layers.gd` (and `.uid`):
  - Added `test_layers_follow_boss_warning`, `test_death_ducks_music`, and `test_single_stream_cues_unchanged` using procedural `AudioStreamWAV` stems built in code.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_music_layers.gd`: 3/3 passed (90 asserts).
- `timeout 600 tools/run_tests.sh -gselect=test_music_director.gd`: 14/14 passed (88 asserts).
- `timeout 900 tools/run_tests.sh`: 73 scripts, 299/299 tests passed (3230 asserts, 100.2 s).

## Left / Follow-up
- **Stem rendering (host-side chip-synth render pipeline):** Rendering real multi-stem OGGs (`pad`, `bass`, `drums`, `lead`) from `tools/music/capsule_score.py` requires the host-side chip-synth render pipeline, which is not available in this sandbox. Follow-up work on a host with the chip-synth renderer should render per-stem OGGs into `assets/music/` and populate `layers` and `layer_gains_db` on the stage `data/music/*.tres` resources; no further engine changes are required.

## Assumptions
- When a layered stage cue is active, `boss_warning` and `boss_spawned` keep the layered cue playing and fade in `drums` and `lead` respectively, rather than interrupting it with the single-stream `boss_warning` sting and `boss` loop. Single-stream cues keep their exact AUD-2 sting-and-boss-loop behavior.
- `duck()` offsets the `Music` bus from its current pre-duck volume and restores that volume after `DUCK_TIME` seconds, so Settings volume is respected and repeated deaths during a duck refresh the timer without compounding attenuation.
