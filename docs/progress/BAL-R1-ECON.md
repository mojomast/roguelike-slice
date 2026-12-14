# BAL-R1-ECON: shop economy and picks, round 1

## CORRECTION after CI: rare price kept at 32 (pinned autopilot seed)

CI on this PR failed on both OSes at `tests/player/test_autopilot_v2.gd::test_seeds_zero_to_seven_win`
(assertion text `seed 1: {...}`, `assert_eq(out.outcome, true, ...)` line 41): with
`PRICE_TABLE.rare` = 185, seed 1 of the full-run sim dies in sector 5 (`cleared` 4,
score 589237, deaths 4). Bisect, one change at a time, same test (3/3 pass = fine):

| common / uncommon / rare | depth step | test_autopilot_v2 |
|---|---:|---|
| 26 / 69 / 185 | 1.25 | FAIL (seed 1) |
| 26 / 69 / 185 | 0.35 | FAIL (seed 1) |
| 12 / 20 / 185 | 0.35 | FAIL (seed 1) |
| 26 / 69 / 100 | 0.35 | FAIL (seed 1) |
| 26 / 69 / 60 | 0.35 | FAIL (seed 1) |
| 26 / 69 / 32 | 0.35 | pass |
| **26 / 69 / 32** | **1.25** | **pass (final)** |

The rare price therefore stays at **32** (unchanged). The final change is
`PRICE_TABLE.common` 12 -> 26, `PRICE_TABLE.uncommon` 20 -> 69 and `PRICE_PER_DEPTH`
0.35 -> 1.25. The AFTER campaign tool numbers below were re-measured with these
final constants (seeds 0-3): random spent 6.50 / 14.75 / 45.50 and greedy_cost
17.25 / 29.50 / 45.50 for sectors 2 / 3 / 4, identical to the rare-185 probe, because
the one-purchase-per-shop campaign policies buy commons and uncommons. Rare prices
now scale from the old base 32 (roughly one sixth of the figures quoted in the
Target check section, which assumed 185), so the "1.5 depth-3 rare shops" ceiling is NOT met
for rares; the leftover wallet is a residual economy limitation. Raising the rare price
needs the seed-1 pin (`test_autopilot_v2.gd` line 41) to be relaxed. Tables and
rationale below describe the original 185 attempt, kept for the record.

## Done

- Measured the unchanged economy with `tools/campaign_report.gd` on fixed seeds
  0-3 with both `random` and `greedy_cost`, then repeated the same probes after
  each bounded price change.
- Kept two verified constant changes: a higher rarity price table and a steeper
  shop depth-price curve. No gameplay code or mechanics changed.
- Left every upgrade and modifier `.tres` unchanged: four campaigns do not
  provide enough per-card evidence for magnitude/rarity tuning, and the few
  repeated low-win-rate relic rows belong to unleased `RunMeta` content.
- Did not edit any test, asset, level, music, or art file.

## Method

Following the retry instruction, the sample is four fixed campaign seeds
(`0,1,2,3`), sectors 1-5, run once per policy for BEFORE and once per policy for
the final AFTER. Intermediate one-cause probes are logged below. The first
direct probes found a cold Godot class/import cache; the required
`godot --headless --path . --import` completed before the valid BEFORE runs.

Commands:

```sh
timeout 600 godot --headless --path . -s tools/campaign_report.gd -- --seeds=0-3 --policy=random --sectors=1-5
timeout 600 godot --headless --path . -s tools/campaign_report.gd -- --seeds=0-3 --policy=greedy_cost --sectors=1-5
```

The tool makes at most one purchase per shop and never rerolls. Therefore spent
is a lower bound on real player spending, and reroll affordability is assessed
from the wallet plus `ShopInventory.REROLL_BASE_COST` (5), not from a simulated
reroll. The shop leading into reported sector N uses depth N-1: the first shop
is depth 1, the sector-3 shop is depth 2, and the sector-4 shop is depth 3.
Shop-entry rows have no entry when the campaign ends before that shop, which
explains the zero rows in sectors 1 and 5.

## BEFORE: real tool output, seeds 0-3

### Random policy

Campaigns: **4 played, 3 won (75.00%)**.

| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.21 | 0.25 |
| 2 | 4 | 4 | 100.00% | 96.90 | 0.25 |
| 3 | 4 | 4 | 100.00% | 122.79 | 0.50 |
| 4 | 4 | 4 | 100.00% | 180.23 | 0.25 |
| 5 | 4 | 3 | 75.00% | 174.91 | 1.00 |

| Sector | Attempts | Mean scrap earned | Mean scrap spent | Mean unspent at shop entry |
|---:|---:|---:|---:|---:|
| 1 | 4 | 287.75 | 0.00 | 0.00 |
| 2 | 4 | 213.75 | 3.00 | 297.00 |
| 3 | 4 | 374.75 | 4.00 | 512.00 |
| 4 | 4 | 494.00 | 10.00 | 894.50 |
| 5 | 4 | 712.75 | 0.00 | 0.00 |

Pick observations are exploratory only at this sample size. `capsule_magnet`
was picked on both of its two offers but won 1/2 campaigns (50%, versus 75%
overall). `slim_frame` won 0/2 campaigns when picked; it is a relic in
`src/run/run_meta.gd`, not an assigned upgrade file. One-campaign 0% rows such
as `arc_coil`, `ink_overdrive`, `overflow_bank`, `sprint`, and `synthwave` are
not evidence of a trap card. One-offer/one-pick rows also mechanically show a
100% pick rate, so they cannot establish dominance.

### Greedy-cost policy

Campaigns: **4 played, 1 won (25.00%)**.

| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.21 | 0.25 |
| 2 | 4 | 2 | 50.00% | 80.88 | 2.00 |
| 3 | 2 | 2 | 100.00% | 118.53 | 0.50 |
| 4 | 2 | 1 | 50.00% | 137.81 | 0.50 |
| 5 | 1 | 1 | 100.00% | 155.78 | 0.00 |

| Sector | Attempts | Mean scrap earned | Mean scrap spent | Mean unspent at shop entry |
|---:|---:|---:|---:|---:|
| 1 | 4 | 287.75 | 0.00 | 0.00 |
| 2 | 4 | 194.75 | 5.00 | 260.00 |
| 3 | 2 | 401.50 | 8.00 | 516.00 |
| 4 | 2 | 436.50 | 10.00 | 931.00 |
| 5 | 1 | 757.00 | 0.00 | 0.00 |

`chain_lens` was picked on all three offers and won 0/3 campaigns, but it is an
unleased relic rather than an upgrade `.tres`. Every assigned upgrade picked by
this policy had only one campaign behind its win-rate row. No magnitude or
rarity change is justified by those rows.

## Diagnosis, changed values, and probe history

The old base prices were common/uncommon/rare **12/20/32**. The lower first-shop
wallet (260 under greedy-cost) could buy more than eight base-price rares. The
old depth-3 rare price was 54, so the sector-4 entry wallets of 894.50/931 were
about **16.6/17.2 rare shops**, well above the requested 1.5. Upgrade resources
have no per-card price or weight field: rarity selects one of three global
prices and weights (6/3/1). Per-card data therefore cannot repair this
economy-wide ratio, which is why the leased economy constants were necessary.

| File / knob | Old | New | Reason |
|---|---:|---:|---|
| `src/run/scrap_economy.gd` `PRICE_TABLE.common` | 12 | 26 | Increase common spending while keeping the no-loot 36-scrap shop wiring purchase affordable. |
| same, `PRICE_TABLE.uncommon` | 20 | 69 | Give the middle tier a meaningful price; sector-2 direct price is exactly the pinned test wallet of 90. |
| same, `PRICE_TABLE.rare` | 32 | 185 | First-shop rare + one reroll costs 190, affordable from both measured wallets (297/260). |
| `src/run/shop_inventory.gd` `PRICE_PER_DEPTH` | 0.35 | 1.25 | Later rare prices become 416 at depth 2 and 648 at depth 3, matching one rare plus a reroll instead of a huge persistent pile. |

`SECTOR_PRICE_MULTIPLIERS`, `REROLL_*`, `REFUND_RATE`, all upgrade values, and
all modifier values are unchanged. No old numeric price is pinned literally by
`tests/run/test_scrap_economy.gd`; its assertions compare against the constants
relationally. The old values are listed above as requested.

### Pinned-test constraint found during tuning

The first candidate used uncommon **135**. The read-only
`tests/run/test_scrap_economy.gd::test_state_round_trip` failed the exact
assertion **"buying an affordable id succeeds"** at line 107. That test earns
90 scrap and buys an uncommon in sector 2. The old uncommon base price 20
resolved to **26**; candidate 135 resolved to **176**, so the purchase failed.
The follow-on failures were the expected empty owned-id snapshot/refund rows,
not independent defects. The test was not edited. Uncommon was reduced to
**69**, which resolves to **90** and makes the exact-wallet purchase succeed;
the rerun passed 5/5 tests with 63 asserts. The final base table is therefore
**26/69/185**, not 26/135/185.

### One-cause probe log

All rows below use the same seeds 0-3. `S2/S3/S4 spent` are mean scrap spent in
the reported shop sectors; `S4 entry` is mean unspent at shop entry. Every
probe preserved the BEFORE campaign wins, sector clear counts, durations, lives
lost, offers, and picks exactly, so only economy rows are repeated here.

| Probe | Policy | S2/S3/S4 spent | S4 entry | Decision |
|---|---|---:|---:|---|
| BEFORE 12/20/32, depth step 0.35 | random | 3.00 / 4.00 / 10.00 | 894.50 | Baseline. |
| BEFORE | greedy_cost | 5.00 / 8.00 / 10.00 | 931.00 | Baseline. |
| Price table 26/69/185 only | random | 6.50 / 8.75 / 22.00 | 885.00 | More spending, no regression; keep and tune depth separately. |
| Price table only | greedy_cost | 17.25 / 17.50 / 22.00 | 912.00 | Keep. |
| Depth step 1.0 | random | 6.50 / 13.00 / 39.00 | 876.50 | Improved, but S4 entry was still 1.58 depth-3 rare shops. |
| Depth step 1.0 | greedy_cost | 17.25 / 26.00 / 39.00 | 895.00 | Still 1.61 shops; refine to 1.25. |
| FINAL depth step 1.25 | random | 6.50 / 14.75 / 45.50 | 873.00 | 1.35 depth-3 rare shops; keep. |
| FINAL | greedy_cost | 17.25 / 29.50 / 45.50 | 888.00 | 1.37 depth-3 rare shops; keep. |

## AFTER: real tool output, seeds 0-3

### Random policy

Campaigns: **4 played, 3 won (75.00%)**, unchanged from BEFORE.

| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.21 | 0.25 |
| 2 | 4 | 4 | 100.00% | 96.90 | 0.25 |
| 3 | 4 | 4 | 100.00% | 122.79 | 0.50 |
| 4 | 4 | 4 | 100.00% | 180.23 | 0.25 |
| 5 | 4 | 3 | 75.00% | 174.91 | 1.00 |

| Sector | Attempts | Mean scrap earned | Mean scrap spent | Mean unspent at shop entry |
|---:|---:|---:|---:|---:|
| 1 | 4 | 287.75 | 0.00 | 0.00 |
| 2 | 4 | 213.75 | 6.50 | 297.00 |
| 3 | 4 | 374.75 | 14.75 | 512.00 |
| 4 | 4 | 494.00 | 45.50 | 873.00 |
| 5 | 4 | 712.75 | 0.00 | 0.00 |

The pick table was row-for-row identical to BEFORE. In particular, no new card
became dominant or useless in this sample.

### Greedy-cost policy

Campaigns: **4 played, 1 won (25.00%)**, unchanged from BEFORE.

| Sector | Attempts | Cleared | Clear rate | Mean length (s) | Mean lives lost |
|---:|---:|---:|---:|---:|---:|
| 1 | 4 | 4 | 100.00% | 175.21 | 0.25 |
| 2 | 4 | 2 | 50.00% | 80.88 | 2.00 |
| 3 | 2 | 2 | 100.00% | 118.53 | 0.50 |
| 4 | 2 | 1 | 50.00% | 137.81 | 0.50 |
| 5 | 1 | 1 | 100.00% | 155.78 | 0.00 |

| Sector | Attempts | Mean scrap earned | Mean scrap spent | Mean unspent at shop entry |
|---:|---:|---:|---:|---:|
| 1 | 4 | 287.75 | 0.00 | 0.00 |
| 2 | 4 | 194.75 | 17.25 | 260.00 |
| 3 | 2 | 401.50 | 29.50 | 516.00 |
| 4 | 2 | 436.50 | 45.50 | 888.00 |
| 5 | 1 | 757.00 | 0.00 | 0.00 |

The pick table was row-for-row identical to BEFORE.

### Target check

- First shop: rare + one reroll is **190**, within both 297/260 wallets. Two
  commons are **52**. Commons remain cheaper than the ideal equivalent-rare
  budget because the no-loot shop wiring path has only 36 scrap; increasing the
  common base beyond 36 would break that read-only purchase contract. This is a
  residual economy limitation, not a claim that every target was met.
- Sector-3 shop: a depth-2 rare is **416** (421 with a reroll), fitting the
  512/516 entry wallets with less than one quarter of a rare shop left over.
- Sector-4 shop: a depth-3 rare is **648**. Entry wallets are **1.35/1.37**
  rare shops, below the 1.5-shop ceiling. Mean spent rose from 10.00 to 45.50
  under both policies.
- No sector outcome regressed: campaign wins, per-sector clear counts, mean
  lengths, mean lives lost, offers, and picks are exactly unchanged. The low
  greedy-cost sector-2 clear rate and short sector-2/3 durations are pre-existing
  BEFORE results, not regressions introduced by this economy-only change.

## Test results

Every file was run separately as
`timeout 600 tools/run_tests.sh -gselect=<file>.gd`; the full GUT suite was not
run in this sandbox. **35 scripts, 148 tests, 148 passing, 13,544 asserts.**
Every command exited 0.

| File | Passing tests | Asserts |
|---|---:|---:|
| `test_scrap_economy.gd` | 5/5 | 63 |
| `test_shop_inventory.gd` | 4/4 | 30 |
| `test_run_loop_wiring.gd` | 7/7 | 84 |
| `test_modifiers_x1.gd` | 3/3 | 118 |
| `test_run_arcade_wiring.gd` | 11/11 | 57 |
| `test_intensity_curve.gd` | 4/4 | 1035 |
| `test_achievement_tracker.gd` | 3/3 | 25 |
| `test_blood_modifiers.gd` | 3/3 | 29 |
| `test_side_objectives.gd` | 4/4 | 32 |
| `test_modifiers_l23.gd` | 3/3 | 124 |
| `test_blood_milestones.gd` | 3/3 | 15 |
| `test_modifiers_l45.gd` | 3/3 | 89 |
| `test_event_library.gd` | 4/4 | 1516 |
| `test_loadout_presets.gd` | 4/4 | 38 |
| `test_sector_graph.gd` | 5/5 | 2943 |
| `test_ghost_trail.gd` | 4/4 | 184 |
| `test_endless_director.gd` | 4/4 | 1602 |
| `test_modifiers_l1.gd` | 3/3 | 114 |
| `test_sector_modifiers.gd` | 3/3 | 1160 |
| `test_modifiers_b35.gd` | 3/3 | 24 |
| `test_continue_rules.gd` | 4/4 | 34 |
| `test_extend_rules.gd` | 4/4 | 38 |
| `test_endless_pool.gd` | 5/5 | 136 |
| `test_modifiers_b39.gd` | 3/3 | 24 |
| `test_checkpoint_planner.gd` | 4/4 | 28 |
| `test_bomb_drops.gd` | 3/3 | 18 |
| `test_modifiers_x2.gd` | 3/3 | 83 |
| `test_bonus_stage_rules.gd` | 4/4 | 29 |
| `test_modifiers_b41.gd` | 3/3 | 30 |
| `test_upgrade_registry.gd` | 3/3 | 458 |
| `test_shop_hud_overlap.gd` | 3/3 | 12 |
| `test_meta_group_wire.gd` | 3/3 | 55 |
| `test_upgrade_data_lint.gd` | 3/3 | 1307 |
| `test_asset_contract.gd` | 4/4 | 968 |
| `test_level_one_art.gd` | 16/16 | 1042 |

`test_run_loop_wiring.gd` and `test_run_arcade_wiring.gd` print pre-existing
`TrackArt.drain` / `grab_focus` engine errors during teardown but exit 0 with
all tests passing; no assertion fails. There are no direct `tests/sim` or
`tests/levels` references to `RunMeta`, `ScrapEconomy`, `ShopInventory`, scrap,
or shop pricing, so no additional sim/level file reads the changed code. The
campaign probes above exercise all five levels through the changed shop path.

## Left, assumptions, and limits

- Four campaigns cannot validate the requested per-card dominance/trap
  thresholds. No upgrade or modifier `.tres` was changed without repeated
  evidence. A larger seeded sample remains necessary for card-specific tuning.
- `campaign_report` does not measure dead-air intervals or boss-specific
  defeats, and no level/stage files are in this lease. Those goals were not
  tuned here. The short greedy-cost sector durations are a pre-existing policy
  outcome and should be investigated separately.
- Full-suite GitHub CI on Ubuntu and Windows remains the final gate. Changes
  are intentionally uncommitted for the launcher.
