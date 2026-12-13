# MAP-1: SectorGraph generator

## Status

Done. Pure-data, seeded branching sector map generator; no existing file was
edited and no wiring was done (a later WIRE ticket owns that).

## Files

- `src/run/sector_graph.gd` (new) — `class_name SectorGraph extends RefCounted`.
- `src/run/sector_graph.gd.uid` (new, Godot-generated).
- `tests/run/test_sector_graph.gd` (new) — the five named contract tests.
- `tests/run/test_sector_graph.gd.uid` (new, Godot-generated).
- `docs/progress/MAP-1.md` (this note).

## What the module does

`SectorGraph.generate(seed, layers = 6, width = 4)` builds the graph from a
`SeededRng` derived from the seed and salt `"sector_graph"`:

- One row per layer; every layer except the last has `width` lanes, the last has
  exactly one `BOSS` node.
- Node dictionaries are `{id, layer, lane, kind}`; ids are `"L<layer>_<lane>"`.
- Edges only join adjacent layers. Every edge is an identity edge (same lane),
  plus an optional `+1` lane tilt controlled by `DIAGONAL_CHANCE`. Because a
  source never targets a lane left of its own or past `MAX_LANE_SPAN`, routes
  cannot cross, and every non-first node has an incoming edge / every non-last
  node has an outgoing edge.
- Kind weights live in `KIND_WEIGHTS`; `MIN_ELITE_LAYER = 2` keeps elites out of
  layers 0 and 1; `MIDDLE_GUARANTEE = [SHOP, REST]` forces one shop or rest node
  on the middle layer.
- API: `nodes()`, `edges_from(id)`, `paths()` (every start-to-boss path, sorted),
  `to_dict()` and `from_dict()`. The dictionary form is JSON-safe.

## Tests

`tests/run/test_sector_graph.gd` (5 tests):

- `test_graph_is_connected_and_layered`
- `test_same_seed_same_graph`
- `test_every_path_reaches_boss`
- `test_no_elite_before_min_layer`
- `test_round_trip`

Targeted run:
`timeout 600 tools/run_tests.sh -gselect=test_sector_graph.gd`
→ 5/5 tests passed, 2943 asserts, 0 failures.

Whole suite:
`timeout 900 tools/run_tests.sh`
→ exit 0, 288 scripts, 1150 tests, 1147 passing, 3 pending
(`tests/gpu_fx/test_neon_storm.gd`, "RenderingDevice is not available" in the
headless sandbox; pre-existing and unrelated), 52016 asserts.

## Assumptions / notes

- `generate` is a static factory returning a new `SectorGraph`, matching the
  ticket's `-> SectorGraph` signature. GDScript also allows calling it through an
  instance, which returns a fresh graph rather than mutating the receiver.
- Converging into the single boss row necessarily crosses lanes beyond
  `MAX_LANE_SPAN`; the lane-distance bound is enforced only on multi-node
  (branching) rows. This is not an edge crossing.
- The import pass run by `tools/run_tests.sh` regenerated `.uid` files and
  untracked `.import` metadata for pre-existing assets; those are tool side
  effects, not edits made by this ticket. No tracked file outside the lease was
  changed.

## Left for the WIRE ticket

- Consume `SectorGraph` from `RunState` / `RunController` and the route UI;
  MAP-1 deliberately does not edit scenes, autoloads, `project.godot`, or
  `src/ui/sector_map.gd`.
