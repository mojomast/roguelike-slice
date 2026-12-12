# BOT-1: Autopilot v2: every seed clears

## Done

- `src/player/autopilot.gd`
  - Reads every `WorldContext.hazards` entry (the boss brain registers both the
    warning rect and the firing beam there) and treats it as an expanded danger
    band, with a 0.48 s horizon so the bot commits to leaving the band before the
    beam fires. Telegraphed and active beams use the same path.
  - Bullet danger now uses closest approach over the horizon instead of a single
    predicted point per lookahead. This is what catches the very fast aimed
    bullets in later sectors; the old point samples stepped over them between
    ticks.
  - Optional terrain: `_terrain_rects()` reads plain `Rect2` arrays from
    `terrain`, `terrain_rects` or `danger_zones` if a stage owner exposes one. It
    is a guarded `get()` with no hard dependency, so it is a no-op until STG-2
    lands.
  - Added `static Autopilot.pick(offer)` with the deterministic draft taste:
    weapon cards first, then option cards, then power cards, rarity only as the
    tiebreak.
  - No `randf`, no clock reads, no dictionary-order dependence. Candidate order
    is the fixed `DIRS` array and ties keep the earlier candidate.
- `tests/player/test_autopilot_v2.gd`
  - `test_bot_dodges_telegraphed_beam`
  - `test_seeds_zero_to_seven_win`
  - `test_bot_is_deterministic`

## Test results

Baseline on `main`: whole suite `197/197` passing, seeds 1 and 3 lost in sector 3.

After the change:

- `tools/run_tests.sh -gselect=test_autopilot_v2.gd`: `3/3` passing, 12 asserts,
  about 38 s.
- `tools/run_tests.sh` (whole suite): 55 scripts, `200/200` tests passing,
  1832 asserts, about 46 s.
- All seeds 0-7 finish with `outcome == true`. Seed 7 still drafts `arc_coil`
  first, so `tests/sim/test_run_sim.gd` remains green.

## RunController hookup (not applied)

`RunController` is outside this ticket, so `autoplay_pick` is unchanged and the
sim still drafts with it. To use the autopilot ordering, the one-line change is
to make `RunController.autoplay_pick` return `Autopilot.pick(offer)` (the static
helper is already in place). The seed goal was reached through movement alone, so
this is not required for the contract.

## Assumptions / notes

- Hazards are `Rect2`; non-rect entries are ignored rather than cast, which keeps
  the bot safe if the format grows.
- Terrain is opt-in and expected as an array of `Rect2`. No other STG-2 format is
  assumed.
- The very fast aimed bullets in sectors 2-3 come from `rank_speed` content
  values (for example `weaver_aimed` at 25.0 per rank); that is a data concern
  outside this ticket. The closer-approach danger model handles them without a
  content edit.
