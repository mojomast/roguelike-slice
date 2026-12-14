# RESULTS-FIT progress

## Done

The results card no longer scrolls. Stats sit in two columns inside the existing
`%Scroll` container (scroll modes disabled, so it sizes to its content and the
old ancestry tests still pass). The left column is the full stats block,
including grade, difficulty and gore. The right column is RUN STATS, the share
code, upgrades, discoveries, achievements and recent runs. Title, mode, new-best
line, subtitle and the retry / new-run buttons stay outside the columns.

Typography tightens with the viewport. `_fit_panel` shrinks the title and body
until the panel's combined minimum size sits inside the viewport, down to a
13px body. Four or more achievements collapse to one wrapping
`Achievements  a, b, c` line so every name stays on screen; one to three stay
as `ACHIEVEMENT: Title` lines.

`PANEL_MAX_FRAC`, `MIN_SCROLL_PX` and `scroll_max_height()` are unchanged.

## Tests

- `tests/ui/test_end_screen_viewport_fit.gd`: worst-case payload (long relics,
  upgrades, discoveries, gore, history, all achievements) for a win and a loss
  at 1280x720, 1600x900 and 1920x1080. Asserts the panel, column content, title,
  both buttons and the achievements label sit inside the viewport, and that
  vertical scroll is disabled.
- Existing `tests/ui` end-screen tests stay green (stats text, scroll ancestry,
  single-achievement wording, empty history child count).

## Left

Nothing. Screenshots are PR attachments, not repo files.
