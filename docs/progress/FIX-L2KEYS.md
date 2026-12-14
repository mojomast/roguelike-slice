# FIX-L2KEYS progress

## Done

- `data/art/hardsurface_pixel.tres` now declares
  `fallback = neon_synthwave` (same pattern as `blood_flesh.tres` and
  `toon_cel.tres`), so keys level 2 has no file for resolve through the neon /
  level 1 art instead of drawing generated placeholders. The fallback is only
  consulted after the level 2 folders and `audition_keys` fail, so keys that
  already resolved keep their original file.
- `data/art/audition_keys.tres` gained the three boss-approach aliases
  `bg_l2b_far` -> `far`, `bg_l2b_mid` -> `mid`, `bg_l2b_near` -> `near`,
  mirroring `level1_keys.tres`. They resolve to
  `res://assets/level2/boss_bg/{far,mid,near}.png` for `hardsurface_pixel`.
- Added `tests/skins/test_level2_key_resolution.gd` with exactly the ticket's
  three tests:
  - `test_level2_placeholder_keys_now_resolve` (boss_gatekeeper_core,
    boss_dreadnought_core, hit_flash, capsule, bullet_enemy_needle)
  - `test_level2_boss_backdrop_keys_resolve_to_level2_boss_bg` (bg_l2b_*)
  - `test_level2_existing_keys_unchanged` (24-key snapshot captured from the
    unmodified tree before the edit: stage_2 enemy/boss sprite keys plus
    `bg_layer_0..2`, each compared to its main path).
- The new test file's `.uid` is kept.

No sprite key was added to data, so `docs/ASSET_CONTRACT.md` needed no change:
`bg_l2b_far/mid/near` were already documented. The two required contract tests
were run anyway (below).

## Test results (all with `timeout 600 tools/run_tests.sh -gselect=<file>`)

| Test file | Result |
|---|---|
| `test_level2_key_resolution.gd` | 3/3 passed, 77 asserts |
| `test_level2_boss_backdrop.gd` | 2/2 passed, 44 asserts |
| `test_level2_boss_poses.gd` | 4/4 passed, 81 asserts |
| `test_level_2.gd` | 4/4 passed, 139 asserts |
| `test_asset_contract.gd` | 4/4 passed, 450 asserts |
| `test_level_one_art.gd` | 16/16 passed, 512 asserts |
| `test_level_art.gd` | 9/9 passed, 41 asserts |
| `test_skins.gd` | 5/5 passed |
| `test_skin_validator.gd` | 4/4 passed |
| `test_texture_filter.gd` | 4/4 passed |
| `test_level_bullet_coverage.gd` | 4/4 passed |
| `test_level_vfx_coverage.gd` | 4/4 passed |
| `test_level3_art_coverage.gd` | 2/2 passed |
| `test_level45_art_coverage.gd` | 2/2 passed |
| `test_boss_poses_l45.gd` | 1/1 passed |
| `test_level3_boss_poses.gd` | 1/1 passed |

The full suite was not run (sandbox rule); GitHub CI is the full-suite gate.

## Assumptions / notes

- The existing key snapshot is hard-coded from the tree before the edit (see
  `EXISTING_PATHS` in the test); it is deliberately limited to the 24 keys the
  stage actually uses plus the three parallax layers.
- `hit_flash`, `capsule` and `bullet_enemy_needle` now come from the neon
  fallback at the fallback set's own scale/fit settings (levels 3-5 already
  behave this way); boss cores resolve from the level 1 extras strips.
- The import step created many untracked `.import`/`.uid` files in the
  sandbox; they were removed so the diff contains only the ticket's files.

## Left

Nothing. Named tests and the neighbouring/contract tests pass and only the
leased files are changed.
