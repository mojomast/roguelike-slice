# BACKLOG

Small, independent tickets. **No two tickets own the same file**, so any subset
can run in parallel. Every ticket has a contract (owned files, done when, named
tests) before code starts (AGENTS.md rule 2). Done means the named tests pass
under `tools/run_tests.*` and CI is green (rule 8). The author's model never
reviews its own ticket (rule 7).

Routing tags (AGENTS.md > Model routing):
**Opus** (specs, contracts, cross-system review, strong planning) ·
**Gemini Neon** (multi-file architecture, cloud-GPU feature, strong planning) ·
**SWE-2.1** (small single-system tickets, fast implementation) ·
**DeepSeek Flash** (routine edits, tests, retries, fast implementation).
Escalate one tier after two failed tries (rule 9).

Status keys: `todo` · `in-progress (<agent>)` · `review` · `done`.
Progress notes go in `docs/progress/<ID>.md`.

| ID | Title | Route | Status |
|---|---|---|---|
| CORE-1 | Final-round curses | Opus | todo |
| CORE-2 | Shareable seed codes | DeepSeek Flash | todo |
| CORE-3 | Analog stick and input polish | SWE-2.1 | todo |
| MAP-1 | Hand-authored arena prefabs | SWE-2.1 | todo |
| MAP-2 | Arena generator fuzz suite | DeepSeek Flash | todo |
| ENEMY-1 | Dasher enemy | SWE-2.1 | todo |
| ENEMY-2 | Enemy behaviour fuzz suite | DeepSeek Flash | todo |
| UI-1 | Pause menu and round pips in HUD | SWE-2.1 | todo |
| UI-2 | Upgrade picker keyboard navigation and polish | SWE-2.1 | todo |
| UI-3 | Title screen settings | DeepSeek Flash | todo |
| UI-4 | End-screen build card for thumbnails | SWE-2.1 | todo |
| GPU-1 | Neon Overdrive post-FX and GPU particles | Gemini Neon | todo |
| GPU-2 | Seeded render capture and frame-budget verifier | Gemini Neon | todo |
| GPU-3 | Cross-system review of the GPU feature | Opus | todo |
| JUICE-1 | Snake gulp bulge and squash/stretch | SWE-2.1 | todo |
| JUICE-2 | Pooled popups and particles | DeepSeek Flash | todo |
| JUICE-3 | Camera punch-zoom rig | SWE-2.1 | todo |
| AUDIO-1 | Adaptive procedural music | SWE-2.1 | todo |
| AUDIO-2 | Audio buses and SFX routing | DeepSeek Flash | todo |

---

## Core loop

### CORE-1: Final-round curses (Opus)
Spans core, modifiers and the sim, so a strong model writes the short spec into
`docs/progress/CORE-1.md` first, then implements.
- **Owns:** `src/core/run_state.gd`, `src/core/run_controller.gd`, `src/modifiers/rule_set.gd`,
  `src/core/round_sim.gd`, `data/curses/*.tres` (new folder), `tests/unit/test_curses.gd` (new)
- **Done when:** the final round applies one seeded curse: a `ModifierDef` from
  `data/curses/` with a negative rule bend. Ship at least 3: *Mirror* (left/right
  swapped, new key `mirror_controls`), *Rush* (`speed_scale` 1.3), *Famine*
  (`food_count` -1, minimum 1). The curse shows in the HUD modifier strip via the
  existing `modifiers_changed` signal when the final round starts, and is not kept
  after the run.
- **Tests (`test_curses.gd`):** `test_final_round_has_exactly_one_curse`,
  `test_curse_is_seeded`, `test_mirror_swaps_left_and_right`,
  `test_famine_never_below_one_fruit`, `test_curses_not_offered_as_upgrades`.
  Existing suites stay green.

### CORE-2: Shareable seed codes (DeepSeek Flash)
- **Owns:** `src/core/seed_code.gd` (new), `tests/unit/test_seed_code.gd` (new)
- **Done when:** `SeedCode.encode(seed) -> String` gives a 7-character code like
  `K7Q-2XM` (Crockford base32, no I/L/O/U), and `SeedCode.decode(code) -> int`
  returns -1 on invalid input, is case-insensitive and ignores the dash.
- **Tests:** `test_round_trip_many_seeds`, `test_decode_is_case_insensitive`,
  `test_invalid_code_returns_minus_one`, `test_code_has_no_ambiguous_letters`.

### CORE-3: Analog stick and input polish (SWE-2.1)
- **Owns:** `src/core/input_setup.gd`, `tests/unit/test_input_setup.gd` (new)
- **Done when:** the left stick (`InputEventJoypadMotion`, deadzone 0.5) maps to the
  four move actions, `ensure_actions()` stays idempotent, and `MOVE_ACTIONS` is
  unchanged.
- **Tests:** `test_all_actions_registered`, `test_ensure_actions_is_idempotent`,
  `test_left_stick_bound_to_moves`, `test_keyboard_and_dpad_still_bound`.

## Map generation

### MAP-1: Hand-authored arena prefabs (SWE-2.1)
- **Owns:** `src/mapgen/arena_generator.gd`, `src/mapgen/arena_prefab.gd` (new Resource),
  `data/arena_prefabs/*.tres` (new folder), `tests/unit/test_arena_prefabs.gd` (new)
- **Done when:** from round 2 on, the generator stamps one seeded prefab first (pillars,
  ring or cross; at least 3 shipped, each an array of cells), then random clusters.
  All existing invariants hold (spawn row clear, full connectivity, density cap).
- **Tests:** `test_prefabs_load_and_are_valid`, `test_prefab_used_from_round_two`,
  `test_prefab_choice_is_seeded`, `test_round_one_has_no_prefab`.
  `test_arena_generator.gd` stays green, unchanged.

### MAP-2: Arena generator fuzz suite (DeepSeek Flash)
- **Owns:** `tests/unit/test_arena_fuzz.gd` (new). Read-only on `src/mapgen/`.
- **Done when:** 500 seeds x 5 rounds are checked for connectivity, a clear spawn row,
  enemy spawns on free cells at least `MIN_ENEMY_DISTANCE` away, no walls out of
  bounds, and an average generation time under 5 ms. The suite runs in under 20 s.
- **Tests:** `test_fuzz_connectivity`, `test_fuzz_spawn_safety`,
  `test_fuzz_enemy_spawns_valid`, `test_fuzz_walls_in_bounds`, `test_generation_is_fast`.

## Enemy AI

### ENEMY-1: Dasher enemy (SWE-2.1)
- **Owns:** `src/enemies/enemy.gd`, `src/enemies/enemy_ai.gd`, `tests/unit/test_enemy_dasher.gd` (new)
- **Done when:** a new `Kind.DASHER` idles, and when the head lines up on its row or
  column with a clear line, it telegraphs for 4 ticks and then moves 1 cell per tick
  in that direction until blocked. It's added to `spawn_wave` from round 3 (every
  third spawn). The board falls back to the existing non-chaser art, and no sim
  change is needed.
- **Tests:** `test_dasher_idles_without_line_of_sight`, `test_dasher_telegraphs_before_dash`,
  `test_dasher_stops_at_wall`, `test_spawn_wave_includes_dasher_from_round_three`.
  `test_enemy_ai.gd` stays green, unchanged.

### ENEMY-2: Enemy behaviour fuzz suite (DeepSeek Flash)
- **Owns:** `tests/unit/test_enemy_fuzz.gd` (new). Read-only on `src/enemies/` and `src/core/`.
- **Done when:** over 200 seeded rounds driven by `Autopilot`, enemies never occupy a
  wall, never overlap each other, never leave bounds, and never stand on fruit.
- **Tests:** `test_enemies_never_in_walls`, `test_enemies_never_overlap`,
  `test_enemies_stay_in_bounds`, `test_enemies_never_on_fruit`.

## UI

### UI-1: Pause menu and round pips in HUD (SWE-2.1)
- **Owns:** `src/ui/hud.tscn`, `src/ui/hud.gd`, `tests/unit/test_hud_pause_menu.gd` (new)
- **Done when:** the pause overlay has Resume, Restart and Quit buttons. Resume sends
  the `pause` action through `Input.parse_input_event`, so there's no core change;
  Restart emits `restart_requested`. A row of 5 pips shows cleared, current and
  upcoming rounds.
- **Tests:** `test_pause_overlay_has_three_buttons`, `test_restart_button_emits_request`,
  `test_pips_track_round_index`.

### UI-2: Upgrade picker keyboard navigation and polish (SWE-2.1)
- **Owns:** `src/ui/upgrade_picker.gd`, `src/ui/upgrade_picker.tscn`, `tests/unit/test_upgrade_picker_nav.gd` (new)
- **Done when:** left/right moves a highlighted card, Enter picks it, rare cards get an
  animated border, and a card the player already owns shows "OWNED xN" (from the last
  `modifiers_changed`).
- **Tests:** `test_left_right_moves_highlight`, `test_enter_picks_highlighted`,
  `test_owned_count_shown`. `test_ui.gd` stays green, unchanged.

### UI-3: Title screen settings (DeepSeek Flash)
- **Owns:** `src/ui/title_screen.tscn`, `src/ui/title_screen.gd`, `tests/unit/test_title_settings.gd` (new)
- **Done when:** the title has toggles for Fullscreen and Film mode (emits
  `film_mode_changed`) and a master volume slider (`AudioServer` bus 0, -30 to 0 dB).
- **Tests:** `test_volume_slider_sets_master_bus`, `test_film_toggle_emits_signal`,
  `test_start_still_emits_seed`.

### UI-4: End-screen build card for thumbnails (SWE-2.1)
- **Owns:** `src/ui/end_screen.tscn`, `src/ui/end_screen.gd`, `tests/unit/test_end_screen_card.gd` (new)
- **Done when:** the end screen shows a "build card": a big seed, one coloured glyph
  chip per mutation (stacks shown as xN), and the final score. It's laid out to
  read as a video thumbnail at 1080p.
- **Tests:** `test_card_has_chip_per_unique_mutation`, `test_stack_count_displayed`,
  `test_seed_displayed_large`.

## GPU feature (built on the cloud T4 machine)

### GPU-1: Neon Overdrive post-FX and GPU particles (Gemini Neon)
- **Owns:** `src/gpu_fx/neon_overdrive.gd` (new), `src/gpu_fx/overdrive.gdshader` (new),
  `src/gpu_fx/gpu_fx.tscn`, `tests/unit/test_neon_overdrive.gd` (new). Deletes
  `tests/unit/test_gpu_fx_stub.gd` (named here, so allowed).
- **Done when:** ARCHITECTURE.md section 6, items 0 to 2, all hold: `NeonOverdrive extends GpuFx`
  implements every hook, quality LOW/HIGH/ULTRA works, and `gpu_fx.tscn` uses it at
  HIGH. Off-GPU it reports `active=false` with a reason and renders nothing.
- **Tests:** `test_gpu_fx_contract.gd` passes unchanged. New tests:
  `test_overdrive_reports_implemented`, `test_overdrive_inactive_without_forward_plus`,
  `test_quality_scales_particle_budget`, `test_shockwave_queue_caps_at_eight`
  (these four run headless). `test_overdrive_active_on_gpu` calls `pending()` when
  `renderer_supported()` is false.

### GPU-2: Seeded render capture and frame-budget verifier (Gemini Neon)
- **Owns:** `tools/gpu_capture.gd` (new), `tools/gpu_verify.sh` (new),
  `src/gpu_fx/capture_probe.gd` (new), `tests/unit/test_capture_probe.gd` (new)
- **Done when:** `tools/gpu_verify.sh 5` on the T4 produces `captures/seed5_stats.json`
  (from `FrameStats.summary()`), `captures/seed5.avi`, and the A/B PNGs, and exits
  non-zero if any budget in ARCHITECTURE.md section 6 fails. `capture_probe.gd` is
  testable headless with fake frame times.
- **Tests:** `test_probe_collects_frames`, `test_probe_writes_summary_json`,
  `test_probe_fails_over_budget`. Manual on T4: the numbers and artifacts go in the
  PR description.

### GPU-3: Cross-system review of the GPU feature (Opus)
- **Owns:** `docs/reviews/gpu_review.md` (new)
- **Done when:** the reviewer (not the GPU-1 or GPU-2 author) re-runs
  `tools/run_tests.sh` and `tools/gpu_verify.sh 5` on the T4, checks every row of the
  verification table, confirms gameplay never depends on `GpuFx`, and records
  pass/fail with numbers.
- **Tests:** the review must cite `test_gpu_fx_contract.gd`,
  `test_neon_overdrive.gd`, `test_capture_probe.gd` and the `gpu_verify.sh` exit code.

## Juice

### JUICE-1: Snake gulp bulge and squash/stretch (SWE-2.1)
- **Owns:** `src/board/board_view.gd`, `tests/unit/test_board_view.gd` (new)
- **Done when:** after eating, a bulge travels from head to tail over about 0.4 s, and
  the head squashes on turns and stretches on straights. The bulge maths lives in a
  static helper `BoardView.bulge_scale(segment_index, age, length) -> float`, so it
  can be tested without drawing.
- **Tests:** `test_bulge_starts_at_head`, `test_bulge_reaches_tail_then_fades`,
  `test_no_bulge_without_recent_meal`.

### JUICE-2: Pooled popups and particles (DeepSeek Flash)
- **Owns:** `src/effects/effects.gd`, `tests/unit/test_effects_pool.gd` (new)
- **Done when:** score popups and CPU bursts reuse pooled nodes (32 popups, 24 particle
  emitters), and eating 100 fruit in a row creates no new nodes after warm-up.
- **Tests:** `test_popup_pool_reuses_nodes`, `test_burst_pool_reuses_emitters`,
  `test_child_count_stable_after_warmup`.

### JUICE-3: Camera punch-zoom rig (SWE-2.1)
- **Owns:** `src/effects/effects.tscn`, `src/effects/camera_rig.gd` (new, attached to the
  existing `Camera2D` node; keep the node name), `tests/unit/test_camera_rig.gd` (new)
- **Done when:** golden fruit punches the zoom to 1.06, a round clear to 1.1, and
  death to 1.15 with a slow return. The rig listens to `EventBus` itself, and shake
  stays in `effects.gd`.
- **Tests:** `test_golden_fruit_punches_zoom`, `test_zoom_returns_to_one`,
  `test_death_punch_is_largest`.

## Audio

### AUDIO-1: Adaptive procedural music (SWE-2.1)
- **Owns:** `src/audio/music_director.gd` (new), `src/audio/audio.tscn`, `tests/unit/test_music_director.gd` (new)
- **Done when:** a synthesized 4-bar loop (bass + hats, made with `SfxSynth` or an
  `AudioStreamGenerator`) has a tempo that follows the round's tick rate, adds a
  lead layer at combo 3 or more, and ducks in the shop. It uses the `Music` bus if
  present, otherwise Master.
- **Tests:** `test_tempo_tracks_tick_rate`, `test_combo_layer_toggles`,
  `test_ducks_during_shop`.

### AUDIO-2: Audio buses and SFX routing (DeepSeek Flash)
- **Owns:** `default_bus_layout.tres` (new, project root), `src/audio/audio_director.gd`,
  `tests/unit/test_audio_buses.gd` (new)
- **Done when:** Master, SFX and Music buses exist, all SFX players route to SFX,
  and a light compressor sits on Master.
- **Tests:** `test_buses_exist`, `test_sfx_players_use_sfx_bus`.
  `test_audio.gd` stays green, unchanged.
