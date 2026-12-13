# DOC-9: adding-content contributor guide

## Done

- Added `docs/ADDING_CONTENT.md`, one step-by-step recipe per content kind,
  derived from the real scripts, example `.tres` files and tests:
  - new enemy (`data/enemies`, `EnemyDef`, `MoveDef`, `PatternDef`,
    `DropTable`, sprite keys and `docs/ASSET_CONTRACT.md`);
  - new upgrade (`data/upgrades`, `RuleSet.DEFAULTS`, multiply keys, tags);
  - new run modifier (`data/modifiers`, one-sector patch, seeded assignment);
  - new fusion recipe (`data/fusion/recipes`, unique essence pairs, codex
    grid reflow);
  - new weapon (`data/weapons`, the granting upgrade card, the
    `card_icon_<id>` alias in `data/art/level1_keys.tres`);
  - new typing word bank (`data/typing/words`, the thresholds in
    `tests/typing/test_word_banks.gd`);
  - new stage wave (`WaveDef`/`StageDef`, stage lint and boss-time rules).
- Each recipe lists the files to create, the fields that matter with the
  defaults/enums/ranges the code defines, the real tests that fail on bad data,
  and the gotchas seen in this repo (sprite keys must be documented, new
  upgrades shift autopilot draft pools, the typing bank test has a fixed path
  list, existing tests are never edited to fit content).
- Checked every fixed path and every `file::test_function` named in the new
  document against the worktree: no missing file and no missing test function.
- No data, assets, source, or existing test files were changed. No new `.gd`
  file was created, so there is no new `.uid` to keep.

## Test results seen

- Whole suite before writing the doc:
  `timeout 900 tools/run_tests.sh`
  -> 278 scripts, 1126 tests, 1123 passing, 3 pending/risky, 0 failures,
  44768 asserts, 253.344 s, exit 0.
- Whole suite after writing the doc:
  `timeout 900 tools/run_tests.sh`
  -> 278 scripts, 1126 tests, 1123 passing, 3 pending/risky, 0 failures,
  44768 asserts, 242.526 s, exit 0.
- The 3 pending tests are the pre-existing
  `tests/gpu_fx/test_neon_storm.gd` cases that report
  `RenderingDevice is not available` headless. They are not new and not caused
  by this ticket.
- The import pass generated 657 untracked `.import`/`.uid` files outside this
  ticket's lease. They were removed after the run; only the two assigned docs
  remain changed.

## Left

- Nothing for DOC-9 as scoped by the deliverables and the file lease.

## Assumptions / notes

- The ticket prose contains a second "SPEC" asking for `docs/TESTING.md`, but
  the deliverables, acceptance criteria and `Files you may change` list only
  `docs/ADDING_CONTENT.md` and this note. `docs/TESTING.md` is outside the
  lease, so it was not created. If it is still wanted, it needs its own ticket
  or an amended lease.
- "Every named path exists" was read as every fixed path in backticks; paths
  with `<id>` are new-file patterns, and `file::test` names were verified
  against the actual `func test_...` declarations.
- `docs/ASSET_CONTRACT.md` is named in the guide as the file a contributor must
  update for a new sprite key; this ticket did not edit it.
- Existing tests were treated as read-only; none were edited, skipped or
  weakened.
