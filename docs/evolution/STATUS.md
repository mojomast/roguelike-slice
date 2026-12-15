# Status

Updated 2026-12-15 03:25 ET (wave 1 landed on main bb2542e). States: PLANNED → IMPLEMENTED → UNIT VERIFIED → WIRED →
INTEGRATION VERIFIED → GRAPHICALLY VERIFIED → PLAYTESTED. States change only with evidence.

| Feature | Ticket | State | Evidence |
|---|---|---|---|
| Projectile interaction classes (C) | EVO-REFL-1 | UNIT VERIFIED | test_projectile_class.gd 2/2; box 2026-12-15: named tests pass; full GUT 2276/2280 pass, 4 pending, 0 fail (main bb2542e + wave 1); bee att_2fcdf48988f3ad1b |
| Reflection of shipped projectiles (D1 fix) | EVO-REFL-1 | INTEGRATION VERIFIED (headless) | test_reflect_shipped_bullets.gd: the real enemy_round.tres is parried in a headless GameWorld and returns as a player shot; box 2026-12-15: named tests pass; full GUT 2276/2280 pass, 4 pending, 0 fail (main bb2542e + wave 1). Not yet graphically verified or playtested |
| Perfect reflection + chains | EVO-REFL-3 | INTEGRATION VERIFIED (headless) | test_reflect_chain.gd 2/2, test_perfect_reflect_feedback.gd 2/2 (real enemy_round, real CombatKit); full GUT wave 1+1b+2: 2301/2305 pass, 4 pending, 0 fail; not graphically verified or playtested |
| Parry rebinding | EVO-INP-1 | UNIT VERIFIED | test_input_profiles.gd 2/2, test_input_rebind.gd 2/2; full GUT wave 1+1b+2: 2301/2305 pass, 4 pending, 0 fail; no options UI yet, default unchanged |
| Archetype + effect-budget contracts | EVO-ARCH-1 | UNIT VERIFIED | test_archetype_defs.gd 1/1, test_effect_budget.gd 4/4; box 2026-12-15: named tests pass; full GUT 2276/2280 pass, 4 pending, 0 fail (main bb2542e + wave 1); not wired |
| Mirror Engine / Solar Lance / Graviton Well / Chrono Fracture | EVO-WPN-* | UNIT VERIFIED | test_mirror_engine_behaviour.gd 4/4, test_solar_lance_behaviour.gd 4/4, test_graviton_well_behaviour.gd 4/4, test_chrono_fracture_behaviour.gd 4/4; box 2026-12-15: full GUT wave 1+1b+2+3 2317/2321 pass, 4 pending, 0 fail; behaviour scripts only, not wired (EVO-WIRE-ARCH) |
| Archetypes A01, A05-A07, A09, A11, A12 (remaining) | later | PLANNED | — |
| Modifier families + compatibility | EVO-MOD-1, EVO-MOD-2 | UNIT VERIFIED | test_modifier_catalog.gd 4/4, test_family_composer.gd 3/3; box 2026-12-15: full GUT wave 1+1b+2+3+4 2331/2335 pass, 4 pending, 0 fail; not wired into WeaveVolley yet |
| Staged charge model | EVO-CHG-1 | UNIT VERIFIED | test_charge_stage_model.gd 4/4; box 2026-12-15: named tests pass; full GUT 2276/2280 pass, 4 pending, 0 fail (main bb2542e + wave 1); not wired (EVO-WIRE-CHG) |
| Charge path unification (D3) | EVO-WIRE-CHG | UNIT VERIFIED (wiring; cancel callers pending) | test_charge_wiring.gd 5/5; box 2026-12-15: full GUT waves 1-9 2356/2360 pass, 4 pending, 0 fail; pinned autopilot/tutorial tests unchanged; typing/modal/pause cancel callers and HUD/rumble/audio cues are follow-ups |
| Weapon audio composer (12 layers) | EVO-AUD-1 | UNIT VERIFIED | tools/sfx/test_weapon_composer.py 4/4; demo set rendered on the box; awaiting a listening review |
| Weapon audio runtime set | EVO-AUD-3 | UNIT VERIFIED | tools/sfx/test_render_weapon_audio.py 3/3; 70 WAVs in assets/audio/weapons, loudest -1.0002 dBFS, 1.65 MB; not played in game yet (WIRE-AUD); awaiting a listening review |
| Voice budget + coalescing | EVO-AUD-2, EVO-WIRE-AUD | WIRED; INTEGRATION VERIFIED (headless) | test_voice_budget.gd 3/3, test_voice_budget_wiring.gd 3/3 (real AudioDirector: every request through one budget, critical warnings survive dense combat, sparse traffic unchanged); box 2026-12-15: full GUT waves 1-6 2347/2351 pass, 4 pending, 0 fail; not listening-reviewed |
| Audio audition harness | EVO-AUD-4 | UNIT VERIFIED | test_audition_plan.gd 2/2, tools/sfx/test_audition_export.py 1/1; dev scene src/audio/audition/weapon_audition.tscn; box 2026-12-15: full GUT waves 1-6 2347/2351 pass, 4 pending, 0 fail; not listening-reviewed |
| Resolved difficulty profile (D5) | EVO-DIFF-1, EVO-WIRE-DIFF | WIRED; INTEGRATION VERIFIED (headless) | test_resolved_difficulty.gd 4/4, test_resolved_difficulty_wiring.gd 3/3 (real GameWorld.step, identity within 1e-6 for every level and default daily; daily/fixed ignore performance); box 2026-12-15: full GUT wave 1+1b+2+3+4 2331/2335 pass, 4 pending, 0 fail; no debug overlay yet; not playtested |
| Encounter director | EVO-ENC-1 | UNIT VERIFIED | test_encounter_director.gd 4/4; box 2026-12-15: full GUT wave 1+1b+2+3+4 2331/2335 pass, 4 pending, 0 fail; not wired into StageDirector |
| Optional risk escalation | EVO-RISK-1 | PLANNED | — |
| Route branch resources | EVO-BR-1 | UNIT VERIFIED | test_route_branch.gd 3/3; full GUT on wave 1 + 1b: 2286/2291 pass, 4 pending, 1 fail owned by EVO-TYP-1 (not landed); not wired |
| One complete branching level | EVO-BR-2 | UNIT VERIFIED (BR-2A route runtime) | test_route_runtime.gd 3/3 on a real TrackRuntime + neon_reef_fork_a (lane choice locks once, signage before trigger, checkpoint restore, branch-aware autoplay, run history entry); box 2026-12-15: full GUT waves 1-6 2347/2351 pass, 4 pending, 0 fail; not wired into GameWorld yet (BR-WIRE) |
| Rear-camera projection + collision | EVO-CAM-1 | UNIT VERIFIED | test_depth_projector.gd 2/2, test_rail_collision.gd 2/2; box 2026-12-15: named tests pass; full GUT 2276/2280 pass, 4 pending, 0 fail (main bb2542e + wave 1); spike doc REARVIEW_SPIKE.md recommends hybrid (C) |
| Rear-view ship art | EVO-ART-1 | UNIT VERIFIED | tests/assets/test_rearview_ship.py 2/2 (REARVIEW_SKIP_RENDER=1); contact sheet reviewed on the box; not in game yet |
| Neon Reef rear tunnel art | EVO-ART-2 | UNIT VERIFIED | tests/assets/test_rearview_neon_reef.py 2/2 (REARVIEW_SKIP_RENDER=1); tunnel_segment.glb 40 KB; not in game yet |
| Rear-view enemies, miniboss, branch scenery | EVO-ART-3A/3B/3C | UNIT VERIFIED | test_rearview_enemies.py 2/2, test_rearview_miniboss.py 2/2, test_rearview_neon_reef_branch.py 2/2 (REARVIEW_SKIP_RENDER=1); contact sheets reviewed on the box; not in game yet |
| Rear-view effects, weapon FX, maintenance tunnel | EVO-ART-3D/3E/3F | UNIT VERIFIED | test_rearview_vfx.py 2/2, test_rearview_weapon_fx.py 2/2, test_rearview_neon_reef_tunnel.py 2/2 (REARVIEW_SKIP_RENDER=1); contact sheets reviewed on the box; not in game yet |
| Side-view archetype projectile art | EVO-ART-3G | UNIT VERIFIED | tests/assets/test_archetype_projectiles.py 2/2 (REARVIEW_SKIP_RENDER=1); mirror shard, solar lance beam/charge, graviton well, chrono echo sprites; box 2026-12-15: full GUT waves 1-7 green; not in game yet |
| Playable rear-camera sequence | EVO-CAM-2/3 | UNIT VERIFIED (CAM-2 mode scaffold) | test_run_snapshot.gd 6/6, test_rear_transition.gd 3/3, test_rear_view_mode.gd 2/2 (snapshot returned exactly once, invulnerable transitions, reduced-motion path); dev scene src/rearview/rear_view_dev.tscn; box 2026-12-15: full GUT waves 1-5 2339/2343 pass, 4 pending, 0 fail; not wired into a level, not graphically verified; CAM-3 content pending |
| Typing combat rules | EVO-TYP-1 | UNIT VERIFIED | test_typing_combat_rules.gd 3/3, test_typing_docs.gd 3/3; full GUT wave 1+1b+2: 2301/2305 pass, 4 pending, 0 fail; not wired (EVO-TYP-2) |
| Typing combat wiring | EVO-TYP-2 | UNIT VERIFIED | test_typing_combat_wiring.gd 4/4, tests/typing 259/259; box 2026-12-15: full GUT waves 1-8 2351/2355 pass, 4 pending, 0 fail |
| Sim policies incl. dual-weapon swapper (D2) | EVO-SIM-1 | UNIT VERIFIED | test_dual_weapon_policy.gd 2/2; full GUT on wave 1 + 1b: 2286/2291 pass, 4 pending, 1 fail owned by EVO-TYP-1 (not landed); not wired |
| Balance lab reports | EVO-SIM-2/3 | PLANNED | — |

## Defects
See DEFECTS.md. D1–D6 confirmed on 570b4b8. D1 is fixed by EVO-REFL-1 (headless integration test). D3 and D5 have their models (CHG-1, DIFF-1) but are not wired yet; D2, D4 and D6 are open.

## Needs human testing
Audio quality (listening review), controller ergonomics for parry/charge, rear-camera motion comfort, typing onboarding.
