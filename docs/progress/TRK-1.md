# TRK-1 — Boss backdrop on tracked levels

## Status: done (uncommitted)

## What changed

- `src/stage/parallax_backdrop.gd`
  - `has_boss_set()` no longer excludes tracked levels: a level with a
    non-empty `boss_backgrounds` list always has a boss set.
  - On a tracked level the boss layers are built as their own `Parallax2D`
    overlay (`boss_layers`), instead of replacing the (hidden) tiled layers.
    They draw at `BOSS_OVERLAY_Z + back` (-50, -49, ...), i.e. over every
    streamed track layer (`TrackStreamer.LAYER_Z` and up) but under the
    terrain plane (`TrackStreamer.TERRAIN_Z` = -20) and the ships.
  - `boss_warning` fades the overlay in with the existing `CROSSFADE`;
    `sector_started` hides it, and on a tracked level `level_changed` also
    clears `boss_set` before re-applying.
  - Untracked levels go through the exact same code path as before
    (layer list swap + crossfade); `skin_changed` behaviour is unchanged.
- `data/levels/level_3.tres`: three `boss_backgrounds` layers (far / mid /
  near, speeds 6 / 22 / 54 px/s, `front = false`, blood-tinted). They are
  keyed `bg_l1b_far` / `bg_l1b_mid` / `bg_l1b_near`.
- `data/art/level1_keys.tres`: aliases `bg_l1b_far -> far`,
  `bg_l1b_mid -> mid`, `bg_l1b_near -> near` so the blood_flesh art set
  (root `assets/level3`) resolves those keys to `boss_bg/{far,mid,near}.png`.
- `tests/stage/test_track_boss_backdrop.gd`: the four contract tests.

## Key naming assumption (important)

The ticket's example key names were `bg_boss_l3_*`, but
`tests/skins/test_asset_contract.gd` requires every key named by a shipped
`LevelDef` to appear in `docs/ASSET_CONTRACT.md`, and that file is outside
this ticket's lease. New keys would fail the full suite. The documented
background keys `bg_l1b_far` / `bg_l1b_mid` / `bg_l1b_near` are therefore
reused; level 1 keeps its own art because its exact files are found before
the alias stems, while blood_flesh has no such files and falls through to
the `boss_bg` PNGs via the new aliases. `SkinDef` scans `assets/level3`
recursively with sorted directories, so `boss_bg/far.png` is the `far.png`
candidate.

If the docs contract may be edited later, renaming these to dedicated
`bg_boss_l3_*` keys is a cosmetic follow-up (also add the aliases and the
contract table rows).

## Verification (run by me)

- `tools/run_tests.sh -gselect=test_track_boss_backdrop.gd` — 4/4 tests,
  40 asserts.
- `tests/player/test_autopilot_v2.gd` — 3/3 tests, 12 asserts
  (seeds 0..7 still win).
- `tests/sim/test_run_sim.gd` — 3/3 tests, 7 asserts (seed-7 draft wins).
- `tools/run_tests.sh` (whole suite) — 156 scripts, 577/577 tests,
  13810 asserts, all passed.

No gameplay, timing or RNG code was touched; the change is cosmetic.
