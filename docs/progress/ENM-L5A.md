# ENM-L5A: Level 5 enemies A (data only)

## Done

Added three level 5 enemy defs and two shot patterns. Nothing is wired into a
stage or wave list.

| Enemy | Def | HP | Movement | Fire |
|---|---|---|---|---|
| Piston Crawler | `data/enemies/piston_crawler.tres` | 2.5x dart | `MoveDef.Kind.SCROLL` (rides floor/ceiling scroll, extra forward crawl) | `piston_crawler_shot.tres`, aimed two-bullet fan in two quick bursts, every 1.6 s |
| Sinew Whip | `data/enemies/sinew_whip.tres` | 1.5x dart | `MoveDef.Kind.SINE`, wide slow sweep | `sinew_whip_shot.tres`, one fast aimed needle every 1.8 s |
| Chrome Wasp | `data/enemies/chrome_wasp.tres` | 1.8x dart | `MoveDef.Kind.DASH`, same recipe as `hornet.tres` | reuses `data/patterns/hornet_spray.tres` before the dash |

New ids are `piston_crawler`, `sinew_whip`, `chrome_wasp`, none reused from an
existing def.

## Tests

`tests/enemies/test_level5_enemies_a.gd` (GUT), exactly the named functions:

- `test_level5_a_enemies_load_and_build`
- `test_piston_crawler_is_defined`
- `test_chrome_wasp_is_defined`

Targeted run: 3 tests, 3 passing, 100 asserts.

Whole suite: 181 scripts, 705 tests, 705 passing, 16021 asserts (`timeout 900
tools/run_tests.sh`). The usual ObjectDB/resource leak warnings at engine exit
are pre-existing and do not fail the run.

## Art keys (assumption)

The intended sprite keys are `enemy_piston_crawler`, `enemy_sinew_whip` and
`enemy_chrome_wasp`. Those are not in `docs/ASSET_CONTRACT.md` yet, so using
them would fail `tests/skins/test_asset_contract.gd` (the contract file is
outside this ticket's files). Until the parallel art bee lands them, the defs
borrow the closest shipped keys:

| Def | Borrowed key | Intended key |
|---|---|---|
| Piston Crawler | `enemy_vein_crawler` | `enemy_piston_crawler` |
| Sinew Whip | `enemy_weaver` | `enemy_sinew_whip` |
| Chrome Wasp | `enemy_hornet` | `enemy_chrome_wasp` |

Swap the `sprite_key` values once the new keys are added to the asset contract.

## Assumptions / notes

- Piston Crawler uses `MoveDef.Kind.SCROLL` because it is the existing
  data-only ground/ceiling recipe (`marrow_turret.tres`) and `GroundWalker`
  only supports a floor. No new component or scene was added.
- Chrome Wasp deliberately reuses `hornet_spray.tres`; the ticket allows the
  third enemy to reuse a pattern, so no third pattern file was added.
- All changes are uncommitted. Only the files listed in the ticket lease were
  written: the three enemy `.tres`, the two pattern `.tres`, the test `.gd` and
  its `.uid`, and this note.
