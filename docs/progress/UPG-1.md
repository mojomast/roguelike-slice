# UPG-1: Ten more rule-benders (new rule keys)

Status: done. Ten cards ship, each key has a classic default, and the whole
suite passes.

## Spec

All new keys live in `RuleSet.DEFAULTS` with a value that leaves the current
game unchanged until its card is drafted. Behaviour is consumed only by
`PowerBar` and `PowerUpReceiver`.

| Key | Type | Default | Card | Exact behaviour |
|---|---|---|---|---|
| `cursor_wraps_back` | bool | `false` | `bounce_cursor` | The cursor reverses at either end of the bar instead of wrapping. First capsule still lands on slot 0. |
| `slot_merge` | bool | `false` | `fused_slots` | A successful buy also levels the next slot if it is not maxed and is not in the bought slot's exclusive group. The next slot gets its own exclusive-group reset. The last slot has no neighbour to merge. |
| `capsule_overflow_score` | int | `0` | `overflow_bank` | When > 0, a capsule collected while the cursor is on the last slot or while every slot is maxed banks this many points and does not advance the cursor. `PowerBar.collect` returns the points; `PowerUpReceiver` emits `overflow_scored(points)`. |
| `buy_keeps_cursor_every` | int | `0` | `thrifty_buys` | When > 0, every Nth successful buy leaves the cursor in place (default reset is skipped). |
| `start_cursor` | int | `0` | `head_start` | When > 0, setup and the end of `lose_power` place the cursor on index `start_cursor - 1` (clamped). `0` keeps the classic off-bar start. |
| `death_keeps_levels` | int | `0` | `salvage_core` | `lose_power` keeps existing levels in layout order up to N total levels (never grants levels that were not owned). `0` is the classic full wipe. |
| `cursor_skips_maxed` | bool | `false` | `smart_cursor` | Each cursor step skips maxed slots in the travel direction. If every slot is maxed the cursor stops moving. |
| `capsule_double_every` | int | `0` | `lucky_capsule` | When > 0, every Nth capsule doubles the requested step (after `cursor_step`). |
| `slot_cap_bonus` | int | `0` | `overclock_bar` | Every slot's max level gains N. Applies to fixed caps and `max_rule` caps; speed still also adds `speed_bonus`. |
| `cursor_back_on_buy` | bool | `false` | `backstep_cursor` | After a buy the cursor steps back one slot (clamped at 0) instead of resetting. |

Cursor settling precedence after a buy: `cursor_keep` (always keep) >
`buy_keeps_cursor_every` (keep on the Nth buy) > `cursor_back_on_buy` (step
back) > classic reset to `-1`.

## Cards

One `UpgradeDef` per file under `data/upgrades/`, id = file name. All are
deterministic (counters only). Rarities and tags follow the existing style;
`overflow_bank` is stackable so repeated picks increase the banked points.
Icons are aliases to shipped `mut_*` art in `data/art/level1_keys.tres`, no new
art:

| Card | Rarity | Tags | Alias |
|---|---|---|---|
| `bounce_cursor` | Common | power | `mut_ricochet` |
| `fused_slots` | Uncommon | power | `mut_chain_lightning` |
| `overflow_bank` | Common | power | `mut_score_mult` |
| `thrifty_buys` | Uncommon | power | `mut_time_slow` |
| `head_start` | Common | power | `mut_rapid_fire` |
| `salvage_core` | Uncommon | (none) | `mut_shield_regen` |
| `smart_cursor` | Common | power | `mut_crit` |
| `lucky_capsule` | Common | power | `mut_bomb_plus` |
| `overclock_bar` | Uncommon | power | `mut_overcharge` |
| `backstep_cursor` | Common | power | `mut_time_slow` |

No new card carries the `weapon` tag, so the run sims' first-draft weapon pick
still resolves to the existing weapon pool. The new cards did not break any
bot seed; no rarity/tag retuning was needed.

## Tests

`tests/upgrades/test_new_rule_keys.gd`:

- `test_every_new_key_has_a_default`
- `test_cursor_wraps_back_bounces`
- `test_slot_merge_combines_effects`
- `test_overflow_capsules_score`

Results observed:

- Targeted: `timeout 600 tools/run_tests.sh -gselect=test_new_rule_keys.gd`
  -> 1 script, 4 tests, 4 passing, 36 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 64 scripts, 250 tests, 250 passing, 2560 asserts, 60.674s. This includes
  `tests/upgrades/test_upgrade_registry.gd`, `tests/sim/test_run_sim.gd` and
  `tests/player/test_autopilot_v2.gd` (seeds 0..7 win).

## Left / follow-ups

- `PowerUpReceiver.overflow_scored(points)` is emitted but not yet connected to
  `ScoreKeeper`. Wiring it needs a ticket that owns `event_bus.gd` and
  `score_keeper.gd` (not part of UPG-1). Suggested hook: add the points in the
  receiver's owner or via a new EventBus signal, then assert the run score.
- Running the first import regenerated untracked `assets/level1/**/*.import`
  files. They were removed again so only UPG-1's assigned files remain in the
  working tree.

## Assumptions

- "Next slot" for `slot_merge` means the following index in the bar layout, not
  a wrap from the last slot to the first.
- `start_cursor` counts from `1` as the first slot, so the shipped card value
  `2` highlights the second slot (classic `MISSILE`).
- Overflow capsules are consumed as points: they still increment
  `capsules_collected` but do not move the cursor.
