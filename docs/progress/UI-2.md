# UI-2: Score popups and chain callouts

## Done

- `src/ui/score_popups.gd` (new): a `Control` overlay with a fixed pool of
  `POOL_SIZE = 32` preallocated popup slots (`Slot` objects created in `_init`).
  A kill reuses an idle slot, or the oldest live slot when the pool is full, so
  no nodes are allocated per kill after warm-up.
- `Hud` creates one `ScorePopups` child and connects `EventBus.enemy_destroyed`
  (`src/ui/hud.gd`). Popups show `points x chain` at the kill position; the
  chain comes from the preceding `EventBus.score_changed` (kill scoring emits it
  first in `GameWorld._kill`). A chain of 1 shows only the points.
- Chain milestones `CHAIN_MILESTONES = [10, 25, 50]` (const on `ScorePopups`)
  trigger a centred callout.
- The HUD passes its level glyph sheet (`GlyphSheet.from_key(score_font_key)`)
  to the popups; when the active art set has no glyph sheet the popups fall back
  to `ThemeDB.fallback_font`. No new art keys and no new asset files.
- Film mode is forwarded (`set_film`) and `ScorePopups.is_suppressed()` reads
  Settings defensively. `Settings` has no film-popup key yet, so nothing is
  hidden by default.

## Tests

Named tests in `tests/ui/test_score_popups.gd`:

- `test_popup_shows_points_at_kill_position`
- `test_popups_are_pooled`
- `test_chain_callout_at_milestones`

Results observed:

- `tools/run_tests.sh -gselect=test_score_popups.gd`: 3/3 passing, 17 asserts.
- `tools/run_tests.sh -gselect=test_hud.gd`: 4/4 passing, 7 asserts.
- Full suite `tools/run_tests.sh`: 58 scripts, 228 tests, 228 passing, 2248
  asserts, 13.12 s. All tests passed.

## Left / follow-ups

- **Settings key (UI-1):** add a `film_mode_hides_popups` (or equivalent)
  boolean to `src/core/settings.gd` and the pause menu. `ScorePopups` already
  probes `hide_popups_in_film`, `film_mode_hide_popups` and
  `popups_hidden_in_film`, and defaults to visible when none exists. Until that
  lands, film mode does not hide popups.
- **Art keys:** none requested. Popups and callouts are drawn with the existing
  glyph/theme font, so no `docs/ASSET_CONTRACT.md` change is needed.

## Assumptions

- `enemy_destroyed.points` is the already-multiplied award from `ScoreKeeper`;
  the popup labels it as `points x chain` rather than multiplying again.
- The HUD owns the popup overlay so title/play visibility follows the HUD.

## Generated files

The test runner's import pass creates `*.import` sidecars under `assets/level1/`
and `.godot/` on first run; both are untracked build output and were removed /
left out of the change. New `.uid` files for the two new `.gd` files are kept.
