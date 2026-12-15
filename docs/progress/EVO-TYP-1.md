# EVO-TYP-1 — typing combat rules

## Done
- Added `src/typing/typing_combat_rules.gd` (`TypingCombatRules`, RefCounted, pure/static):
  - `pick_words(bank, n, rng)`: deterministic unique-opening-letter picks, falling back to unused words; accepts `WordBankDef`, word arrays, or a words dictionary; supports `SeededRng` and `RandomNumberGenerator`.
  - `outcome(kind, accuracy, time_s, build, options)` for `REFLECT`, `CHARGE` (stage 0-3 from `CHARGE_STAGE_TIMES`), `PRIORITY`, `CHAIN` (clamped to `MAX_CHAIN_DEPTH = 4`), `WEAKPOINT`, `BRANCH` (selected `route_option` id), and `RECOVERY` (short accessible word band), plus build element/archetype modifiers from `BUILD_MODIFIER_TABLE`.
  - `grace_typos` defaults to `DEFAULT_GRACE_TYPOS = 1` and is configurable per outcome options, with `mistakes_after_grace` and `typo_forgiven` helpers.
- Added `tests/typing/test_typing_combat_rules.gd` with the three named tests and matching `.uid` files for both new `.gd` files.
- Added the `typing_combat_rules.gd` row to the existing module map in `docs/TYPING.md` (no other changes to that file).

## Test results
- `timeout 600 tools/run_tests.sh -gselect=test_typing_combat_rules.gd`: 3/3 tests passed, 39 asserts.
- `timeout 2400 tools/run_tests.sh`: 532 scripts, 2262 tests, 2258 passing, 4 pending/risky (existing GPU/RenderingDevice and stage-3 pending tests), 0 failures.

## Left / assumptions
- No `TypingDirector` or other existing gameplay file was touched; wiring is left to EVO-TYP-2.
- Build hook accepts a dictionary (`element`/`archetype` or `_id` variants), a plain id string, or an object exposing those properties; unknown ids leave default modifiers.
- `docs/TYPING.md` remains the module-map contract satisfied by `tests/typing/test_typing_docs.gd`.
