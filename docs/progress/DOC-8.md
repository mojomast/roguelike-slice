# DOC-8: contributor testing guide

## Done

- Wrote `docs/TESTING.md` for contributors:
  - running the whole suite and one file on Linux/macOS (`tools/run_tests.sh`)
    and Windows (`tools/run_tests.bat`, `tools/run_tests.ps1`), including the
    `-gselect=test_run_sim.gd` form and the automatic import pass;
  - one line for each real `tests/` subfolder (25 folders, derived from the
    checkout);
  - the shared helpers `tests/helpers/run_sim.gd` and
    `tests/vfx/vfx_test_util.gd`, with when to use each;
  - conventions from the existing suite: `extends GutTest`, behaviour-named
    tests, `add_child_autofree`, `watch_signals(EventBus)`, seeded fixed-step
    runs, `SEED_COUNT` guards and their `MAX_TICKS`/wall-clock budgeting, and
    headless/no-GPU rules;
  - what a `pending` test is and why the headless run reports three
    RenderingDevice-gated Neon Storm tests as pending;
  - copied data-lint and Autopilot guard examples from
    `tests/levels/test_stage_data_lint.gd` and
    `tests/sim/test_level3_autopilot.gd`;
  - the rule that existing tests are read-only and are not edited to make new
    content pass.
- Verified every named file and command in the document exists in the checkout
  (or is created by the documented command, such as
  `test_results/junit.xml`).

## Files changed

- `docs/TESTING.md` (new)
- `docs/progress/DOC-8.md` (this note)

## Tests run

- `timeout 900 tools/run_tests.sh` (whole suite, final run on the finished
  workspace):
  - exit code `0`
  - scripts: `278`
  - tests: `1126`
  - passing: `1123`
  - risky/pending: `3`
  - asserts: `44768`
  - time: `234.221s`
- The three pending tests are the documented environment guard in
  `tests/gpu_fx/test_neon_storm.gd`: headless has no RenderingDevice. They are
  not failures and are explained in `docs/TESTING.md`.

## Left

- Nothing. AC-001 (guide exists, named paths exist) and AC-002 (whole suite
  passes) are met.

## Assumptions

- DOC-8 is documentation-only and names no new test functions, so there is no
  ticket-specific test file to add. Verification is the existing whole suite
  plus the path check above.
- The test runner's import pass generated untracked `.import` files under
  `assets/` and `.uid` files under `src/` and `tests/ui/`; these were removed
  after the run, leaving only the assigned documentation files.
