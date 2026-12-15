# LIVE-TRAINING: live, safe, scripted training

Workstream 4. Builds on TUT-PLAY (#527). Integrates with #532 (dual loadout)
when it lands, without depending on it.

## Contract

### Goal

Training runs in the live game world (real ship, real bullets, real power bar,
real typing director), checks each mechanic by its real outcome, and can never
touch the player's real run: no Continue snapshot written or deleted, no
history, profile score, bestiary, recording or economy carried over, and region
1's level track starts from zero afterwards.

### Owned files

New:

- `src/tutorial/training_session.gd`: sandbox config (training stage with no
  track and no typing segments, training typing segment and word bank, drill
  lesson lookup).
- `src/tutorial/tutorial_drills.gd`: per-lesson practice set-up and real
  success checks.
- `src/tutorial/tutorial_swap.gd`: swap lesson. Uses the real `WeaponRack`
  when #532 is present (`EventBus.weapon_rack_changed` + `RunState.rack`),
  otherwise a training-only practice-gun swap on the sandbox rules.
- `src/ui/jit_hints.gd`: just-in-time hint scanner (crowd, swarm, wing,
  elite, typing, swap) and the brief slow-motion beat.
- `tests/tutorial/test_live_training.gd`
- `tests/tutorial/test_training_checks.gd`
- `tests/ui/test_jit_hints.gd`

Changed:

- `src/tutorial/tutorial_catalog.gd`, `tutorial_flow.gd`, `tutorial_range.gd`,
  `input_glyphs.gd`
- `src/ui/tutorial_banner.gd`, `how_to_play.gd`, `title_screen.gd`,
  `pause_menu.gd`, `meta_shell.gd` (guards + JIT wiring only),
  `hint_scheduler.gd` (new hint rows appended), `hud.gd` (hint card only)
- `src/core/run_controller.gd` (training session), `profile.gd` (lesson
  progress), `input_setup.gd` (`weapon_swap` binding, the same lines as #532)

Shared hooks (coordinated with the planner):

- `src/typing/typing_director.gd`: two public functions appended,
  `begin_practice(segment)` and `end_practice()`. Nothing else in `src/typing/`.
- No `event_bus.gd`, `game_world.gd`, `world_context.gd` or `rule_set.gd` edits.
  ARCHITECTURE.md and BACKLOG.md belong to the planner.

### Done looks like

1. TRAINING (title, first-launch card, How to Play) starts a sandbox session.
   Lessons: move, shoot, dash, parry, charge, lock-on, bomb, swap, weapon mod
   (collect real capsules, then buy), shield (buy, then let it eat a shot),
   typing (real typing segment, three words), stage-select tabs.
2. Each lesson passes only on its real outcome (distance flown, drone killed,
   dash started, parry counted, charge volley fired, lock-on shots fired, bomb
   detonated, active gun changed and the drone finished with it, bar level
   bought, shield hit absorbed, words completed by the typing engine, Q then E).
3. The ship cannot die in training. Practice shots are culled before they can
   cost a life.
4. Pause in training offers SKIP LESSON, REPLAY LESSON and END TRAINING
   (keyboard and pad reachable). The card names the pause binding.
5. First full training ends in a fresh region-1 run. A replay or a single-lesson
   drill returns to the title. Nothing from the sandbox reaches the real run.
6. Profile remembers finished lessons. How to Play marks them and offers a
   PRACTICE button per lesson on the title.
7. Prompts, the training card and JIT hints follow the last device (keyboard
   or pad), and re-render when the device changes.
8. JIT hints for dash, bomb, lock-on, charge, typing and swap appear once,
   just in time, with a brief slow-motion beat (off for autoplay, film,
   replays and headless), and respect the Tutorial hints setting.

### Named tests

`tests/tutorial/test_live_training.gd`

- `test_training_is_a_sandbox_and_keeps_the_continue_snapshot`
- `test_training_does_not_save_a_snapshot_on_pause`
- `test_training_sector_has_no_track_and_no_typing_segments`
- `test_first_training_ends_in_a_fresh_region_one_run`
- `test_replay_returns_to_title_without_touching_the_profile_score`
- `test_lesson_progress_round_trips_on_the_profile`
- `test_drill_runs_only_the_chosen_lesson`
- `test_skip_and_replay_lesson_move_the_flow`

`tests/tutorial/test_training_checks.gd`

- `test_catalog_teaches_every_mechanic`
- `test_move_and_shoot_pass_on_real_outcomes`
- `test_dash_needs_a_real_dash`
- `test_charge_and_lock_on_need_real_volleys`
- `test_bomb_needs_a_real_detonation`
- `test_mod_lesson_collects_real_capsules_then_buys`
- `test_shield_lesson_needs_an_absorbed_hit`
- `test_swap_lesson_changes_the_live_gun`
- `test_typing_lesson_runs_a_real_segment`
- `test_ship_cannot_die_in_training`

`tests/ui/test_jit_hints.gd`

- `test_new_hints_fire_once_with_live_glyphs`
- `test_scanner_reports_crowd_swarm_and_wing`
- `test_beat_is_off_headless_and_for_bots`

Existing tests that must stay green unchanged: `tests/tutorial/*`,
`tests/ui/test_meta_shell.gd`, `tests/ui/test_hint_scheduler.gd`,
`tests/ui/test_ui_layout.gd`.

## Progress

Landed on the integration branch. Training is a sandbox sector (fixed seed,
no track, no typing segments, no meta or continue snapshot). Lessons pass
only on the live outcome. Pause offers skip, replay and end. How to Play
marks passed lessons and can start one drill. Just-in-time field hints use
the existing scheduler, and the slow-motion beat stays off for bots, film,
replays and headless runs. The first full course continues into region 1;
a replay or a single drill returns to the title.
