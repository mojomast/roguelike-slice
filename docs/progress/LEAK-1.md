# LEAK-1 — shutdown leak probe

## Done

- Added `tools/leak_probe.gd`, a `SceneTree` probe that loads the main scene,
  starts seed 7, advances 120 process frames, frees the main scene, flushes two
  more frames, and quits. Run it with:
  `timeout 600 godot --headless --path . --verbose -s tools/leak_probe.gd`.
- Added `tests/core/test_no_static_node_refs.gd` with exactly the two requested
  tests. They check newly freed world/`HitStop` targets, newly invalid callables,
  and restoration of the complete pre-main EventBus connection set.
- Both tests pass on current main. Neither needed `pending()`, and they found no
  offending EventBus connections.
- No gameplay or `src/` changes were made.

## Observed leaks

The cold successful probe reported **15 ObjectDB instances and 2 resources**:
11 native `RefCounted` instances plus one four-object Ogg playback chain. A warm
rerun reported only the same 11 `RefCounted` instances, so the music chain is
intermittent and depends on playback/shutdown timing.

Targeted isolation runs:

- `test_cli_args.gd` under `--verbose`: 2/2 tests, 10 asserts, **no exit leaks**.
  This is the GUT-without-game-scenes baseline.
- `test_main_scene.gd` under `--verbose`: 1/1 test, 16 asserts, **11 bare
  `RefCounted` instances**.
- `test_track_streamer.gd` under `--verbose`: 7/7 tests, 114 asserts, **42 bare
  `RefCounted` instances**. `TrackArt` is the only gameplay caller of
  `ResourceLoader.load_threaded_request`, and the count grows with streamed art
  requests. Godot prints no script path for these native objects, so this owner
  remains an evidence-backed attribution rather than a symbolic stack trace.

| Leaked class | Script / resource shown or implicated | Count | Likely owner | Proposed one-line fix |
|---|---|---:|---|---|
| `RefCounted` | No script in exit report; `src/stage/track/track_art.gd` is implicated | 42 in track test; 11 in probe/main/new test | Uncollected asynchronous `ResourceLoader` load tokens owned by `TrackArt`; not an autoload signal reference or GUT double | Make `TrackArt` synchronous for headless runs, or drain every pending threaded load during shutdown. |
| `OggPacketSequence` | `res://assets/music/stage_neon_synthwave.ogg` | 1 in cold probe | Active `MusicDirector` / AudioServer playback chain | Stop all music players and clear their stream references from `MusicDirector._exit_tree()`. |
| `AudioStreamOggVorbis` | `res://assets/music/stage_neon_synthwave.ogg` | 1 in cold probe | Same active music stream resource | Stop all music players and clear their stream references from `MusicDirector._exit_tree()`. |
| `OggPacketSequencePlayback` | Native playback; `src/audio/music_director.gd` implicated | 1 in cold probe | Active audio playback outliving its scene | Stop all music players and clear their stream references from `MusicDirector._exit_tree()`. |
| `AudioStreamPlaybackOggVorbis` | Native playback; `src/audio/music_director.gd` implicated | 1 in cold probe | Active audio playback outliving its scene | Stop all music players and clear their stream references from `MusicDirector._exit_tree()`. |

**GUT and test doubles:** the no-scene GUT baseline was clean, and no leaked
script-backed test double appeared in any targeted report. All classes above are
from game/engine activity, not GUT itself. The earlier full-suite totals in
ENM-L4D/BOS-11 may contain additional classes, but the sandbox test rule
forbids a full-suite run, so unobserved full-suite objects are not attributed
here.

**Offending EventBus connections:** none. In particular, freeing `GameWorld`
removed its `hitstop_requested -> HitStop.request` connection, and freeing the
main scene restored every pre-existing EventBus connection.

## Test results

Every row below was run separately as
`timeout 600 tools/run_tests.sh -gselect=<file>.gd`; no unfiltered/full-suite
command was used.

| Test file | Tests | Asserts | Result |
|---|---:|---:|---|
| `test_no_static_node_refs.gd` | 2 | 3 | 2/2 passed, no pending |
| `test_accessibility_options.gd` | 5 | 19 | passed |
| `test_achievement_rules.gd` | 4 | 18 | passed |
| `test_bestiary.gd` | 4 | 44 | passed |
| `test_challenge_library.gd` | 4 | 153 | passed |
| `test_cli_args.gd` | 2 | 10 | passed |
| `test_core_coverage_b.gd` | 23 | 74 | passed |
| `test_daily_seed.gd` | 4 | 33 | passed |
| `test_data_ids_lint.gd` | 3 | 1704 | passed |
| `test_difficulty_director.gd` | 4 | 22 | passed |
| `test_difficulty_runtime.gd` | 4 | 15 | passed |
| `test_event_bus.gd` | 1 | 139 | passed |
| `test_hold_action.gd` | 4 | 39 | passed |
| `test_input_recording.gd` | 4 | 1253 | passed |
| `test_input_setup.gd` | 1 | 11 | passed |
| `test_local_leaderboard.gd` | 4 | 34 | passed |
| `test_main_scene.gd` | 1 | 16 | passed; existing 11-object warning |
| `test_overflow_score.gd` | 2 | 3 | passed |
| `test_palette.gd` | 6 | 222 | passed |
| `test_pressure.gd` | 11 | 153 | passed |
| `test_profile.gd` | 8 | 40 | passed; existing 11-object warning |
| `test_ref_1.gd` | 4 | 13 | passed |
| `test_ref_2.gd` | 4 | 13 | passed |
| `test_resource_directory.gd` | 2 | 8 | passed |
| `test_rumble_planner.gd` | 4 | 35 | passed |
| `test_run_history.gd` | 5 | 38 | passed |
| `test_run_options.gd` | 22 | 89 | passed |
| `test_run_snapshot.gd` | 4 | 21 | passed |
| `test_run_state.gd` | 4 | 54 | passed |
| `test_run_state_effects.gd` | 4 | 21 | passed |
| `test_run_telemetry.gd` | 4 | 23 | passed |
| `test_score_keeper.gd` | 3 | 4 | passed |
| `test_sector_map.gd` | 3 | 48 | passed; existing 11-object warning |
| `test_seed_code.gd` | 4 | 25 | passed |
| `test_seeded_rng.gd` | 4 | 73 | passed |
| `test_settings.gd` | 7 | 48 | passed |
| `test_string_table.gd` | 4 | 35 | passed |
| `test_unlock_tracker.gd` | 4 | 17 | passed |
| **Existing core total (37 files)** | **185** | **4567** | **all passed** |
| `test_track_streamer.gd` | 7 | 114 | 7/7 passed; 42 native loader objects at exit |

The named test was also rerun after the neighbouring tests and remained 2/2
with 3 asserts. Its shutdown warning is the diagnosed 11 native loader objects,
not an EventBus regression.

## Failed attempts and cleanup

- The first probe invocation predated the import pass, so imported fonts were
  unavailable. A custom `SceneTree` also could not resolve the `EventBus` global
  at compile time. The probe now looks up `root/EventBus`, and the project was
  imported before the successful runs.
- Godot's import pass generated unrelated untracked `.import` and `.uid` files.
  Those generated artifacts were removed; only the five LEAK-1 deliverables
  remain changed/untracked. Existing tests and content were not edited.

## Left / assumptions

- AC-001 is satisfied by the passing
  `test_event_bus_connections_are_cleaned_up` test.
- AC-099 remains with GitHub CI on Ubuntu and Windows. The full suite was not run
  locally because the Dec 13 velocity rule explicitly prohibits it in this
  sandbox.
- A follow-up owner should first drain or avoid headless `TrackArt` requests,
  then investigate stopping the intermittent Ogg playback chain. No fix is
  included in this diagnostic-only ticket.
- No existing test, autopilot seed, asset, level, music file, or gameplay file
  was changed or found to block this work.
