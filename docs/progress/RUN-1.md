# RUN-1 Progress: Branching Sector Map Between Stages

## What Is Done

- **EventBus (`src/core/event_bus.gd`)**:
  - Added `route_offered(options: Array)` (core -> ui) and `route_chosen(route_id: StringName)` (ui -> core).
- **Seeded Sector Map & Route Data (`src/core/run_state.gd`)**:
  - Added `RunState.RouteNode` (an inner `Resource` with `@export` fields for `id`, `kind`, `display_name`, `description`, `column`, `row`, `level_id`, `rank_delta`, `rarity_bonus`, `rule_effects`, `next_ids`, `color`, `glyph`) and data-driven `ROUTE_ARCHETYPES` constants (`hot_sector`, `salvage_run`, `bounty_corridor`, `standard_sector`).
  - `RunState` deterministically generates a 3-column x 2-3 node branching map from `SeededRng.derive(run_seed, "sector_map")` with 2 outgoing route choices per node and no orphaned destination nodes.
  - Route effects apply cleanly:
    - **Hot Sector**: `rank_delta = +1` (fed into `RunState.sector_rank()` -> `GameWorld.begin_sector()`), `rarity_bonus = 1.5` (boosts uncommon/rare draft weights in `RunState.roll_draft()`).
    - **Salvage Run**: `capsule_drop_bonus = +0.25`, `score_mult = 0.75` (applied via `RuleSet.apply()` in `RunState.rules()`).
    - **Bounty Corridor**: `score_mult = 1.35`, `bullet_speed_mult = 1.12`.
  - Level selection per node resolves from `LevelLibrary` (choosing among levels sharing the same `order`/depth when multiple exist; with `level_1` only today, all nodes resolve to `level_1`).
- **RunController Integration (`src/core/run_controller.gd`)**:
  - Added `State.ROUTE` to the state machine (`TITLE -> PLAYING -> DRAFT -> ROUTE -> PLAYING ... -> ENDED`).
  - After a draft pick (`_on_upgrade_chosen`), `RunController` transitions to `State.ROUTE`, configures `SectorMap`, and emits `EventBus.route_offered`.
  - Loads all PWR-1 starting decks from `data/power_bar/*.tres` (`classic`, `vanguard`, `salvo`), defaulting the first run to `classic`, with `select_starting_deck(deck_id)` for deck selection.
  - Instantiates `src/ui/sector_map.tscn` into `../UI` via `get_node_or_null("../UI")` when UI is present (never added to `main.tscn`), keeping headless sims without UI working.
  - Added `RunController.autoplay_pick_route(offer)` and wired `State.ROUTE` in `_process()` so autoplay always picks the first offered route.
- **SectorMap UI (`src/ui/sector_map.gd`, `src/ui/sector_map.tscn`)**:
  - Built a full-screen overlay matching `DraftPicker`'s visual style with a procedural 3-column branching graph (`MapGraph`) and two interactive route cards (click or keys `1` / `2`).
  - Reuses existing `Bungee-Regular.ttf`, `Palette` colors, `StyleBoxFlat` cards, and procedural CanvasItem drawing; no new art keys or asset files added.
- **Tests (`tests/core/test_sector_map.gd`)**:
  - Implemented `test_map_is_seeded`, `test_route_choice_changes_rank`, and `test_autoplay_picks_first_route`.

## Test Results

- `timeout 600 tools/run_tests.sh -gselect=test_sector_map.gd`: **3/3 passed** (41 asserts, 1.04s).
- `timeout 900 tools/run_tests.sh`: **299/299 passed** across 73 scripts (3181 asserts, 101.271s), including `tests/sim/test_run_sim.gd`, `tests/player/test_autopilot_v2.gd`, `tests/integration/test_feature_hookup.gd`, `tests/levels/test_level_one_art.gd`, and `tests/skins/test_asset_contract.gd`.

## Assumptions & Compatibility Notes

- **Draft Skip (`_on_draft_skip`)**: `tests/integration/test_feature_hookup.gd::test_run_controller_wires_draft_picker` asserts that calling `picker.skip()` transitions `RunController` immediately to `State.PLAYING` at sector 1. To preserve that existing contract without editing read-only tests, `_on_draft_skip()` commits the first available route and advances straight to `PLAYING`, while normal draft selection (`_on_upgrade_chosen`) enters `State.ROUTE` and emits `route_offered`.
- **Neutral Entry Sector**: Sector 0 starts with `active_route = null` (column 0, row 0 is `standard_sector`) so `RunSim`-based determinism tests (`test_run_sim.gd`, `test_autopilot_v2.gd`) keep identical sector 0 behavior.

## What Is Left / Follow-up Proposals

- **Title Screen Deck Picker**: `RunController` loads all PWR-1 power bars (`classic`, `vanguard`, `salvo`) and exposes `select_starting_deck(deck_id)`. A future UI ticket owning `src/ui/title_screen.gd` can add a deck selector widget that calls or signals deck selection before `start_requested`.
- **Proposed Art Keys (not added to code)**: If a future art pass skins `SectorMap`, optional keys could be `map_node_hot`, `map_node_salvage`, `map_node_bounty`, `map_node_standard`, and `map_bg_frame`.
