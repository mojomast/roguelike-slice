# HOOK-L3C2 progress

## Done

- Re-themed every still-identical stage 2 prefix entry in `data/stages/stage_3.tres` while keeping the wave count (48), raw stage duration (48.0 s), every prefix time/count/interval/formation/y/spacing/snake parameter, mirroring flag and formation-drop flag unchanged.
- Current main already had ten of the thirty prefix entries retimed to blood enemies, so twenty identical enemy-at-the-same-time entries remained; all twenty were replaced. The brief's "25 entries" does not match the current file, but the rule applied to every still-identical entry present on this main.
- Replacement roles:
  - `weaver` -> `eosinophil` (weaving shot fountain)
  - `carrier` -> `thrombus` (slow heavy blocker)
  - `hatch` -> `marrow_turret` (fixed turret)
  - `mine` -> `platelet_mine`
  - `sniper` -> `neutrophil` (fast aimed needles)
  - `bomber` -> `bile_spitter` (lobbed globs)
  - `shieldbearer` -> `basophil` (slow tough body)
  - `splitter` -> `dendritic_cell` (branching medium body; no blood death-spawn analogue exists)
  - `lancer` -> `prion` (small fast contact shard)
  - `stalker` -> `antibody` (homing shooter)
  - `pulsar` -> `mast_cell` (stationary ring burst)
  - `hornet` -> `sickle_cell` (fast spraying attacker)
  - `orbiter` -> `lymph_node` (stationary ring burst)
  - `sentinel` -> `clotter` (heavy ring burst)
- This also wires all eight blood enemies that were still data-only on current main: `eosinophil`, `basophil`, `lymph_node`, `prion`, `neutrophil`, `thrombus`, `mast_cell` and `dendritic_cell`.
- Removed the now-unused stage 2 enemy `ext_resource` lines from `stage_3.tres`.
- Kept the typing roster constraint: `weaver` must remain somewhere in stage 3's waves. Rather than leaving a stage 2 `weaver` at a stage 2 `weaver` time or diluting the blood-only extra stretch, the already-retimed count-one wave at 25.0 s now uses `weaver`. Stage 2 has `spinner` at that time, so no stage 2 enemy survives at the same timestamp; `clotter` remains present at 38.5 s and 47.7 s.
- Updated only the owned enemy-id pinning assertions in `tests/levels/test_level_3.gd` and added:
  - `test_stage_3_has_no_stage_2_enemy_at_the_same_time`
  - `test_stage_3_wave_times_and_counts_match_stage_2_prefix`

## Test results observed

- `timeout 600 tools/run_tests.sh -gselect=test_level_3.gd`: 8/8 tests passed, 755 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_typing_level3.gd`: 8/8 tests passed, 373 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_stage_3_hook9.gd`: 3/3 tests passed, 30 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_stage_3_hook10.gd`: 3/3 tests passed, 38 asserts.
- `timeout 600 tools/run_tests.sh -gselect=test_level3_autopilot.gd`: 3/3 tests passed, 4 asserts; seeds 0-7 survived and defeated both bosses in 30.712 s.
- `timeout 900 tools/run_tests.sh`: 253 scripts, 1051 tests, 1050 passing, 1 pending/risky, 39,484 asserts, exit 0 in 163.499 s. The pending test is the pre-existing `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`, pending because RenderingDevice is unavailable headless. Godot still prints its usual shutdown leak/resource warnings after the green run.

## Left

Nothing for this ticket.

## Assumptions

- "Path" means the wave-authored route/layout fields (`y`, spacing, formation, snake amplitude/period and mirroring), which were not changed; each enemy's own movement recipe remains data-driven by its `EnemyDef`.
- There is no blood enemy with the carrier's capsule-drop spawner behavior or the splitter's death-spawn behavior, and `data/enemies/` is outside this lease, so the closest existing blood bodies were used rather than authoring new behavior.
- Keeping the roster-pinned `weaver` in one count-one prefix wave is the least invasive way to satisfy both the typing contract and the no-same-enemy-at-the-same-time contract. It is the only stage 2 enemy id still referenced by stage 3, and it never shares a timestamp with stage 2's `weaver` waves.
