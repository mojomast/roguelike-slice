# OPT-1 progress: seek option formation

## Done
- `OptionTrail` now recognises `option_formation == "seek"` without adding it to
  `FORMATION_ORDER`, so the manual trail -> orbit -> fixed -> spread cycle is unchanged.
- While seeking, each option picks the nearest live enemy (from `world.enemies`) within
  `SEEK_RADIUS`, drifts at the capped `SEEK_SPEED` toward a `SEEK_STANDOFF` point around
  that enemy, and is clamped to `SEEK_LEASH` from the ship. With no target in range it
  eases back to its normal trail slot at `SEEK_RETURN_SPEED`. All tunables are consts at
  the top of `src/player/option_trail.gd`.
- Seeking options keep the classic forward shot (`option_angles()` returns zero), so they
  still fire as usual.
- Added `data/upgrades/seeker_drones.tres` (Rare, `option` tag, glyph `SK`,
  `effects = { "option_formation": "seek" }`).
- Added one `card_icon_seeker_drones` alias to `data/art/level1_keys.tres`, directly after
  `card_icon_tractor_beam`, reusing `mut_extra_option`.
- Added `tests/player/test_option_seek.gd` with the three named contract tests.

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_option_seek.gd`
  - 1 script, 3 tests, 3 passing, 18 asserts.
- `timeout 900 tools/run_tests.sh`
  - 93 scripts, 355 tests, 355 passing, 4431 asserts, 202.3 s.
- The only runtime noise is the pre-existing GUT "42 ObjectDB instances leaked at exit"
  warning, which also appears without this change.

## Left
- Nothing for OPT-1. `RuleSet.DEFAULTS` already carried the `option_formation` key, so no
  shared-contract edit was needed.

## Assumptions
- "Nearest enemy within a radius" is measured from each option's current position; the
  stand-off/leash are measured from the enemy and the ship respectively.
- `seek` is a rule-driven formation only (not in the manual hold-to-cycle list) so existing
  cycle behaviour stays byte-for-byte the same.
- Speeds (`SEEK_SPEED = 340`, `SEEK_RETURN_SPEED = 240`) and the radii/stand-off/leash
  (260 / 90 / 220) are the exported-as-const tunables requested by the ticket.
