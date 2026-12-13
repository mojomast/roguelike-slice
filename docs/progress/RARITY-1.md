# RARITY-1: RarityRoller (standalone loot rarity selection)

## Done

- `src/pickups/rarity_roller.gd` (+ Godot-generated `.uid`): `RarityRoller`
  (`class_name`, `extends RefCounted`), no Node tree and no autoload/registration
  edits. Tiers are `Tier.COMMON, UNCOMMON, RARE, EPIC, LEGENDARY`; base weights
  live in `BASE_WEIGHTS` (60 / 25 / 10 / 4 / 1).
  - `weights_for(luck, depth) -> Dictionary` returns normalised per-tier
    probabilities keyed by `Tier`, always positive and summing to 1.0.
  - Luck moves up to `LUCK_TRANSFER` (0.30) of COMMON weight per point, capped at
    `LUCK_MAX` (2.0), into the higher tiers in proportion to their base weights.
  - Depth raises a floor under RARE/EPIC/LEGENDARY: `DEPTH_FLOOR_GAIN` (0.6) per
    depth up to `DEPTH_FLOOR_CAP` (20.0), then the set is renormalised.
  - `roll(rng, luck, depth) -> int` consumes exactly one `RandomNumberGenerator`
    number and applies pity: `pity_after` (default 12, 0 disables) consecutive
    COMMON/UNCOMMON rolls force at least `Tier.RARE`, and any RARE+ roll clears
    the streak (`pity_streak`).
  - `to_dict()` / `from_dict(dict)` round-trip the pity state
    (`pity_after`, `pity_streak`).
  - `tier_name(tier) -> String` for UI labels.
  - Tunables are consts/vars at the top of the file; time/RNG are parameters, no
    `Time`/`randomize()`/global RNG use, so tests are deterministic.
- `tests/pickups/test_rarity_roller.gd` (+ `.uid`) with exactly the named tests:
  - `test_weights_respect_luck`
  - `test_pity_counter_guarantees_rare`
  - `test_roll_is_deterministic_for_seed`
  - `test_weights_sum_to_one`

## Test results

- Named file: `timeout 600 tools/run_tests.sh -gselect=test_rarity_roller.gd`
  - 1 script, 4 tests, 4 passing, 0 failing, 209 asserts, 0.43 s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 288 scripts, 1149 tests, 1146 passing, 0 failing, 3 pending (the existing
    Neon Storm GPU tests report "RenderingDevice is not available" in this
    headless sandbox), 49282 asserts, 464.69 s, exit code 0.
  - `test_results/junit.xml` reports `failures="0"`.

## Left / assumptions

- Nothing left for this ticket. Wiring the roller into capsule drops, the draft
  or UI is out of lease for RARITY-1 and belongs to the follow-up WIRE ticket.
- Assumption: `luck` is a plain scalar where 1.0 is one strong luck step and
  2.0 is the cap; callers may pass any float and it is clamped.
- Assumption: `depth` is a whole-sector/floor counter starting at 0; 0 means no
  depth floor, matching a first sector.
- Assumption: the pity streak counts only COMMON/UNCOMMON rolls, and a forced
  pity RARE also resets the streak (it is a RARE+ roll).
- Ran with only the listed files. The import pass left untracked `.import`/`.uid`
  files for unrelated assets in the working tree, as it does for every test run;
  none are edited or staged by this ticket, and they are not in `git diff HEAD`.
