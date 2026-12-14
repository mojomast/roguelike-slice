# Meta progression

*Shotty Pew Pew 2's reasons to play another run.* There are four parts: a
collection goal (the Fusion Codex), an opt-in difficulty ladder (Pew Pressure,
like Hades' Pact of Punishment), a shared Daily Run, and personal bests. None of
it changes a run unless the player opts in on the title screen.

## Profile (`src/core/profile.gd`)

`Profile` is a RefCounted ConfigFile at `user://profile.cfg`. It is not an
autoload: `RunController` owns the live copy, and the title panel reads its own
copy from disk. Tests set `Profile.default_path` to a temp file.

| Key | Meaning |
|---|---|
| `discovered` | FusionRecipeDef ids ever ignited |
| `bests/<mode>` | best score per mode: `normal`, `pressure_<n>`, `daily` |
| `daily/<YYYYMMDD>` | best Daily score for that date |
| `highest_pressure_cleared` | starts at -1; a win at pressure P sets it to max(old, P). Daily wins don't count. |
| `runs_played`, `runs_won`, `fusions_ignited` | lifetime counters |
| `unlocks` | `UnlockTracker` ids already earned (Launch Day, Core Breaker, …) |
| `tutorial_seen` | true after training is finished, skipped, or dismissed. The title does not offer it again; TRAINING still replays it. |

- **On `fusion_ignited`** (only while PLAYING): `fusions_ignited += 1`. The first
  ignition of a recipe saves the profile and emits `EventBus.fusion_discovered`.
- **On run end**: `Profile.record_run()` updates the stats and saves. If the
  score beats the mode's best, `EventBus.new_best(score, mode)` fires right after
  `run_ended`. The `run_ended` stats also carry `mode`, `mode_label`, `new_best`
  and `discovered` (the names of recipes first found this run) for the end screen.
- **`--autoplay`** loads a read-only profile and skips all of this, so bot runs
  never unlock anything or set bests.
- **Unlocks.** At the end of a human run, `UnlockTracker` reads the profile
  counters (plus the best score) and appends any newly earned ids to `unlocks`.
  The end screen names the ones that fired this run. Bot runs skip this.

## Difficulty (`Settings.difficulty`)

A separate, persistent setting from Pew Pressure and from typing difficulty.
`DifficultyLevel` holds the four levels. **Normal** is the default and the
identity: multipliers are 1 and bonuses are 0, so a Normal run matches the
game with the setting absent. **Story** and **Easy** are easier. They are
named on the results screen and are not submitted to the ranked or daily
boards. **Hard** is a small step up. Its scales multiply with Pew Pressure's
rule patches and with dynamic difficulty; they do not replace either.

The title's DIFF chip (`[` / `]`) and the pause menu's Difficulty option both
write `user://settings.cfg`. The choice is captured when a run starts.

## Pew Pressure (`data/pressure/p<N>_<id>.tres`)

There are eight levels. Each is an `UpgradeDef` tagged `pressure`, and its
effects use only existing `RuleSet.DEFAULTS` keys. Pressure N applies
conditions 1..N cumulatively on top of `RunState.rules()`. Every condition also
multiplies `score_mult` by 1.15, so the bonus compounds:

| P | Name | Effect | Score |
|---|---|---|---|
| 1 | Hot Barrels | `bullet_speed_mult` x1.12 | +15% |
| 2 | Angry Swarm | `rank_rate` x1.25 | +32% |
| 3 | Butterfingers | `capsule_drop_bonus` -0.08 | +52% |
| 4 | Short Fuse | `chain_window` -0.3 s | +75% |
| 5 | Paper Shield | `shield_hits` -1 | +101% |
| 6 | Wet Powder | `damage_mult` x0.85 | +131% |
| 7 | Big Target | `hitbox_mult` x1.25 | +166% |
| 8 | Last Ship Out | `extra_lives` -1 | +206% |

- Pressure 0 adds nothing, so rules, lives, maps and drafts stay byte-identical.
  The bot regression test depends on this.
- **Unlocks.** The highest selectable level is
  `clamp(highest_pressure_cleared + 1, 0, 8)`. `--pressure=N` overrides the
  unlock, for testing and filming.
- Helpers live in `src/core/run_options.gd` (`RunOptions`).

## Daily Run

- **Seed.** `daily_seed = FNV-1a-32("spp2-daily:" + YYYYMMDD) % 1e9`, using the
  local date. It is stable across platforms and engine versions, unlike
  `String.hash()`.
- **Gift.** One upgrade from the registry, sorted by id and picked with
  `SeededRng(derive(daily_seed, "daily_gift"))`. It is granted at run start, like
  a drafted card.
- The Daily Run is always played at pressure 0. It records into the `daily` best
  and the per-date best. Retry and New Run both replay today's seed while the
  Daily toggle is on. To play it from the command line, use `--daily`.

## Title screen and codex

- **`RunOptionsPanel`** (`src/ui/run_options_panel.gd`) is built in code by
  `TitleScreen` on the left side, as two boxes that leave a gap for the tagline.
  The top box has the pressure ladder: locked rows show a lock, and the new
  condition's description and the unlock hint sit under the list. The bottom box
  has the Daily toggle with the date, seed, gift and today's best, the best score
  for the selected mode, and the CODEX n/24 button.
  - **Keys.** Left/Right change the pressure (`ui_left`/`ui_right`), D or pad X
    toggles the Daily Run, and C or pad Y opens the codex. Clicking or the mouse
    wheel works too.
  - The panel never takes focus, so Enter still starts the run.
  - It emits `run_options_changed` on every change and once (deferred) on ready.
    `RunController` stores the options and applies them on the next start and on
    every retry.
- **`CodexPanel`** (`src/ui/codex_panel.gd`) is a full-screen 6-column grid of
  recipe cards.
  - A discovered card shows the name in the recipe colour, the tagline, essence
    chips and an OVERLOAD tag for broken recipes.
  - An undiscovered card shows `???` and grey chips. Once 3 recipes are known,
    it also reveals its first ingredient.
  - Esc, C, Enter or a click closes the codex.
- **End screen** shows the mode line, a pulsing NEW BEST! when `new_best` fired,
  and the fusions discovered this run. A second block under the raw score line
  formats the same numbers (grouped score, recent runs, local rank) and a
  read-only share code. The raw score line stays the ungrouped number.

## Shell screens

`TitleScreen` adds one `MetaShell` to the UI layer for the session. It is not
an autoload. Headless runs write its files under `user://meta_shell_scratch`
unless a test points the static paths elsewhere.

| What you see | Where | Module |
|---|---|---|
| LOCAL SCORES, BESTIARY, SEED, ACCESS, WEEKLY, LOADOUT, pilot name | Title, right column. D-pad / arrows follow the focus chain from Start. L cycles the loadout. | LocalLeaderboard, Bestiary, SeedCode, AccessibilityOptions, DailySeed, LoadoutPresets, StringTable |
| CONTINUE / REPLAY | Same column, only when a snapshot or a tape exists | RunSnapshot, InputRecording |
| Seed field | A number starts that seed. A share code also sets Pew Pressure or Daily. WEEKLY starts this UTC week's seed and shows three featured upgrade ids; it does not grant them. The D toggle is still the local Daily Run. | SeedCode, DailySeed |
| Pause: BESTIARY, SEED, ACCESS | Inserted above Quit. Quit saves the sector and returns to the title. | Bestiary, SeedCode, AccessibilityOptions, RunSnapshot |
| Fog map | Lower left while playing | MinimapModel |
| First-run hints | Gold line above the toast | HintScheduler, StringTable |
| Game over detail | Formatted rows, local rank, share code. Recent runs stay on the history list the run controller already writes | RunStatsModel, LocalLeaderboard, SeedCode |
| ACCESS | Colour assist, contrast, speed, fire toggle, flashes, large HUD, hints, local telemetry | AccessibilityOptions, RunTelemetry |

Telemetry stays off until ACCESS opts in, and it only writes a CSV on this machine. Colour assist tints the palette. Bullets that do not read `Palette` keep their own colours. Resume restarts the saved sector with score, upgrades and route; it does not restore mid-combat positions. Replay plays the last input tape through `ReplayIntent`.

## Loadout, drafts and the ghost

`MetaShell` keeps one `MetaGroup` for the session. Headless runs write its files under `user://meta_shell_scratch` unless a test points `MetaShell.preset_path` and `MetaShell.ghost_path` elsewhere. With no preset selected, the run stays on the classic deck and the first draft is unchanged.

| What you see | Where | Module |
|---|---|---|
| LOADOUT, then the preset name. L or the button cycles Standard, Vanguard, Salvo, then back to none. | Title, right column | LoadoutPresets |
| The chosen ship deck, primary gun, starting options and modifier patch | Applied when the run starts | LoadoutPresets |
| Shop stock and draft cards skip ids from the last few offers, and skip off-theme cards once the build has tags and enough on-theme cards remain | Between sectors | DraftBalancer |
| A fading afterimage of the ship, and a translucent chevron that replays the best run | During play | GhostTrail |

A new best saves the live trail. The next run replays it. Bot runs do not overwrite that file. Standard leaves the gun, the deck and the option count where a normal run already starts. Vanguard is the vanguard deck, a rail shot, one option and Pulse Drive. Salvo is the salvo deck, missiles and two options.
