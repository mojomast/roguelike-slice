# FIX-MUSICLEAK: MusicDirector teardown

## Done

- `src/audio/music_director.gd`: added `_exit_tree()` plus a small
  `_owned_players()` helper. On leaving the tree the director kills every live
  tween, stops every `AudioStreamPlayer` it owns (`_loops`, `_layer_deck_a`,
  `_layer_deck_b`, `_sting_player`), sets each player's `stream` to `null`, and
  clears `_tweens`. That drops the player -> stream -> `OggPacketSequence`
  chain so an active loop (`stage_neon_synthwave.ogg`) can no longer outlive
  the scene on a cold boot+quit. No change to playing, ducking, layering,
  stings, bus handling or signal wiring.
- `tests/audio/test_music_director_teardown.gd` (+ Godot-generated `.uid`) with
  exactly the two contract tests:
  - `test_exit_tree_stops_and_clears_all_players`: add a fresh `MusicDirector`
    to the tree, `play_loop` `data/music/stage_neon_synthwave.tres`, play the
    real `stage_clear` sting (so the sting player also owns a stream), capture
    every owned player, `remove_child`, then assert each is `playing == false`
    and `stream == null`, then `free`.
  - `test_exit_tree_without_music_is_safe`: add and free an idle director; no
    error, `current` stays null.

`MusicDirector` is not an autoload (autoloads are only `EventBus` and `VFX`),
it is a node in `src/audio/audio.tscn`, so the tests construct a fresh instance
from the class rather than touching any game node.

No new sprite keys were introduced, so `docs/ASSET_CONTRACT.md` /
`data/art/level1_keys.tres` needed no change; the two contract tests were run
to prove it.

## Test results (headless, this sandbox)

- `timeout 600 tools/run_tests.sh -gselect=test_music_director_teardown.gd`
  -> 2/2 tests pass, 12 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_music_director.gd`
  -> 14/14 pass, 106 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_music_layers.gd`
  -> 3/3 pass, 102 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_audio_misc_coverage_a.gd`
  -> 20/20 pass, 472 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_asset_contract.gd`
  -> 4/4 pass, 455 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_level_one_art.gd`
  -> 16/16 pass, 526 asserts.

Per the velocity test rule, the full suite was not run here; GitHub CI
(ubuntu + windows) is the full-suite gate (AC-099).

## Left / assumptions

- Nothing outstanding for the fix.
- The teardown loop calls `stop()` on players whose parent is already leaving
  the tree; Godot accepts this and `stream = null` releases the audio server's
  reference, which is the leak.
- EventBus signal disconnection is left to Godot's normal object-free cleanup
  (the spec scopes `_exit_tree` to tween/player/stream teardown only).
- The sandbox import pass generated many untracked `*.import` and `*.uid` files
  for existing assets; they are outside this ticket's lease and were not
  touched. Only the assigned files above were changed.
