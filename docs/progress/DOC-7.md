# DOC-7 — top-level docs sync

## Done

- **README.md**
  - Added a "Typing mode" section: what it is (segments, glyph shots, words,
    combos), how to start it (TYPE PEW row / `T` on the title run options panel,
    `--typepew`), and where it lives (`src/typing/`, `data/typing/segments/`, the
    sibling `data/typing/` folders and `tests/typing/`), linking docs/TYPING.md.
  - Mentioned the **Neon Storm** field in the "Why play again?" feature list: CPU
    MultiMesh backend everywhere plus the Forward+ GPU compute backend, pointing
    at ARCHITECTURE.md §10.
- **ARCHITECTURE.md**
  - Added a `src/typing/` row to the §2 module map (engine, director/carrier,
    defs, glyph shots, boss phase rules, approaches, lock-on view).
  - Refreshed the `src/gpu_fx/` row to match the code: CPU MultiMesh backend plus
    the `GpuFieldCompute` RenderingDevice compute backend and `FrameStats`.
  - Added `data/typing/` and `data/fusion/` rows under the content table.
  - Corrected the stale §10 "What exists now" status: `gpu_field_compute.gd`, the
    `neon_storm.glsl` compute shader and `tests/gpu_fx/test_neon_storm.gd` exist,
    and `gpu_implemented()` follows `gpu_supported()`. Everything stated was read
    from those files.
- **AGENTS.md**
  - Folder ownership table: added `src/typing/`, explicit `tests/typing/` and
    `tests/gpu_fx/` rows (the typing/GUT test-file layout is now named).
  - Added an "Art folder conventions" subsection: `assets/level1/` through
    `assets/level5/` as self-contained art sets read via `data/art/*.tres`,
    `assets/level<N>/boss_bg/` `far`/`mid`/`near` backdrops (levels 3-5 today),
    and `<key>_strip<N>.png` VFX sheets with optional `_n` normal maps.

Docs only: no source, data, asset or test file was touched. docs/TYPING.md and
docs/LEVELS.md were not edited.

## Test results

- No new test file is named by this ticket (docs-only), so there is no targeted
  `-gselect` run.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - Scripts: 263
  - Tests: 1078
  - Passing: 1077
  - Pending/risky: 1 (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    pending because this headless sandbox has no RenderingDevice — the expected
    guard, not a failure)
  - Asserts: 40530
  - Time: ~211 s
- The import pass generated untracked `.import`/`.uid` files under `assets/`,
  `src/` and `tests/`. Those are outside this ticket's lease, so they were removed
  with `git clean` and are not part of the change. No `.uid` files were needed for
  DOC-7 because it creates no `.gd` files.

## Assumptions / notes

- "Typing mode" content is described only from `src/typing/`, `data/typing/` and
  docs/TYPING.md; no behaviour claims go beyond what the code shows.
- The Neon Storm status update is limited to files visible in the repo; the
  §10 GPU verification steps and roadmap item VFX-15 were left as written.
- The whole-suite pending count is the documented headless GPU guard, so AC-002
  (whole suite passes) holds with zero failures.

## Left

- Nothing for DOC-7.
