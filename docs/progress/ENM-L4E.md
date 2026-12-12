# ENM-L4E: level 4 toon enemies (Glue Gunner, Scribble Wisp, Origami Crane)

Status: done. Data-only enemies; none is wired into a stage, spawn table or level `.tres`.

## What is done

- `data/enemies/glue_gunner.tres` — parks (`STOP_AND_GO`) and lobs a slow two-way
  arc (`glue_gunner_shot.tres`, FAN, 2 blobs, 140 px/s, aimed) every 2.8 s.
  hp 2.5 (2.5x Dart), tinted glue-green, 200 points.
- `data/enemies/scribble_wisp.tres` — fast tight sine weave to the left
  (`velocity.x -340`, amplitude 46, frequency 2.6) and one aimed needle shot
  (`scribble_wisp_shot.tres`, SINGLE, 250 px/s) every 2.2 s. hp 1.2 (1.2x Dart),
  110 points.
- `data/enemies/origami_crane.tres` — slow gliding wave (`velocity.x -140`,
  amplitude 42, frequency 0.6), no patterns, no emitter. hp 1.0 (1x Dart),
  80 points. Loose-flock spacing is left to whatever stage later places them.
- `tests/enemies/test_level4_enemies_e.gd` — the three contract tests.

## Sprite key substitution (art not landed)

`tests/skins/test_asset_contract.gd` is read-only and `docs/ASSET_CONTRACT.md` is
outside this ticket's lease, so a brand-new sprite key would fail the contract
test. Following the ticket's fallback, `sprite_key` uses the closest existing
key today:

| Enemy | Intended key (art bee) | Key used now |
|---|---|---|
| Glue Gunner | `enemy_glue_gunner` | `enemy_clotter` (bulbous parked body) |
| Scribble Wisp | `enemy_scribble_wisp` | `enemy_plasma_cell` (tiny fast fodder) |
| Origami Crane | `enemy_origami_crane` | `enemy_weaver` (sine flyer) |

Swap each `sprite_key` back to the intended key once the art and its contract
entry land; no other data change should be needed.

## Tests run

- `timeout 600 tools/run_tests.sh -gselect=test_level4_enemies_e.gd`
  — 3 tests, 3 passing, 82 asserts.
- `timeout 900 tools/run_tests.sh`
  — 215 scripts, 813 tests, 812 passing, 1 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`,
  RenderingDevice unavailable in the headless sandbox — pre-existing).

No existing test was edited, skipped or weakened.

## Assumptions / notes

- `DART.hp` is the Dart default (1.0), so the hp ratios above resolve to 2.5,
  1.2 and 1.0.
- The glue arc is `aimed` so it tracks the player's lane, matching the "lobs"
  intent; the two blobs sit 30 degrees apart on the arc.
- `scribble_wisp_shot` reuses the existing `enemy_needle` bullet; the glue arc
  reuses `enemy_round`. No new bullets, VFX ids or code were introduced.
- First import pass generated repo-wide `.import`/`.uid` side files outside
  this ticket; they were left untouched/uncommitted, and only this ticket's
  new `.gd.uid` belongs to the deliverables.
