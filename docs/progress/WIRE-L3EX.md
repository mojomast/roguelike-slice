# WIRE-L3EX: wire the 16 level 3 bespoke blood enemy keys

## Done

- Pointed all 16 level 3 blood extra defs at their own `enemy_<id>` sprite key:
  antibody, basophil, bile_spitter, dendritic_cell, eosinophil, fibrin_weaver,
  lymph_node, macrophage, mast_cell, neutrophil, parasite, platelet_mine,
  prion, sickle_cell, tapeworm_head, thrombus.
- Verified every matching `assets/level3/enemy_<id>.png` is a single-frame PNG
  (build scripts declare `kind: "sprite"` and sizes 24x20 to 80x70), so no
  `frame_counts`/`loop_frames` entry is needed. `data/art/blood_flesh.tres`
  was therefore left untouched: its `level1_keys` key map already defaults
  unknown single-frame stems to 1 frame.
- Documented the 16 keys in `docs/ASSET_CONTRACT.md` beside the other blood
  enemy rows, in the same table format as the level 4/5 enemy keys.
- Added `tests/skins/test_level3_bespoke_enemy_keys.gd` with the exact named
  tests:
  - `test_blood_extras_name_their_own_keys`
  - `test_blood_extra_keys_resolve_to_level3_art`
  - `test_blood_extra_stats_unchanged`
- No gameplay values changed: only `sprite_key` lines moved. The stats test
  hard-codes antibody (hp 2.0, `antibody_dart`), thrombus (hp 6.0, no pattern)
  and prion (hp 1.0, no pattern) from main.
- `data/art/` was not modified. `docs/LEVELS.md` was not modified.

## Tests run

All via `timeout 600 tools/run_tests.sh -gselect=<file>.gd`:

| Test file | Tests | Result |
|---|---|---|
| `test_level3_bespoke_enemy_keys.gd` | 3 | pass (156 asserts) |
| `test_level3_art_coverage.gd` | 2 | pass (58 asserts) |
| `test_asset_contract.gd` | 4 | pass (450 asserts) |
| `test_blood_enemies.gd` | 4 | pass (107 asserts) |
| `test_blood_enemies_b31.gd` | 3 | pass (88 asserts) |
| `test_blood_enemies_b32.gd` | 3 | pass (77 asserts) |
| `test_blood_enemies_b35.gd` | 3 | pass (97 asserts) |
| `test_blood_enemies_b38.gd` | 3 | pass (100 asserts) |
| `test_blood_enemies_b40.gd` | 3 | pass (84 asserts) |
| `test_blood_enemies_b43.gd` | 3 | pass (72 asserts) |
| `test_blood_enemies_b44.gd` | 3 | pass (67 asserts) |
| `test_blood_enemies_b44b.gd` | 3 | pass (95 asserts) |
| `test_enemy_data_lint.gd` | 7 (2 scripts) | pass (2574 asserts) |
| `test_stage_3_hook9.gd` | 3 | pass (30 asserts) |
| `test_stage_3_hook10.gd` | 3 | pass (38 asserts) |

There is no `test_blood_enemies_b33.gd` in the repo; antibody and tapeworm
head are exercised by `test_blood_enemies_b32.gd`.

## Left / assumptions

- Nothing left. Full-suite CI (AC-099) remains the remote gate; per the
  velocity rule the full GUT suite was not run locally.
- No existing test asserted a borrowed key for these enemies, so nothing was
  blocked.
- No multi-frame strips, so `data/art/blood_flesh.tres` stays as shipped.
- Godot's first import created many untracked `.import`/`.uid` files for other
  systems; those were removed so only this ticket's files remain untracked.
