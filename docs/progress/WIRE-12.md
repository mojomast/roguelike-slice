# WIRE-12: Level 4 enemies use their own Cel Shock art

## What is done

- Pointed each of the 15 level 4 `EnemyDef.sprite_key` fields at its intended
  key (`enemy_rubber_drone` ... `enemy_origami_crane`). Only `sprite_key`
  changed; stats, `size`, `hitbox_radius` and patterns are untouched.
- Added the 15 keys to `data/art/level1_keys.tres` `frame_counts` with the real
  layout measured from `assets/level4/enemy_*.png` and the `build_enemies_a..e.py`
  scripts: every file is one static `48x44` frame, so each count is `1`.
  No `loop_frames` entry was added because a single frame does not loop.
- Added one contract row per key to `docs/ASSET_CONTRACT.md` (logical `24x22`,
  PNG at 2x `48x44`, 1 frame, which enemy, level 4) so
  `tests/skins/test_asset_contract.gd` still covers every def key.
- Added `tests/enemies/test_level4_enemy_keys.gd` with the two named tests:
  - `test_level4_enemies_use_their_own_keys`: loads each def from its `.tres`
    and asserts `sprite_key` is the intended key.
  - `test_level4_enemy_keys_resolve_in_level_dir`: resolves each key through
    the `toon_cel` skin and asserts the path starts with `res://assets/level4/`
    (so it did not come from `search_dirs` or the neon fallback), the frame
    count is the declared/real `1`, and the frame size is `48x44`.

## Test results seen

- Target: `timeout 600 tools/run_tests.sh -gselect=test_level4_enemy_keys.gd`
  - 1 script, 2 tests, 2 passing, 122 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 259 scripts, 1058 tests, 1057 passing, 1 pending/risky.
  - The pending test is the pre-existing GPU-only
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available"), unrelated to this ticket.
  - Exit code 0.

## Notes and assumptions

- No existing test pinned any of the earlier-level stand-in keys for these 15
  defs, so no read-only test blocked the change.
- The art is authored at 48x44; the contract's logical size is therefore
  24x22 at the art set's 0.5 pixel scale. `fit_to_size` scales it to each
  def's existing `size`, so no collision or radius field needed adjusting.
- `docs/LEVELS.md` still describes the level 4 defs as borrowing earlier keys
  in its "Placeholder sprite keys" section. That file is outside this ticket's
  lease, so it was left untouched for a follow-up doc update.
- `assets/level4/build_enemies_*.py` writes the same PNGs to
  `assets/level1/extras/`; this ticket reads only `assets/level4` and changed
  no art.
