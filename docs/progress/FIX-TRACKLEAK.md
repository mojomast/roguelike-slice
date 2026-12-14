# FIX-TRACKLEAK: collect pending threaded track loads

## Done

- `src/stage/track/track_art.gd`
  - Every path that actually starts a background load
    (`ResourceLoader.load_threaded_request`) is recorded in a static
    `_pending` set.
  - `drain()` blocks on `ResourceLoader.load_threaded_get(path)` for each
    pending path, keeps the finished textures in a small `_collected` map for
    a last `fetch()`, and clears `_pending`; a second call with nothing pending
    is a no-op. `_collected` is emptied at the start of the next drain, so at
    most one teardown's textures are retained.
  - `request()` skips paths already collected by a drain, so a teardown cannot
    start the same load again.
  - `fetch()` hands back a collected texture first, then behaves exactly as
    before (playing-time request/fetch timing is unchanged because `_pending`
    / `_collected` are only populated by requests and emptied by drain).
  - `pending_count()` exposes the set to the test.
- `src/stage/track/track_streamer.gd`
  - `_exit_tree()` calls `TrackArt.drain()`. The streamer owns the chunks that
    request art, so the smallest correct teardown point is the streamer's own
    exit (it also fires when `ParallaxBackdrop.setup()` swaps streamers).
- `tests/stage/test_track_art_drain.gd` (+ Godot-generated `.uid`) with
  exactly `test_drain_clears_pending_requests` and
  `test_drain_is_idempotent`.

## Test results

All run headless in this sandbox with `tools/run_tests.sh -gselect=<file>`.

| Test file | Tests | Passing | Asserts |
|---|---|---|---|
| `test_track_art_drain.gd` | 2 | 2 | 9 |
| `test_track_streamer.gd` | 7 | 7 | 114 |
| `test_track_world.gd` | 7 | 7 | 23 |
| `test_track_boss_backdrop.gd` | 4 | 4 | 40 |
| `test_asset_contract.gd` | 4 | 4 | 455 |
| `test_level_one_art.gd` | 16 | 16 | 526 |
| `test_level_track.gd` (extra, exercises `art_path`/`art_spec`) | 14 | 14 | 188 |

Leak counts for `test_track_streamer.gd`, measured with the engine verbose
flag so ObjectDB prints every leaked instance:

- Before (this checkout, unmodified): `godot --headless --path . --verbose -s
  addons/gut/gut_cmdln.gd -gselect=test_track_streamer.gd -gexit`
  -> `WARNING: 42 ObjectDB instances were leaked at exit`, 42 x
  `Leaked instance: RefCounted` (all background-load tokens). Matches the
  LEAK-1 probe on main.
- After: same command -> exit 0, all 7 tests pass, no
  `ObjectDB instances were leaked` warning and 0 leaked instances listed.

I did not run the full GUT suite in this sandbox (velocity test rule); CI on
ubuntu/windows is the full-suite gate. The neighbouring `tests/stage` files I
did not name were not run to keep this ticket inside the requested set.

## Assumptions / notes

- `ResourceLoader.load_threaded_get()` does not keep the returned texture
  cached on Godot 4.8 once the reference is dropped, so `drain()` retains the
  collected textures in `_collected` until a final `fetch()` (or the next
  drain) instead of discarding them. This is what makes
  `fetch` return the textures after a drain while still releasing the
  threaded-load token.
- Draining from `TrackStreamer._exit_tree()` covers both the game path
  (backdrop frees/replaces the streamer) and tests (`add_child_autofree`).
- No data/art content was added, so no new sprite key needs an asset-contract
  entry or `level1_keys.tres` alias; the two contract tests still pass.
- Changes left uncommitted for the launcher; only the five assigned files were
  touched (plus the generated `.uid` for the new test).
