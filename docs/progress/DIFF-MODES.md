# DIFF-MODES: Story / Easy / Normal / Hard

## Done

- `DifficultyLevel` (`src/core/difficulty_level.gd`) is the one multiplier
  table. `DifficultyBridge` multiplies it with `DifficultyDirector`. Normal
  returns the director value unchanged (`scale == 1.0`), so a Normal run does
  not take a second multiply.
- `Settings.difficulty` (0 story, 1 easy, 2 normal, 3 hard) saves to
  `user://settings.cfg`. A file without the key loads as Normal.
- The title DIFF chip (`[` / `]`) and the pause Settings option write and save
  the setting. It is captured when a run starts and applies on the next run,
  including a retry. Changing it mid-run does not retune the live sector.
- Wiring, all skipped when the scale or bonus is the identity:
  - bullet speed: `GameWorld.step` → `ctx.bullet_speed_scale`
  - fire rate and spawn density: bridge `spawn_rate()` / `fire_rate()` →
    stage director clock, emitter pace, boss emitter interval, beam interval,
    attack-clock dt
  - damage: a life chip in `GameWorld._player_hit` only when
    `damage_taken_scale < 1`. Normal and Hard stay one hit.
  - lives: `RunController._starting_lives` adds Story's +4
  - invulnerability: respawn window, and a short grace on a non-lethal chip
  - boss telegraphs: `DifficultyLevel.telegraph_difficulty` into
    `BossPressure.plan_phase`, plus emitter and beam warning seconds
  - scrap: `ScrapEconomy.scrap_mult`, exact integer path when the mult is 1
  - continues: Story sets `continue_limit` to `MAX_CONTINUES + 1` after
    `RunArcade.begin_run`
- Results stamp `difficulty`, `difficulty_label`, and `unranked` for Story and
  Easy. Those runs are not submitted to the local board (including daily) and
  do not raise a profile best. History and ranked board rows store the
  difficulty name. Old rows missing the key load as `normal`.
- HUD sector line gains the level name only when it is not Normal, so a Normal
  HUD string is unchanged. Results always list the level when the run stamped
  it.
- Docs: README controls and accessibility, AGENTS.md key row, `docs/META.md`,
  `docs/GLOSSARY.md`, ARCHITECTURE.md enemy recipe.

## Tests

- `tests/core/test_difficulty_level.gd`
- `tests/ui/test_difficulty_option.gd`
- Also green: `tests/core`, `tests/ui`, `tests/run`, `tests/boss`,
  `tests/bosses`, `tests/player`, `tests/components`,
  `tests/skins/test_asset_contract.gd`, and `tests/sim` (pinned autopilot).
- `tests/assets` has no GUT scripts. The asset contract lives in
  `tests/skins/test_asset_contract.gd`.
- No existing test or fixture was edited.

## Left

- Sniper-orbit enemies fire on their own timer, not through `Emitter`, so
  their shot rate stays authored. Wave spawn density, emitter fire and boss
  clocks do scale.
- Hard damage is 1.15, which is still one hit. Hard's real bumps are bullet
  speed, fire and spawn, shorter invulnerability, shorter telegraphs and less
  scrap. They multiply with Pew Pressure and the director.

## Failed

- Nothing in the suites above. CI on the PR is the full-suite check.
