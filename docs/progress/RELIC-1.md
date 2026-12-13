# RELIC-1: RelicInventory

## Done

- Added `src/upgrades/relic_inventory.gd` (`class_name RelicInventory`,
  `extends RefCounted`), a standalone, headless-safe, slot-limited passive-item
  inventory. No Node tree, no autoload, no wiring to `UpgradeRegistry`.
- Items are Dictionaries `{id, tags:Array[String], rarity}`. `id` and `tags` are
  normalized (string ids, deduped tags) on the way in so callers cannot corrupt
  inventory state later.
- API implemented as specced: `capacity` (default `DEFAULT_CAPACITY = 6`, also
  settable through the constructor), `add`, `swap`, `remove`, `has`, `items`,
  `tag_counts`, `active_synergies`, `to_dict`, `from_dict`. Small read-only
  helpers `size` and `is_full` round out the limit checks.
- `SYNERGY_TABLE` maps tier -> required count (`1 -> 2`, `2 -> 4`, `3 -> 6`).
  `active_synergies()` derives one entry `{id, tag, count, tier}` per unlocked
  tier, sorted by tag then tier for deterministic output. Synergies are never
  stored, so tag counts remain the single source of truth.
- Duplicate ids are rejected on `add` and `swap`; `from_dict` skips duplicates
  and malformed entries, keeping the first occurrence.
- Added `tests/upgrades/test_relic_inventory.gd` with exactly the named tests:
  - `test_slot_limit_and_swap`
  - `test_synergy_detection_by_tag`
  - `test_state_round_trip`
  - `test_duplicate_ids_are_rejected`

## Test results (observed)

- Focused: `timeout 600 tools/run_tests.sh -gselect=test_relic_inventory.gd`
  - 1 script, **4/4 tests passing**, **55 asserts**, ~0.42 s.
- Whole suite: `timeout 900 tools/run_tests.sh`
  - 288 scripts, **1149 tests, 1146 passing, 3 pending, 0 failing**,
    49128 asserts, ~265 s.
  - The 3 pending tests are the pre-existing `tests/gpu_fx/test_neon_storm.gd`
    cases that need a `RenderingDevice`; that is unrelated to this ticket.

## Assumptions

- `SYNERGY_TABLE` is interpreted as a generic tier -> count table for any tag
  (`2/4/6` unlock tiers `1/2/3`) rather than a per-tag allowlist, since relic
  tags are free-form and the spec says tiers are "at 2/4/6 of a tag".
- A repeated tag on a single item counts once toward that item's tag total.
- `swap` keeps the old item's slot position and fails (returning `false`) if the
  new id already belongs to a different owned relic.
- `to_dict()` includes `capacity` so a restored inventory keeps the run's slot
  limit; `from_dict()` defaults to `DEFAULT_CAPACITY` when it is absent.
- No sprite/art keys are referenced; the module is pure logic.
- No existing files were edited. The Godot import pass regenerates `.import`
  and `.uid` artifacts for pre-existing content as untracked files; only the
  four listed code/test files plus this note are intended deliverables.

## Left

- Nothing for RELIC-1. Wiring into the run/UI is out of scope for this ticket.
