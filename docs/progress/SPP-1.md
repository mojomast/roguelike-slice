# SPP-1 progress: Shotty Pew Pew 2

## Done

- **Rename.** "Capsule Drive" is now "Shotty Pew Pew 2": `project.godot` (name,
  description, version 2.0.0), the export preset product name and exe
  (`build/ShottyPewPew2.exe`, plus `tools/export.ps1`, the release workflow and
  its static test), README, the doc headers, the title music display name and the
  title screen. Historical progress notes keep the old name.
- **Title sequence** (`src/ui/title_screen.gd`): a synthwave sky with stars, a
  striped sun and a scrolling perspective grid; random "pew" laser streaks; the
  logo's letters slam in one by one with a chromatic split and screen shake,
  then a giant crooked "2" crashes down with a shockwave and flash. The prompt
  and tagline fade in once the logo lands. Enter fast-forwards.
- **Intro cinematic** (`src/ui/intro_cinematic.gd`): 13 s, drawn in code, with
  sound cues through existing hooks. Plays once per boot, skips on any key,
  click or button, and never plays under `--autoplay`, `--skip-intro` or headless.
- **Fusion Core.** See docs/FUSION.md: 7 essences, 7 payload kinds, 16 recipes
  (5 overload), 3 draft cards, 14 VFX defs and 3 beam materials, the HUD panel and
  ignition banner.

## Balance notes

- The bot contract (`test_seeds_zero_to_seven_win`) is chaotic. Any change to
  kill timing changes which enemies die where, and enemies with death bursts
  then change the bullet field. Two tuning passes were needed to keep seeds 0-7
  winning: the Blast payload went from 0.55 to 0.45, and `PROC_GAP_TICKS` from 6
  to 10. Over seeds 0-11, the bot wins 11/12, the same as before fusion.
- A cheap way to compare balance changes is a throwaway GUT test that plays
  seeds 0-11 through `tests/helpers/run_sim.gd` and prints outcome/deaths.

## Left / follow-ups

- Art: the three new cards borrow existing level 1 icons through
  `data/art/level1_keys.tres` (`mut_overcharge`, `mut_hive_mind`, `mut_crit`).
  Dedicated `card_icon_fusion_reactor` / `card_icon_essence_amp` /
  `card_icon_unstable_core` art is an art-worker ticket.
- Bespoke ignition art and a fusion SFX hook (synth or .ogg) would beat
  reusing `boss_phase` / `power_up`.
- A "Fusion Codex" screen (recipes discovered this profile) would add replay
  value. It needs persistence through `Settings` or a new save file.
- `weapon_system.gd` is now 416 lines (it was 372). The fusion glue already
  lives in `FusionPresenter`; splitting beam/rail/chain into their own files
  would be a separate refactor ticket.
- Visual check: frames from the cinematic, the title and an autoplay run were
  rendered with `xvfb-run ... --rendering-method gl_compatibility --write-movie`.
  Forward+ glow was not checked on a GPU.
