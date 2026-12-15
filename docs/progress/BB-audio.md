# BB-audio — item 4 contract

Own `src/audio/{audio_director,voice_budget_probe}.gd`, `src/weapons/weapon_system.gd`,
`tests/audio/test_ballet_weapon_audio.gd` and this note. Use existing events for
rendered finale and charge feedback. Preserve one voice per finale, budget
denials, simulation and balance. Audit archetypes, modifiers and charge.
Checks: `test_ballet_weapon_audio.gd`, `test_ballet_juice.gd`, `test_voice_budget_wiring.gd`,
`test_charge_wiring.gd`, audio/weapons suites (parent runs imports and GUT).

## Wired

- EVO-AUD-1/3: ten existing v1 one-shots via `AudioDirector.play` and the
  EVO-AUD-2/WIRE-AUD budget, duck planner and existing SFX pool. Three live
  `PewOverdrive` finales (Mirror, Solar, Graviton) select their release in
  place of the synth, preserving the count pitch and tier 3. Other finales or
  absent assets keep the synth. A denied play does not attempt a fallback.
- `WeavePresenter` already announces the actual stack. Accent the first new
  split, bounce (ricochet), pierce, chain, homing or return (returning) on a
  change at tier 5. No repeated accents on reordering or per projectile.
- EVO-CHG-1/WIRE-CHG: rising `ChargeWiring.stage_changed` edges request the
  shared Solar threshold sample at tier 3 via `sound_requested`; neither
  cancellation nor stage decay triggers it. Default F/LT still uses CombatKit's
  volley adapter, swap cancellation and autopilot bypass remain in place.

## Deferred and why

- EVO-ARCH-1/WPN: the four `data/archetypes` definitions have behavior tests
  but no live effect consumer. Running them would introduce new damage,
  projectile or field effects. The other eight A-series implementations
  explicitly await catalog admission and balance work (see their progress
  notes). Named finale volleys are independent of these behaviors.
- EVO-MOD-1/2: substituting FamilyComposer for WeaveVolley's max merge alters
  pattern counts and stacking (see `docs/evolution/WEAVE_CONVERGENCE.md`).
  No gameplay composer switch or new staged WeaponDef assignments: the latter
  would change firing, payload and heat semantics. Typing/modal/pause ownership
  belongs to the lifecycle callers named in `EVO-WIRE-CHG.md`, outside this lease.
- No Chrono finale or archetype attack/impact facts; no unambiguous perfect
  reflect event on EventBus. Don't infer these from generic hits or cancels.
  Sustain needs loop stop/retirement ownership. Remaining layers and variations
  stay available to the EVO-AUD-4 developer audition harness; no listening
  review or live mix approval claimed.

## Evidence

`python3 -B -m unittest tools/sfx/test_render_weapon_audio.py -v` passed 3/3
(manifest coverage, deterministic unclipped files, loops and size). Scoped
`git diff --check` clean. Added four GUT cases covering sample identity, fallback,
budget denial, modifier deduplication and charge cancellation. Parent owns
Godot import/UID generation and GUT results; CI pending.
