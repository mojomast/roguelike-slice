# TYP-13: typing-mode draft cards (data only)

## Done

- `src/upgrades/rule_set.gd` (additive, minimal):
  - New `# Typing mode` block in `RuleSet.DEFAULTS` with
    `typing_mult_bonus = 0.0`, `typing_chip_mult = 1.0`,
    `typing_phrase_shield = 0`, `typing_mistake_forgive = 0`,
    `typing_combo_floor = 0`.
  - `typing_chip_mult` added to `RuleSet.MULTIPLY_KEYS`; the other four keys
    keep the default add/or behaviour.
- Six `UpgradeDef` `.tres` files under `data/typing/cards/`, each tagged
  `PackedStringArray("typing")` and with a `typing_` id:
  - `typing_homerow` (Home Row, COMMON, "HR", mult +0.5, aqua)
  - `typing_ink_wells` (Ink Wells, COMMON, "IW", chips x1.25, blue)
  - `typing_backspace` (Backspace, UNCOMMON, "BK", forgive 1, pink)
  - `typing_proofreader` (Proofreader, UNCOMMON, "PR", 1 phrase shield, lime)
  - `typing_flow_state` (Flow State, RARE, "FS", combo floor 5, amber)
  - `typing_overclock` (Overclock, RARE, "OC", mult +1.0, chips x1.5, red)
  Descriptions spell out every numeric effect value.
- `tests/typing/test_typing_cards.gd` (+ Godot-generated `.uid`) with exactly
  the eight contract tests named in the ticket:
  `test_six_cards_load_as_upgrade_defs`, `test_card_ids_unique_and_prefixed`,
  `test_cards_are_tagged_typing`, `test_cards_use_only_known_rule_keys`,
  `test_new_rule_keys_have_defaults`, `test_card_effects_stack_as_documented`,
  `test_main_registry_does_not_load_typing_cards`,
  `test_descriptions_mention_their_numbers`.

No engine, director or UI code changed. The cards are not referenced by the
normal draft pool; a later ticket applies the keys and loads the typing card
folder.

## Test results

- Focused: `timeout 600 tools/run_tests.sh -gselect=test_typing_cards.gd`
  - 1 script, 8/8 tests pass, 691 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 238 scripts, 944 tests, 943 passing, 1 pending/risky, 0 failing,
    36434 asserts, 246 s.
  - The one pending test is `tests/gpu_fx/test_neon_storm.gd::
    test_impulse_semantics_match_cpu`, skipped because `RenderingDevice is not
    available` in this headless sandbox (GPU test, unrelated to this ticket).

## Assumptions / notes

- `.tres` format copied from `data/upgrades/adrenaline.tres`; `stackable`
  is left at its default (`false`) because the ticket did not specify it.
- Cards carry only the `typing` tag, so `UpgradeRegistry.load_dir()` (which
  scans `data/upgrades/`) never sees them; the test asserts that.
- The mandatory import pass generated untracked `.import`/`.uid` files for
  pre-existing assets and scripts outside this ticket's lease. They are
  generated artifacts, not edits, and are left untouched; `git diff HEAD`
  contains only the assigned files.

## Left

Nothing. All eight ACs pass; no follow-up needed inside this lease.
