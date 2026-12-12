# UPG-12: Hemoglobin and Vasodilator cards

## Done
- Added `data/upgrades/hemoglobin.tres` (Common): `capsule_magnet` +90.0 px,
  `capsule_drop_bonus` +0.08. A small, steady pickup-magnet style sustain built
  only from existing `RuleSet.DEFAULTS` keys.
- Added `data/upgrades/vasodilator.tres` (Uncommon): `fire_rate_mult` 1.2,
  `speed_bonus` +1, `damage_mult` 0.85. Faster fire and movement with a real
  damage cost, again only existing keys.
- Both cards carry no tags, so they never join the seeded weapon draft, and no
  new rule keys or code were added.
- Added card icon aliases in `data/art/level1_keys.tres` directly after
  `card_icon_ripple_laser`: `card_icon_hemoglobin` -> `mut_magnet`,
  `card_icon_vasodilator` -> `mut_thrill_seeker` (existing images).
- Added `tests/upgrades/test_blood_cards_b38.gd` (with its Godot-generated
  `.uid`) containing exactly the three named contract tests.

## Test results
- `tools/run_tests.sh -gselect=test_blood_cards_b38.gd`: 3/3 passed, 35 asserts.
- `test_autopilot_v2.gd` alone: 3/3 passed, 12 asserts (seeds 0..7 still win).
- `test_run_sim.gd` alone: 3/3 passed, 7 asserts (seed-7 weapon draft wins).
- Full suite `tools/run_tests.sh` (153 scripts): 566/566 tests passed,
  13690 asserts.

## Left
Nothing. Named tests and the whole suite pass.

## Assumptions
- The cards are deliberately untagged (`tags = PackedStringArray()`), matching
  the other data-only drafts, so the seeded weapon sweep is unaffected.
- Hemoglobin's magnet radius (90 px) is intentionally well below Tractor Beam's
  260 px to keep it a Common-grade, small boost; the drop bonus is likewise
  small (0.08 vs. Capsule Rain's 0.25).
- Running Godot in the sandbox created untracked `assets/**/*.import` engine
  artifacts; they were not authored for this ticket and are not part of the
  change.
