# EVO-TYP-2 — typing combat wiring

## Done
- Added `TypingCombatBridge` and a small `TypingDirector` opt-in path. `metadata/typing_combat = true` enables combat rules without changing `TypingSegmentDef` or any existing segment.
- Default segments keep the original `WordBankDef.pick` fallback chain and consume the same RNG draws. The bridge is inactive for them and emits no combat outcomes.
- Combat picks exclude live opening letters and sample through `TypingCombatRules.pick_words`. Completed words emit the director's `combat_outcome` signal with word/segment/target ids, per-word accuracy and elapsed time, build ids, and the selected rule payload.
- Bank metadata maps words to REFLECT, CHARGE, PRIORITY, CHAIN, WEAKPOINT, BRANCH and RECOVERY. Segment options cover typo grace, recovery pick count, chain length and branch route. Penalised typos request RECOVERY; subsequent picks use its accessible short band.
- Current weapon id and essence come from the director's existing power bar and weapon system. Weapon/archetype aliases cover the four proof archetype ids until their runtime attachment lands.
- Added the unplaced `neon_reef_combat` segment and five themed combat banks under `data/typing/combat_words/`. Reflect and charge sets have unique opening letters within each set.
- Added exactly the four named GUT tests, the new script/test `.uid` files, and one `typing_combat_bridge.gd` module-map row in `docs/TYPING.md`.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_typing_combat_wiring.gd`: 4/4 tests passed, 380 assertions.
- `timeout 2400 tools/run_tests.sh`: 544 scripts, 2295 tests, 2291 passing, 4 pending/risky, 117817 assertions, 0 failures. The pending tests are the existing RenderingDevice GPU checks and the documented stage-3 chronology skip.
- During iteration, the expanded content assertions caught duplicate opening letters in the Crimson Vein, Cel Shock and Hive Forge reflect sets. Those entries were corrected; the immediate targeted rerun passed all 380 assertions.

## Left / assumptions
- The new segment is intentionally not attached to a level. Outcome payloads are notification/integration facts; later combat-system tickets can consume them to apply their effects.
- Archetype identity currently derives from the active weapon id and the bridge's explicit alias table; element identity comes from `WeaponDef.essence`.
- Existing pause/modal input ownership, controller-only paths, reward execution, boss handling and legacy word-pick fallbacks were not changed.
- Godot import generated unrelated untracked `.import` sidecars for pre-existing art/progress images during test runs. They were removed after the runs; only leased files remain changed.
