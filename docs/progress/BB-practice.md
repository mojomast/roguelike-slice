# BB-37/38 contract

Own RunController, title/stage-select, draft and end UI, new practice and build helpers.
Verify encountered boss gating, phase/speed/retry and unranked isolation in
`tests/core/test_boss_practice.gd`; verify build and draft comparisons in
`tests/ui/test_build_showcase.gd`. Parent owns imports, UIDs, execution and commits.

## Implemented

- Stage Select (`S`) → Boss Practice (`B`, pad X or button). The menu supports
  arrow keys, confirm, back and click. Select an encountered boss, starting
  phase, 50/75/100/125/150% bullet speed and unlimited or three lives.
  R / restart retries; clearing, running out of lives or timing out loops the
  drill. Pause → quit returns to title.
- `RunController.start_practice(id, phase, speed, unlimited) -> bool` requires
  title state and revalidates the roster. `BossPractice` logs human encounters
  on `boss_spawned` to `<profile.path>.bosses` (ConfigFile, `seen` section),
  outside profile unlocks. No read-only, autoplay, replay or training writes.
  The roster resolves IDs against LevelLibrary stages, including mid-bosses.
- `training_session` is true before `run_started` through practice. This uses
  MetaShell's existing snapshot, replay and bestiary guards. No RunMeta or
  RunArcade, fusion discovery, end signal, sector clear, history or ranking.
  Practice isolates score, stats, tick count and difficulty, and restores them
  on exit. **No parent hooks needed.** Uses existing `setup_run(..., false,
  true)`, `step_hook` instead of waves, `spawn_extra_boss` and `sector_finished`.
- Results: `build_lines` shows both guns, active marker, installed upgrades,
  latest weave summaries and highest active relic synergy tiers. `previous_best`
  supplies a ranked mode delta; existing grade and best flair remain. `volleys`
  and `cancels` count player_fired and bullets_cancelled events. Draft comparisons
  compile the target slot with and without each card using RuleSet. Switching
  guns updates inline previews and full mouse tooltips.

## Limits and verification

- No backfill for pre-feature encounters. Phase selection lowers initial HP to
  the phase threshold; normal entrance, phase progression, parts and timeout
  still run. Speed scales emitter bullets relative to difficulty, not beam timers.
  Unlimited replenishes stock each fixed step; the HUD shows numeric stock.
  Practice uses the normal training event stream, so cosmetic hints can fire.
- Draft previews are card-only, excluding transient route and relic modifiers.
  Long art-card text is clamped; hover for full details. The additional counters
  are session-only and restart from zero when resuming a snapshot.
- Added `test_boss_practice.gd` (encounter storage, validation, phase, speed,
  stock, retry and result isolation) and `test_build_showcase.gd` (nonmutating
  slot comparisons, parked gun, weave and synergy tiers). `git diff --check`
  clean for tracked edits. Godot import, UIDs, GUT runs and visual verification
  pending parent; no concurrent imports/tests or commits run here.
