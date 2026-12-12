# WPN-9: Split Beam LASER variant (data only)

## Done

- `data/weapons/split_beam.tres`: `split_beam` WeaponDef. Two thin bolts leave
  at -12 and +12 degrees from a two-bullet FAN pattern (total spread 24 deg,
  speed 980). The pattern and its `split_beam_bolt` BulletDef are inline
  sub-resources in this one file, so no new pattern/bullet data file or art key
  was needed. Each bolt does 7.5 damage, so a volley does the normal laser's
  15 damage; radius 5 and `visual_size = (44, 6)` keep each bolt thinner than
  the 16-wide laser beam. Reuses the existing `bullet_player` sprite key,
  `bullet_tracer` material and `muzzle_shot` VFX.
- `data/upgrades/split_beam.tres`: "Split Beam", UNCOMMON (rarity 1),
  **untagged** so it does not join the seeded `weapon` draft,
  `effects = { "laser_weapon": "split_beam" }`.
- `data/art/level1_keys.tres`: one alias line
  `card_icon_split_beam -> mut_wide_laser` (the ART-ICON-SB icon; MR.INDIA repointed it from mut_wide_laser).
- `tests/weapons/test_split_beam.gd` (+ Godot-generated `.uid`) with exactly:
  - `test_split_beam_loads`
  - `test_split_beam_fires_two_angled_beams`
  - `test_split_beam_card_rewires_laser_slot`

No code changes. `WeaponDef.Kind.BEAM` has no heading/angle field (the beam is
probed and drawn straight along +X), so a literal angled BEAM is not
expressible from data. Instead of editing code (out of lease), Split Beam uses
the existing data-only PROJECTILE + PatternDef path: two narrow, long bullet
quads read as thin beams and are angled +/-12 degrees. The card still rewires
the LASER slot through the existing `laser_weapon` rule key.

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_split_beam.gd`
  - 3/3 tests pass, 30 asserts.
- `tests/player/test_autopilot_v2.gd` (seeds 0..7): 3/3 pass, 12 asserts,
    40.06 s.
- `tests/sim/test_run_sim.gd` (including seed-7 weapon draft): 3/3 pass,
    7 asserts, 8.90 s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 130 scripts, 472 tests, 472 passing, 0 failing, 11712 asserts,
    58.13 s.
  - Godot still prints its usual exit-time ObjectDB/resource leak warnings;
    no test failed.

The first import generated untracked `assets/**/*.png.import` side files. They
were removed, leaving only the assigned files and the new test `.uid`.

## Assumptions / notes

- The ticket says to insert the alias directly after
  `card_icon_side_winder`, but that line does not exist in this base checkout
  (there is no `side_winder` upgrade). The alias is inserted after the last
  `card_icon_*` entry (`card_icon_scatter_rounds`) so parallel ticket edits
  stay localized; the alias was not needed by the suite itself but keeps the
  new contract key resolving from `assets/level1`.
- "Total damage about the same as the normal laser" is treated per volley:
  two 7.5-damage bolts = 15, equal to the laser's `damage` value.
- Card stays untagged so the seed-7 `require_tag("weapon")` draft is unchanged.

## Left

- Nothing outstanding for the ticket.
