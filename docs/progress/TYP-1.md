# TYP-1 progress

## Done
- `src/typing/typing_difficulty_def.gd`: `TypingDifficultyDef` Resource with
  every exported field from the ticket and the `MistakeRule` enum.
- `data/typing/difficulty/{super_easy,easy,medium,hard}.tres`: exact values
  from the ticket, all with `combo_tiers = [5, 10, 20, 35, 50]`.
- `src/typing/typing_engine.gd`: pure `RefCounted` typing engine with the full
  signal/API surface:
  - normalized matching (case folding, punctuation stripping),
  - first-letter locking with urgency tie-breaks and collision rejection,
  - `allow_shared_first`, target/phrase lifecycles, phrase word gating,
  - super-easy any-key mode,
  - mistake rules NONE / STEP_AFTER_N / STEP / RESET, word resets,
  - deflected keys, backspace lock release with progress kept,
  - chips/mult/combo-tier scoring and phrase bonus.
- `tests/typing/test_typing_engine.gd`: the 12 named tests, all passing.

## Test results (observed)
- `timeout 600 tools/run_tests.sh -gselect=test_typing_engine.gd`
  - 1 script, **12/12 tests passed**, 214 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 217 scripts, **831 tests, 830 passing, 1 pending**, 19861 asserts.
  - The pending test is the pre-existing GPU test
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available"), unrelated to this ticket.
  - No failures before or after.

## Assumptions
- `text(id)` and `remaining(id)` return the normalized target text (the same
  representation used for matching and scoring).
- A target's "first letter" for collision/locking is its first *remaining*
  letter, so a word resumed after backspace re-locks on that letter.
- `accuracy()` is `letters_typed / (letters_typed + mistakes_total)` and
  returns `1.0` before any input.
- `word_completed.chips` is the bonus earned by that word (not the running
  total); the running total stays in `chips`.
- Phrase words are added live but only the current word is lockable; phrase
  words are not subject to the single-target first-letter collision rejection.
- A phrase's `phrase_completed` text is its normalized words joined by spaces.

## Left / notes
- No wiring into GameWorld or input; this ticket is the self-contained engine
  only, as scoped.
- The test command's import pass creates untracked `.import`/`.uid` files in
  other folders (assets/, other src systems). They are generated artifacts,
  were not edited by this ticket, and are outside the lease; they are left in
  place rather than deleted.
