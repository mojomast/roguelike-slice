# WIRE-KILLFEED progress

## Done
- Added `src/ui/kill_feed.gd` (class `KillFeed`, a `Control`) owning one
  `KillFeedModel`. It listens to `EventBus.enemy_destroyed`, pushes the enemy id
  upper-cased, and draws up to `KillFeedModel.MAX_ENTRIES` right-aligned lines
  with the model's fade alpha and `xN` merging. Time comes from its own process
  delta accumulated into `_clock`; it is input-transparent
  (`MOUSE_FILTER_IGNORE`) and disconnects the signal in `_exit_tree`.
- Mounted it from `src/ui/hud.gd` as child `KillFeed`. Placement is top-right
  below the lives/sector rows and blood meter, clear of the score, combo/dash
  readouts, wallet and power bar.
- Added `tests/ui/test_kill_feed_widget.gd` with the three named tests.

## Tests run and results
Each run: `timeout 600 tools/run_tests.sh -gselect=<file>`, all passed.

| Test file | Tests | Asserts |
|---|---|---|
| `test_kill_feed_widget.gd` | 3/3 | 14 |
| `test_hud.gd` | 4/4 | 7 |
| `test_hud_blood_meter.gd` | 3/3 | 12 |
| `test_hud_readability.gd` | 4/4 | 14 |
| `test_shop_hud_overlap.gd` | 3/3 | 12 |
| `test_kill_feed_model.gd` | 4/4 | 28 |
| `test_score_popups.gd` | 3/3 | 17 |
| `test_screens.gd` | 3/3 | 7 |
| `test_meta_shell.gd` | 4/4 | 63 |
| `test_asset_contract.gd` | 4/4 | 456 |
| `test_level_one_art.gd` | 16/16 | 530 |

The first run needed a project import to register the new `class_name`; an
initial `const` colour assignment was rejected by GDScript (Palette fields are
static vars, not constants) and was switched to reading `Palette.TEXT` /
`Palette.GOLD` at draw time. After that the named and neighbouring tests pass.

## Assumptions
- "Enemy display name or id upper-cased" is satisfied by the id upper-cased
  (`dart` -> `DART`), so the feed needs no data or asset lookup and cannot fail
  on a bad sprite key. No new sprite keys were added, so `docs/ASSET_CONTRACT.md`
  and the level 1 art aliases are untouched.
- The widget is purely cosmetic: no gameplay state, RNG, score or spawn changes.
- No existing tests, assets, data or other systems were modified.

## Left
- GitHub CI full suite (AC-099) is the remaining gate.
