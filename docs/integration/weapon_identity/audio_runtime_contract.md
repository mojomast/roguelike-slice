# WI-AUDIO-RUNTIME — first-proof audio contract and remaining facts

Status: **bounded first-proof runtime wiring implemented**, 2026-12-16.
Scope: authored profile metadata + six accepted Mirror Engine/Solar Lance
semantic hooks through `AudioDirector`/`SfxMix`. GDScript `AuditionPlan` parity,
remaining fourteen families' live cues, modifiers/evolutions/synergies and
sustain loops are **not** claimed complete here. No engine/import command was
run by the worker; parent runs the audio suites after its import pass. Human
listening remains **PENDING**.

## 1. Authored profile resolver (`src/audio/weapon_audio_profile.gd`)

`WeaponAudioProfile` is pure metadata + a deterministic bounded cache (no RNG,
no audio device, no stream loading). The cache owns private canonical plans;
public `profile_for`/`resolve_cue`/`cue_spec` return deep-isolated copies, so
nested dictionary/array mutation by a caller cannot affect cached data or
another caller:

- **All 12 families** are resolved: `mirror_engine`, `solar_lance`,
  `graviton_well`, `chrono_fracture`, `blood_bloom`, `orbital_foundry`,
  `phase_guillotine`, `prismatic_choir`, `singularity_driver`,
  `storm_harvester`, `thunder_cathedral`, `void_anchors`.
- **Declarative aliases**: `archetype_<id>` -> `<id>` for all 12 families;
  aliases hit the same canonical cache entry.
- **Authored layers/variations**: all 14 layers (`attack`, `body`, `element`,
  `accent`, `charge_start`, `charge_sustain`, `charge_threshold`, `release`,
  `impact`, `tail`, `reflect`, `overload`, `evolution`, `synergy`) resolve
  `v1`; only the ten authored v2 layers (`attack`, `impact`, `accent`,
  `charge_start`, `charge_threshold`, `release`, `reflect`, `overload`,
  `evolution`, `synergy`) resolve `v2`. Paths are exclusively
  `res://assets/audio/weapons/<recipe>__<layer>__v<1|2>.wav`; unknown
  recipes/layers/variations return no path (no v0/v3 or invented files).
- `charge_sustain` is flagged `loop: true` but `loop_enabled: false` and
  profile-level `loops_enabled: false`; no loop is started in this milestone.
- **Bounded cache**: `MAX_CACHE_ENTRIES = 48`; key is canonical
  `<recipe>|r<revision>` or `<recipe>|r<revision>|<signature>` with signature
  trimmed/truncated to `MAX_SIGNATURE_CHARS = 160`; FIFO eviction; unknown
  archetypes return `{}` without caching. APIs:
  `profile_for(archetype_id, signature := "", revision := 0)`,
  `resolve_cue(hook, signature := "", revision := 0)`, `cache_size()`,
  `resolution_count()`, `cache_hit_count()`, `cache_miss_count()`,
  `clear_cache()`; static helpers `canonical_archetype`, `authored_variations`,
  `authored_path`, `is_semantic_hook`, `semantic_hooks`, `cue_spec`.

## 2. Six pinned semantic hooks (implemented now)

AudioDirector maps the six accepted facts pinned by `runtime_contract.md` to
distinct authored recipe/layer one-shots (v1/v2 authored variation selected
deterministically after admission):

| Hook | Recipe | Layer | Notes |
|---|---|---|---|
| `archetype_mirror_engine_capture` | `mirror_engine` | `reflect` | Explicit pitch convention: `1.15` perfect, `1.0` non-perfect |
| `archetype_mirror_engine_counter` | `mirror_engine` | `attack` | One accepted counter-volley reservation |
| `archetype_mirror_engine_impact` | `mirror_engine` | `impact` | Accepted Mirror damage contact |
| `archetype_solar_lance_release` | `solar_lance` | `release` | Accepted Solar beam spawn request |
| `archetype_solar_lance_overload` | `solar_lance` | `overload` | Accepted stage-3 request (replaces release) |
| `archetype_solar_lance_impact` | `solar_lance` | `impact` | Accepted Solar damage contact |

- The hooks are existing `EventBus.sound_requested(hook, pitch)` emissions from
  the pinned executor; AudioDirector consumes them through the actual
  `AudioDirector.play_at_time` → `DuckPlanner` → `VoiceBudgetProbe.TrackedBudget`
  path. They are **not** added to `AudioDirector.hook_names()` and require no
  fake OGG overrides (`_streams` stays the legacy OGG/synth map; WAV-backed
  profile cues live in a separate `_profile_streams` map populated only from
  authored imported `.wav` paths).
- `AudioDirector._ready()` resolves all 12 profiles (metadata only) into its
  bounded `_weapon_profiles` cache, loads the six hooks' authored v1/v2 WAVs,
  and prewarms nothing else.
- **Duration/admission**: WAV stream length at the requested pitch is passed to
  `VoiceBudget`; global cap remains 24, tier caps and protected tiers 1/2 stay
  owned by `VoiceBudget`. Monotonic clock, legacy throttle, pool slots and
  15 ms steal fade remain unchanged.
- **Namespace rules** in `SfxMix`: `AUTHORED_LAYER_TIER` uses 4 identity,
  5 modifier (`reflect`/`accent`/evolution/synergy), 6 routine impact
  (`impact`/`overload`), 7 cosmetic (`tail`); `AUTHORED_LAYER_GAIN_DB`,
  `AUTHORED_LAYER_MAX_VOICES`, `AUTHORED_LAYER_MIN_GAP` and
  `AUTHORED_LAYER_PITCH_JITTER` (all zero) are looked up by resolved layer.
  Legacy `gain_db/max_voices/min_gap/pitch_jitter` tables are unchanged.
- **Variation/pitch RNG**: semantic hooks preserve the requested pitch exactly
  (so explicit capture perfect `1.15` is never jittered). Variation selection is
  a deterministic FNV-1a hash of audio seed `0x5F7`, accepted `profile_plays`
  sequence and hook; `profile_plays` increments only after budget admission.
  No `_rng` draw and no variation-sequence/page increment occurs on denied,
  coalesced or throttled requests; gameplay RNG is never touched.
- **Perfectness**: only the explicit capture hook pitch `1.15` represents a
  perfect reflection. AudioDirector never infers perfectness from `cancel`,
  generic collisions, or legacy `perfect_reflect`; one accepted capture fact
  emits one cue and no extra cancel/reflect cue.
- **Sustain loops deferred**: no `charge_sustain` or other loop is started;
  generic `charge_threshold` remains the existing legacy one-shot from
  `ChargeWiring` and cannot start an orphan loop. `owned_loop_count()` is 0.

## 3. Retirement and direct adapter API

`AudioDirector` now exposes for this package and the next integration step:

```gdscript
func retire_archetype_audio(reason: StringName = &"close") -> void
func owned_profile_voice_count(now: float) -> int
func owned_loop_count() -> int
func profile_hook_names() -> Array[String]
func resolve_weapon_profile(archetype_id: StringName,
        signature: String = "", revision: int = 0) -> Dictionary
func weapon_profile_cache_size() -> int
```

`retire_archetype_audio` retires only profile-owned pool slots: releases their
`VoiceBudget` ids, clears their hook/end state, starts the existing bounded fade
and clears `_last_played` for those hooks. It emits no release/counter cue and
leaves legacy voices untouched. Existing signals invoke it with boundary-aware
rules:

- `weapon_rack_changed` is a display/refresh announcement, not a swap fact. The
  first announcement establishes the active slot without retiring; a same-slot
  weave/draft/install refresh preserves live cues; only an **actual active-slot
  transition** retires owned profile audio (reason `swap`). `run_started`
  re-arms first-announce establishment. Direct Apply/close consumers that know
  a build changed should call `retire_archetype_audio` themselves.
- `tunnel_camera_changed` uses idempotent phase boundaries: blend `<= 0.0` is
  the side phase and `> 0.0` is the tunnel phase. Only crossing the boundary
  retires once (`tunnel` on entry, `tunnel_return` on return); repeated
  intermediate blend frames (and repeated `0.0` returns) are no-ops and preserve
  newly accepted cues after the perspective owner switched.
- `pause_toggled(true)` → `pause`; `prompt_open_changed(true)` → `modal`;
  `typing_segment_started` → `typing`; `run_started` / `run_ended` /
  `player_died` / `sector_cleared` → `run_start` / `run_end` / `death` /
  `sector_clear`.

Direct side/rail owners can also call `retire_archetype_audio(&"cancel")` or
`&"close"` (and should on charge cancel/abandon/exit; no new EventBus signal is
added by this lease). Cancel/swap/close never emit `release`/`counter` cues.

## 4. Exact remaining build/fire/charge/impact contract (not yet wired)

These facts are required before the next package can play bounded multi-layer
build profiles/loops. They are **not** inferred from the six hook names,
`weapon_rack_changed` compact strings, generic `charge_threshold`, or legacy
`cancel`.

### 4.0 Proposed direct adapter surface for the next package (not implemented here)

No core/EventBus/weapon/rail edit is in this lease. The next package should add
these direct methods to `AudioDirector` (or the equivalent pinned EventBus
signals under its own contract; side and rail must emit the same schema after
accepted gameplay facts only):

```gdscript
func apply_weapon_build_fact(fact: Dictionary) -> Dictionary
func note_weapon_fire_fact(fact: Dictionary) -> void
func note_weapon_impact_fact(fact: Dictionary) -> void
func note_weapon_charge_fact(fact: Dictionary) -> bool
# already implemented in this ticket:
func retire_archetype_audio(reason: StringName = &"close") -> void
```

`apply_weapon_build_fact` validates the build fields in §4.1, resolves/caches
the bounded profile once per canonical signature/revision, and returns that
profile (empty on invalid/stale revision, no RNG/state change on refusal).
`note_weapon_fire_fact`/`note_weapon_impact_fact` resolve bounded layers for
admitted events per §4.2/§4.3; `note_weapon_charge_fact` returns whether the
charge fact was accepted and owns loop start/stop/retirement per §4.4. Final
method names/EventBus signals must be pinned by the runtime owner before
merging; the schemas below are the required information, not optional hints.

### 4.1 Build/profile fact (blocking layered profile + loops)
Provide from the authoritative side/rail build owner after actual swap commit,
build/draft/fusion change or sector restore (nearest available direct call:
add a future leased adapter method or EventBus signal, coordinated with
core/EventBus owner):
- `revision: int` (monotonic build revision), `active_slot: int` (`0..1`),
  `archetype_id: StringName`, `profile_signature: String` (canonical sorted
  picks), `element_id`, `delivery_id`, `movement_id`, `transformation_id`,
  bounded `element_ids`/`trigger_ids` (<=3 each), `evolution_ids` (0..2),
  `synergy_ids` (<=1 named combo), optional `element_stacks`.
- Audio resolves this once through `WeaponAudioProfile.profile_for(...)`
  (signature/revision cached; bounded 48 entries) and rejects stale revisions.
  No profile/loop may start before this fact; route/typing/pause/swap do not
  reconstruct gameplay state.

### 4.2 Fire / volley fact
Required for all 12 families (one fact per trigger/volley, never per option,
pellet or projectile):
- `revision`, `weapon_id`, `kind`, `option_count`, `active_slot`, accepted
  trigger tick/sequence. Bounded layer set: `attack` + optional `body` +
  optional `element` + <=2 modifier `accent` layers + optional `tail` (<=6
  one-shots total); tiers: identity 4, modifier 5, tail 7; no gameplay RNG
  feedback and no per-shot node/player allocation.

### 4.3 Impact fact
Required once per **accepted** damage contact per target/event tick; rejected
armor/weakpoint/dead/invulnerable contacts emit nothing, and overlaps/beam
probes must not emit per probe:
- `revision`, `active_slot`, `archetype_id`, `target_id`, `accepted: true`,
  `trigger_depth`, `element_id` if any, `tick/sequence`. Bounded layers:
  `impact` (tier 6 routine) + optional element/modifier `accent` (tier 5), max
  2 layers per contact; coalesced by `(recipe, layer)` in the 40 ms budget
  window and per target/event tick at source. Existing Mirror/Solar impact hooks
  already follow the source coalescing rule (`_sound_once` per tick).

### 4.4 Charge lifecycle fact
Required from side `WeaponSystem` and rail `Weapons`/`ChargeWiring` with the
same schema, replacing generic reliance on `charge_threshold`:
- `kind`, `stage`/`previous_stage` (rising-edge dedupe), `reason`, `perfect`,
  `overheld`, `weapon_id`, `slot/active_slot`, `owner_token`, `tick`.
- Stage 1 → one `charge_start` one-shot; stage 2 → start/stop exactly one
  `charge_sustain` loop only with an owner lease; stage 3/overload-ready →
  one `charge_threshold` one-shot; accepted release → `release` (plus
  `overload` only for perfect/overheld), retiring the loop first; cancel
  (`swap/modal/pause/typing/tunnel/exit/close/abandon`) → no release and retire
  any owned loop/voices. Do not start a loop while paused/modal; do not resume
  stale loops on modal/pause end. Until this fact + owner lease lands,
  `charge_sustain` and all loops remain disabled (`owned_loop_count() == 0`).
- Direct adapter retirement can be called today via
  `retire_archetype_audio(reason)`; build/charge facts need a future explicitly
  leased EventBus/adapter addition (core/EventBus are outside this ticket).

### 4.5 Reflection/perfect, evolution/synergy, modifiers/Overdrive
- Reflection: only an explicit runtime fact with `perfect: bool` selects
  capture pitch 1.15; ordinary is 1.0; never infer from cancel/collision and
  never add a second perfect cue.
- Evolution/synergy/modifier/element/Overdrive cues await build/family facts
  and the modifier/element maps; the reviewed profile metadata already resolves
  all authored archetype layer paths, while runtime modifier/element accent
  profiles and evolution/synergy/Overdrive lifecycle cues are **not** wired in
  this bounded first-proof ticket.
- Side and rail must emit the same facts; `AudioDirector` must be the sole
  SFX voice/mix owner; no new autoload.

## 5. Evidence boundary
- Offline/Python sound production and audition work are separate tickets;
  this lease does not edit assets/recipes/Python or run Godot/import.
- Existing tests stay read-only. No existing assertion blocked this bounded
  wiring: new WAV hooks stay out of `hook_names()` (so `test_sfx_bank`'s
  OGG-override assertion is untouched) and out of `_streams` (so
  `test_voice_budget_wiring`'s legacy `HOOK_TIERS` loop is untouched). If a
  future package adds WAV hooks to those legacy maps it must request explicit
  contract amendments for those named assertions, plus the old
  `test_audition_plan.gd` assertions that encode 0-based variations and
  modifier `impact`/`reflect` layers (GDScript parity remains pending).
- Source handoff is not runtime integration proof, listening verification or
  full layered-runtime completion. Parent independently runs GUT/audio suites
  after its import pass; human listening remains pending.
