# TYP-14B: Playable boss typing phases

## Done

- `TypingDirector` now separates authored TIME segments from
  `MID_BOSS_PHASE` and `BOSS_PHASE` segments. While idle it watches the real
  `GameWorld` boss brains and starts a boss segment once per boss instance and
  phase when that brain has finished its entrance and reached
  `segment.phase_index`. Mid-boss and end-boss triggers are tracked
  independently. If typing segments are disabled, the matching trigger is
  consumed as a skip rather than starting later.
- Boss segments use the existing typing dock, neutral-intent, input, ticker,
  combo, score cash-out, reward and autopilot paths. Their grace period is
  0.6 seconds. Normal enemies are not removed; only enemy bullets are
  cancelled.
- `BossBrain` has a minimal `typing_hold` hook. While held, the hull is pinned
  in place, main guns and part guns are disabled, beams are cleared and do not
  restart, and movement resumes from the unchanged phase move definition when
  the hold releases.
- `GameWorld.damage_boss_typing()` routes typing damage through the normal
  damage handling so health events, salvage thresholds, kills and hp-driven
  phase changes happen naturally. A one-call serial pass lets only that typing
  damage through the hold; projectile, bomb, beam/weapon and boss-part damage
  from other sources is ignored while held.
- Boss phrases are run through `TypingBossPhase` and
  `TypingMechanicRules`. Phrase text is split with
  `TypingMechanicRules.phrase_words`. Bodiless `TypingCarrier` diamonds are
  placed on a stationary arc above the docked ship. Sequential mechanics use
  `TypingEngine.add_phrase`; simultaneous mechanics use independent targets
  with `allow_shared_first`, and the director dims/marks words outside the
  currently unlocked simultaneous window through the carrier `locked` flag.
- Completed damage words call `TypingBossPhase.word_done()` and remove
  `damage_per_word * max_hp`. CLOT_BURST-style bonus words come from the
  segment bank through `TypingMechanicRules.bonus_word_for`, count as words,
  chips and combo, and deal no damage.
- Phrase timeout fires the segment fail pattern through the boss's first
  emitter, including every authored burst at its authored spacing, then calls
  `restart_phrase()` and respawns the current phrase. The manual volley path
  preserves the emitter's normal pattern index, burst state and spin.
- Finishing the required number of words damages the boss down to just below
  the next phase's `starts_below` threshold (or to zero for the last phase),
  so hp logic performs the actual phase advance or death. Hitting the segment
  duration cap only releases the hold and never forces that clear.
- Per-stage boss trigger state is reset when a new stage/sector is configured.

## Named contract tests

`tests/typing/test_typing_boss_runtime.gd` contains exactly these test
functions:

- `test_boss_segment_starts_when_the_boss_enters_the_phase`
- `test_boss_is_held_and_cannot_be_damaged_by_the_ship_while_typing`
- `test_typed_word_damages_the_boss_by_damage_per_word`
- `test_sequential_mechanic_only_unlocks_the_next_word`
- `test_simultaneous_mechanic_spawns_all_words_at_once`
- `test_phrase_timeout_fires_the_fail_pattern_and_restarts`
- `test_clot_burst_spawns_bonus_words`
- `test_finishing_the_phase_advances_the_boss`
- `test_duration_cap_releases_the_boss_without_clearing`
- `test_setting_off_skips_boss_segments`
- `test_mid_boss_and_end_boss_segments_trigger_independently`

## Test results (commands run)

- `timeout 600 tools/run_tests.sh -gselect=test_typing_boss_runtime.gd`
  - 11/11 tests passed, 83 asserts, about 0.76 s of GUT time.
- `timeout 900 tools/run_tests.sh`
  - 248 scripts, 1035 tests, 1034 passing, 0 failing, 1 pending/risky,
    38621 asserts, 161.455 s.
  - The pending test is the pre-existing GPU-only
    `tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`
    (`RenderingDevice is not available` in the headless environment).
  - The level-5 seeded autopilot tests are included in this run and both
    passed. Godot still prints its usual exit-time ObjectDB/resource leak
    warnings; no test failed.

## Assumptions / notes

- Boss triggers are scanned while the typing director is idle. If another
  typing segment is already active when a boss changes phase, the boss segment
  can still start afterwards only while the boss remains in the configured
  phase.
- Existing non-boss escorts are not removed, as required. Because the ship is
  neutralised and cannot dodge during typing, enemy bullets are continuously
  cancelled while such escorts remain alive. Once no escorts remain, routine
  cancellation stops so timeout fail patterns can travel and matter. This is
  the minimal interpretation that keeps the existing seeded level autopilots
  playable without removing or weakening escort entities.
- Disabling the typing-segment setting means the boss-phase trigger is
  skipped for that occurrence, even if the setting is re-enabled while the
  boss is still in that phase. This matches the ticket wording "skip it".
- Boss words do not use the normal enemy roster, approach path or glyph-shot
  pressure; their carriers are stationary by design. Ability carriers and the
  normal combo reward flow still work during boss segments.
- The project import pass generated untracked `assets/**/*.import` side files
  and several unrelated `.uid` files. Those generated artefacts were removed;
  the final worktree contains only the assigned source files, the new test
  file and its required `.uid`.

## Left

- Nothing outstanding for this ticket.
