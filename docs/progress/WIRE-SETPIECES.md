# WIRE-SETPIECES

## Done

- Added optional `SetPieceDef.art_path` and `LevelTrackDef.piece_path(index, piece)` with the legacy segment-relative path as the fallback.
- Routed set-piece art specification, requests, fetches, existence checks, and placeholder checks through `piece_path`.
- Placed each level's five finished PNGs on segments s01 through s05 of levels 3, 4, and 5. Boss arenas and all later segments remain empty.
- Set logical sizes from the 1.5x PNG scale, kept every piece behind ships, and added no enemy, VFX, or event hooks.
- Added `tests/stage/test_level_set_pieces.gd` with the four required test functions.

## Test results

Final runs: 70/70 tests passed across nine files, with 3,532 assertions.

- `timeout 600 tools/run_tests.sh -gselect=test_level_set_pieces.gd`: 4/4 tests passed, 256 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_level_track.gd`: 14/14 tests passed, 188 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_track_world.gd`: 7/7 tests passed, 23 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_track_streamer.gd`: 7/7 tests passed, 114 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_level_3.gd`: 8/8 tests passed, 755 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_level_4.gd`: 6/6 tests passed, 833 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_level_5.gd`: 4/4 tests passed, 377 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_asset_contract.gd`: 4/4 tests passed, 456 assertions.
- `timeout 600 tools/run_tests.sh -gselect=test_level_one_art.gd`: 16/16 tests passed, 530 assertions.

Initial iteration: the new file had 3/4 passing tests. `test_piece_size_matches_png_scale` failed only because Godot reported `Image.load_from_file` export warnings as unexpected errors. The test now reads imported `Texture2D` dimensions; the rerun passed cleanly. The existing track-world and track-streamer runs emitted non-fatal ObjectDB leak warnings at engine exit, but all their tests and assertions passed. `git diff --check` also passed.

## Left

- GitHub CI remains the full-suite gate on Ubuntu and Windows; the full local suite was not run under the sandbox test rule.

## Assumptions

- Levels 3-5 have no `TerrainStrip` on any segment, so ceiling and viewport-floor placements are used. Tall falls and the steam plume use centre y = 120, giving exactly 40 px of lane overlap; floor arches use centre y = 640.
- The current level 1 track contains six pieces, although the ticket says five. `test_level1_pieces_unchanged` pins the six existing ids and verifies empty `art_path` plus legacy `piece_path` resolution, preserving level 1 byte-for-byte.
- These are explicit track-piece PNG paths, not new skin sprite keys, so `docs/ASSET_CONTRACT.md` and `data/art/level1_keys.tres` need no additions.
