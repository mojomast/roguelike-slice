# ENM-V1: Level 1 enemy variants (data only)

## Done

- Added four data-only `EnemyDef` variants under `data/enemies/`. None is
  referenced by a stage yet; a later ticket wires them in.
  - `dart_swarm` -> reuses `enemy_dart`; smaller/frailer, faster sine (380 px/s,
    freq 2.0), 0.6 hp, 150 points, cyan tint.
  - `lancer_elite` -> reuses `enemy_lancer`; +100% hp (3.0), 400 points, faster
    dash (820), +25% fire rate (1.28 s) and an aimed pattern
    (`data/patterns/weaver_aimed.tres`), gold tint, larger.
  - `bomber_heavy` -> reuses `enemy_bomber`; 8.0 hp (+100%), 400 points, slower
    flight (110 px/s), slower drop (1.8 s), larger, violet tint.
  - `sniper_elite` -> reuses `enemy_sniper`; 10.0 hp (+67%), 450 points, +25%
    fire rate (1.92 s), shorter telegraph (0.65 s), larger, pink tint.
- No new sprite keys, art, patterns, stages, existing enemy data or tests were
  touched. Variants differ by `tint`, `size`, stats and pattern selection only.
- Added `tests/enemies/test_enemy_variants_l1.gd` with exactly the named tests:
  - `test_variants_load_with_documented_keys`: each variant loads, has an id
    unique among the variants and distinct from the base ids, has a display
    name, a move recipe and a sprite key documented in
    `docs/ASSET_CONTRACT.md`.
  - `test_variants_are_stronger_or_faster_than_base`: each variant reuses its
    base sprite key and is stronger/faster than the base per the spec ranges.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_enemy_variants_l1.gd`
  - 1 script, 2 tests, 2 passing, 53 asserts.
- `timeout 900 tools/run_tests.sh` (whole suite)
  - 267 scripts, 1099 tests, 1098 passing, 1 pending (risky), 42410 asserts.
  - The single pending test is the pre-existing GPU test
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    ("RenderingDevice is not available"), unrelated to this ticket.

## Left / assumptions

- Wiring variants into `data/stages/*` is intentionally out of scope (later
  ticket).
- `lancer_elite` gains a pattern because the base Lancer has none; the spec
  allows "tweaked pattern selection". `weaver_aimed` is an existing pattern,
  reused read-only.
- The test-run import pass created untracked `.import` and `.uid` artifacts
  outside this ticket's lease (for pre-existing assets/scripts). They were left
  untouched, are not in `git diff HEAD`, and the `.uid` for the new test file is
  kept.
