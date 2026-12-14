# BAL-TOOL-B-R3: campaign and economy measurement tool

## Done

- `tools/campaign_report_lib.gd` (`class_name CampaignReportLib`): pure static
  helpers for CLI parsing (`--seeds`, `--sectors`, `--policy`), the independent
  seeded policy RNG and choice, and the sector, shop-economy and pick tables
  plus Markdown rendering. No game resource or scene-tree dependency.
- `tools/campaign_report.gd`: headless SceneTree tool that plays campaigns
  through the same `GameWorld` / `RunState` / `RunMeta` flow a run uses, with
  `RunFlowHelpers.level_for_sector`, route modifiers, relics, the draft, loot
  scrap and the shop/boon stops. Game scripts are loaded at run time like the
  other `-s` tools so the project's autoload globals exist when they compile.
- `tests/tools/test_campaign_report_lib.gd` with exactly the four named tests.
- `.uid` files for all three new scripts.
- No `src/` gameplay change, no data file change and no new sprite key, so
  `docs/ASSET_CONTRACT.md` does not need an edit.

## Command

```sh
timeout 900 godot --headless --path . -s tools/campaign_report.gd -- \
  --seeds=0-1 --sectors=1-5 --policy=random
```

Also implemented and exercised: `--sectors=1-3` (and any `1-N`), and
`--policy=first|greedy_cost`. The full seeds 0-1 run fits well inside the budget
(under a minute), so the per-sector fallback was not needed for the final data
but is available.

## Real output: seeds 0-1, sectors 1-5, random policy

Run time: 57.5 s wall clock (2 campaigns).

```markdown
# Campaign report

Policy: `random` · Seeds: 0,1 · Sectors: 1-5

Campaigns: 2 played, 1 won (50.00%)

## Sectors

| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 2 | 2 | 100.00% | 175.47 | 0.50 |
| 2 | 2 | 2 | 100.00% | 107.29 | 0.50 |
| 3 | 2 | 2 | 100.00% | 128.28 | 0.50 |
| 4 | 2 | 2 | 100.00% | 173.14 | 0.00 |
| 5 | 2 | 1 | 50.00% | 132.12 | 1.00 |

## Shop economy

| Sector | Attempts | Mean scrap earned | Mean scrap spent | Mean unspent at shop entry |
|---:|---:|---:|---:|---:|
| 1 | 2 | 297.50 | 0.00 | 0.00 |
| 2 | 2 | 210.00 | 6.00 | 295.00 |
| 3 | 2 | 374.50 | 8.00 | 512.00 |
| 4 | 2 | 509.00 | 10.00 | 931.00 |
| 5 | 2 | 583.00 | 0.00 | 0.00 |

## Pick table

| Id | Offered | Picked | Pick rate | Win rate when picked | Overall win rate |
|---|---:|---:|---:|---:|---:|
| combo_keeper | 3 | 1 | 33.33% | 0.00% | 50.00% |
| essence_amp | 2 | 1 | 50.00% | 0.00% | 50.00% |
| bounce_cursor | 2 | 0 | 0.00% | 0.00% | 50.00% |
| scrap_windfall | 2 | 0 | 0.00% | 0.00% | 50.00% |
| bullet_eater | 1 | 1 | 100.00% | 0.00% | 50.00% |
| bulwark | 1 | 1 | 100.00% | 0.00% | 50.00% |
| capsule_magnet | 1 | 1 | 100.00% | 0.00% | 50.00% |
| cel_shade | 1 | 1 | 100.00% | 100.00% | 50.00% |
| chain_lens | 1 | 1 | 100.00% | 100.00% | 50.00% |
| fast_forward | 1 | 1 | 100.00% | 0.00% | 50.00% |
| forge_heat | 1 | 1 | 100.00% | 0.00% | 50.00% |
| long_haul | 1 | 1 | 100.00% | 100.00% | 50.00% |
| overcharger | 1 | 1 | 100.00% | 0.00% | 50.00% |
| pocket_shield | 1 | 1 | 100.00% | 100.00% | 50.00% |
| quick_study | 1 | 1 | 100.00% | 100.00% | 50.00% |
| scatter_rounds | 1 | 1 | 100.00% | 100.00% | 50.00% |
| second_wind | 1 | 1 | 100.00% | 0.00% | 50.00% |
| thrifty_buys | 1 | 1 | 100.00% | 100.00% | 50.00% |
| titan_hunt | 1 | 1 | 100.00% | 100.00% | 50.00% |
| transfusion | 1 | 1 | 100.00% | 100.00% | 50.00% |
| arcade_combo | 1 | 0 | 0.00% | 0.00% | 50.00% |
| blood_pact | 1 | 0 | 0.00% | 0.00% | 50.00% |
| blood_rush | 1 | 0 | 0.00% | 0.00% | 50.00% |
| bullet_time | 1 | 0 | 0.00% | 0.00% | 50.00% |
| capsule_rain | 1 | 0 | 0.00% | 0.00% | 50.00% |
| fever_chain | 1 | 0 | 0.00% | 0.00% | 50.00% |
| forge_temper | 1 | 0 | 0.00% | 0.00% | 50.00% |
| frenzy | 1 | 0 | 0.00% | 0.00% | 50.00% |
| helix_coil | 1 | 0 | 0.00% | 0.00% | 50.00% |
| hemo_lance | 1 | 0 | 0.00% | 0.00% | 50.00% |
| hull_patch | 1 | 0 | 0.00% | 0.00% | 50.00% |
| ink_lance | 1 | 0 | 0.00% | 0.00% | 50.00% |
| ink_overdrive | 1 | 0 | 0.00% | 0.00% | 50.00% |
| neon_grid | 1 | 0 | 0.00% | 0.00% | 50.00% |
| overflow_bank | 1 | 0 | 0.00% | 0.00% | 50.00% |
| pulse_drive | 1 | 0 | 0.00% | 0.00% | 50.00% |
| rail_driver | 1 | 0 | 0.00% | 0.00% | 50.00% |
| shield_tax | 1 | 0 | 0.00% | 0.00% | 50.00% |
| slim_frame | 1 | 0 | 0.00% | 0.00% | 50.00% |
| steady_hands | 1 | 0 | 0.00% | 0.00% | 50.00% |
| steam_pressure | 1 | 0 | 0.00% | 0.00% | 50.00% |
| wave_shot | 1 | 0 | 0.00% | 0.00% | 50.00% |
| wide_beam | 1 | 0 | 0.00% | 0.00% | 50.00% |
```

Observations from this sample (not tuning advice): both seeds cleared sectors
1-4; seed 0 died in sector 5 and seed 1 won. Loot plus clear bonuses leave far
more scrap than the one shop purchase per visit costs, so the measured unspent
wallet climbs every sector in this small sample.

## Test results (all run individually, full suite deliberately not run)

All exit code 0.

- `timeout 600 tools/run_tests.sh -gselect=test_campaign_report_lib.gd`
  - 1 script, 4 tests, 4 passing, 35 asserts.
- `test_tool_scripts_smoke.gd` - 5 tests, 5 passing, 16 asserts.
- `test_five_level_sim.gd` - 3 tests, 3 passing, 3 asserts (27.3 s).
- `test_run_sim.gd` - 3 tests, 3 passing, 7 asserts (14.8 s).
- `test_asset_contract.gd` - 4 tests, 4 passing, 456 asserts.
- `test_level_one_art.gd` - 16 tests, 16 passing, 530 asserts.
- Neighbouring tools tests: `test_balance_report.gd` 4/4 (15 asserts),
  `test_content_report.gd` 3/3 (19), `test_modules_doc.gd` 1/1 (120),
  `test_sim_sweep_lib.gd` 4/4 (18).

Determinism probe: the same command for `--seeds=0 --sectors=1-2` twice produced
byte-identical output (`diff` clean).

## Assumptions

- Sectors are 1-based and `--sectors` must start at 1 so the measured chain is
  the same draft/shop/scrap flow a fresh run plays. `--sectors=1-3` stops after
  sector 3 and a clear of sector 3 counts as a campaign win for that mode.
- Event schema (recorded by the tool, summarised by the lib) is documented at
  the top of `tools/campaign_report_lib.gd`.
- Loot is enabled exactly like `RunController._on_loot_kill` so sector "earned"
  includes kill scrap plus the clear bonus. Interest at shop close is not
  labelled as sector income; it is already in the next sector's starting
  wallet.
- Shop spend and shop-entry wallet are attributed to the sector the shop leads
  into; earned scrap is attributed to the sector just cleared.
- The policy makes one purchase per shop visit, the same single-purchase shape
  `RunMeta.resolve` / the bot uses, but the item is chosen by the policy.
- Policy picks: `first` takes the first option, `random` draws from the policy
  RNG, `greedy_cost` takes the highest score (highest price in a shop, highest
  rarity for drafts/boons, highest route rank bonus).
- The policy RNG is derived from the run seed and never consumes the game RNG,
  so a seed reproduces both the run and the decisions.

## Left

Nothing for this ticket. Changes are uncommitted for the launcher
(`git diff HEAD` plus the assigned new files); the import pass's untracked
`.import` files under `assets/` are environment artifacts, not edits, and were
left alone.
