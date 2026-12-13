# WIRE-15A Progress Note

## What is done
- Pointed the four level 1/2 bosses at their own core sprite keys (only `core_sprite_key` changed; stats, hitboxes, `core_offset` and `core_radius` untouched):
  - `data/bosses/gatekeeper.tres` -> `boss_gatekeeper_core`
  - `data/bosses/dreadnought.tres` -> `boss_dreadnought_core`
  - `data/bosses/seraph_engine.tres` -> `boss_seraph_engine_core`
  - `data/bosses/hive_mother.tres` -> `boss_hive_mother_core`
- Added four `frame_counts` entries of `6` to `data/art/level1_keys.tres` for `boss_gatekeeper_core`, `boss_dreadnought_core`, `boss_seraph_engine_core` and `boss_hive_mother_core`, declared exactly like the existing `boss_ink_tyrant_core` / `boss_hive_guardian_core` six-frame entries. Nothing else changed in that file.
- Added four rows to `docs/ASSET_CONTRACT.md` beside the other core strip rows: `318x53` strip, six `53x53` frames, boss and level per row.
- Added `tests/bosses/test_core_sprites_l12.gd` (plus its Godot-generated `.uid`) with the two named tests:
  - `test_level12_bosses_use_their_own_core_keys`
  - `test_level12_core_keys_resolve_with_six_frames`
- The resolve test loads each boss from its `.tres`, resolves the core through `data/art/neon_synthwave.tres` (the level 1 art set that searches `assets/level1` and `assets/level1/extras`), and asserts six frames, `53x53` frame size, a `318x53` texture, the key's own PNG path, and that it is not the shared `boss_core_warden_core` stand-in.

## Test results seen
- `timeout 600 tools/run_tests.sh -gselect=test_core_sprites_l12.gd`: **2/2 passed**, 45 asserts, 0.409s.
- `timeout 900 tools/run_tests.sh`: **363 scripts, 1559 tests, 1555 passing, 1 failing, 3 pending**, 84421/84422 asserts, 814.852s. The 3 pending are the `RenderingDevice`-unavailable `tests/gpu_fx/test_neon_storm.gd` cases (headless sandbox), as before.

## Known suite conflict (not edited, per ticket)
- `tests/boss/test_seraph_engine.gd:66` still pins the old stand-in:
  `assert_eq(BOSS.core_sprite_key, "boss_core_warden_core", "the shared warden core art")`.
  This is the single failing test after the intended key change. The ticket instructs not to edit existing tests, so it is left in place and reported here. It must be updated by whoever owns that test file to expect `boss_seraph_engine_core`.

## What is left
- None for the files in this lease. Clearing the stale `boss_core_warden_core` assertion in `tests/boss/test_seraph_engine.gd` needs a ticket that owns that file.

## Assumptions
- `seraph_engine` and `hive_mother` are documented as level 2 bosses (`docs/LEVELS.md` lists them among the level 2 builder's bosses), so their contract rows say Level 2; `gatekeeper` is level 1 and `dreadnought` is level 2.
- The four PNGS live only in `assets/level1/extras/`, so the new test resolves them through the level 1 `neon_synthwave` art set, matching how `test_core_sprites_l45.gd` resolves level 4/5 cores through their own art sets.
- Untracked `.import` and unrelated `.uid` files produced by the first Godot import pass were removed so the working tree contains only the assigned files. The `.uid` for the new test file is kept.
