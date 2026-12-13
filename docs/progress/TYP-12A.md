# TYP-12A: typing-mode combo reward table

## Done

- Added `TypingRewardDef` (`src/typing/typing_reward_def.gd`): `Kind` enum
  (`BANNER`, `SHIELD`, `ABILITY`, `MULT_BOOST`) plus `tier`, `banner` and
  `rewards: Array[Dictionary]` where each entry is
  `{"kind": Kind, "amount": int, "ability": StringName}`.
- Added the five tier resources under `data/typing/rewards/`:
  - tier 1 `WARM`: BANNER
  - tier 2 `HOT`: SHIELD 1, ABILITY `mend`
  - tier 3 `BLAZING`: ABILITY `purge`, ABILITY `slow`
  - tier 4 `INFERNO`: ABILITY `lance`, SHIELD 1
  - tier 5 `TRANSCENDENT`: ABILITY `surge`, ABILITY `echo`, MULT_BOOST 25
- Added `TypingRewards` (`src/typing/typing_rewards.gd`): `load_table()` loads
  the resources via `ResourceDirectory` and sorts by `tier`; `reset()`;
  `on_tier_changed(old, new)` grants each newly crossed, not-yet-granted tier
  once and grants nothing on a drop/hold; `granted_tiers()`; `ability_words()`
  returns the unique ABILITY words in table order.
- Added `tests/typing/test_typing_rewards.gd` with exactly the seven named
  tests.

No gameplay/world wiring: applying rewards is a later ticket, as specified.
`TypingRewardDef` also carries no `id` field because the tier number is the
stable key and `ResourceDirectory.load_all()` order is re-sorted by tier.

## Tests run

- `timeout 600 tools/run_tests.sh -gselect=test_typing_rewards.gd`
  - 1 script, 7/7 tests passed, 75 asserts.
- `timeout 900 tools/run_tests.sh`
  - 226 scripts, 871 tests, 870 passing, 1 pending
    (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
    pending because headless has no RenderingDevice; pre-existing).
  - No failures. Baseline before this ticket was reported as 841+ passing.

## Left / assumptions

- Nothing left in this ticket.
- Reward `amount` is 0 for BANNER and ABILITY entries; only SHIELD and
  MULT_BOOST read it.
- `ability_words()` compares the bank by word text, matching the
  `WordBankDef.ability_words` contract test. All six words used by the table
  (`mend`, `purge`, `slow`, `lance`, `surge`, `echo`) exist in
  `data/typing/words/abilities.tres`.
- Running the mandated import pass created untracked `.import`/`.uid` files for
  pre-existing assets and scripts; they are not part of this ticket's diff.
