# DOC-10 progress

## Done

- Wrote `docs/GLOSSARY.md`, one alphabetical glossary of the game's own terms.
  Every entry is one to three sentences and names the file or data folder where
  the term is defined, derived from the real source and data (not chat history).
- Covered every term the ticket listed: essence, fusion, Fusion Core, fusion
  recipe, Codex, power bar, deck, option, Pew Pressure (pressure), Daily Run,
  Type Pew, typing segment, sector, level/stage/track, boss warning, mid-boss,
  rank, graze, medal chain, blood meter, Neon Storm, skin, art key, alias,
  contract key, autopilot and balance report.
- Checked every repo-relative path named in the glossary with a script; all
  exist under `src/`, `data/`, `docs/`, `tests/` or `tools/`.
- Did not edit any other document, source file, data file, test or asset. No
  `.tscn` or `.tres` was touched.

## Test results

- Ran the whole suite once: `timeout 900 tools/run_tests.sh`.
- Result: 278 scripts, 1126 tests, 1123 passing, 3 pending/risky, 44768 asserts,
  304.385 s. The 3 pending tests are `tests/gpu_fx/test_neon_storm.gd`, each
  pending because `RenderingDevice is not available` in the headless run.
- Godot reported 81 leaked ObjectDB instances and 8 resources still in use at
  exit after a successful run, matching existing behaviour described in other
  progress notes.

## Left

- Nothing in the DOC-10 contract. The separate prose recipes in the ticket text
  for `docs/ADDING_CONTENT.md` and `docs/TESTING.md` are outside the listed
  deliverables and file lease, so they were not written here.

## Assumptions

- The deliverable list is authoritative: `docs/GLOSSARY.md` plus this progress
  note. `docs/ADDING_CONTENT.md` and `docs/TESTING.md` were not created because
  they are not in the assigned files and the ticket says to change only those.
- The glossary names source/data locations rather than restating every tunable;
  the files themselves remain the source of truth, as the glossary says.
