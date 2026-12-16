# WI-AUDIO-RUNTIME — first-proof profile wiring

Base: `3fa0b009616b94841800a673b160b78c43ddbd61`
(`/home/mojo/projects/pew-identity`, `gameplay/weapon-identity`), 2026-12-16.
Route: OpenCode Go / DeepSeek Flash. No commits, pushes or subagents.

Lease touched (exact):
- `src/audio/audio_director.gd`
- `src/audio/sfx_mix.gd`
- new `src/audio/weapon_audio_profile.gd` + `.uid`
- new `tests/audio/test_archetype_weapon_audio.gd` + `.uid`
- `docs/progress/WI-AUDIO-RUNTIME.md`
- new `docs/integration/weapon_identity/audio_runtime_contract.md`

Not touched: `src/core/`, `src/weapons/`, `src/rearview/`, `src/audio/audition/`,
EventBus, assets/recipes/Python, existing tests. No Godot/engine/cache/import
command or test run was executed by this worker (parent runs tests after its
import pass).

## What was done

### `WeaponAudioProfile` (new, pure metadata + bounded cache)
- Resolves **all 12 archetype families** and all 12 `archetype_<id>` aliases
  to canonical recipe ids.
- Resolves all **14 authored layers** (`v1` for every layer; authored `v2` for
  `attack`, `impact`, `accent`, `charge_start`, `charge_threshold`, `release`,
  `reflect`, `overload`, `evolution`, `synergy`) to only
  `res://assets/audio/weapons/<recipe>__<layer>__v<1|2>.wav`; unknown
  recipes/layers/variations return no path (no v0/v3 or invented files).
- Declares `charge_sustain` as loop metadata but `loop_enabled: false` /
  `loops_enabled: false`; no loop is started.
- Bounded cache: `MAX_CACHE_ENTRIES = 48`, FIFO eviction, signature trimmed and
  capped at 160 chars, key `recipe|r<revision>[|signature]`; unknown archetypes
  are not cached. Cached plans are private; `profile_for`/`resolve_cue` return
  deep-isolated copies (nested dictionaries/arrays included) so callers cannot
  mutate the cache or another caller's copy. APIs `profile_for`, `resolve_cue`,
  `cache_size`, `resolution_count`, `cache_hit_count`, `cache_miss_count`,
  `clear_cache`.
- Pins the six accepted Mirror/Solar semantic hooks to distinct recipe/layer
  one-shots: Mirror capture -> `mirror_engine:reflect`, counter ->
  `mirror_engine:attack`, impact -> `mirror_engine:impact`; Solar release ->
  `solar_lance:release`, overload -> `solar_lance:overload`, impact ->
  `solar_lance:impact`. Capture carries the explicit perfect pitch convention
  `1.15` (normal `1.0`); audio never infers perfectness.

### `AudioDirector` + `SfxMix` wiring (actual first-proof path)
- New separate `_profile_streams` map for WAV-backed semantic hooks; legacy
  `_streams` and `hook_names()` remain legacy OGG/synth only (no fake OGG
  overrides and no `VoiceBudgetProbe.HOOK_TIERS` edit required).
- `_ready()` resolves all 12 profiles (metadata), loads the six hooks'
  authored v1/v2 WAVs from imported resources, and leaves legacy hooks/typing/
  warning queue/music tables intact.
- `play_at_time()` dispatches profile hooks through the actual `DuckPlanner` +
  `VoiceBudgetProbe.TrackedBudget` path with real stream length/pitch:
  global cap 24, per-tier caps and protected tiers 1/2 preserved; 40 ms
  coalescing keyed by hook; per-hook slot cap from authored-layer namespace;
  15 ms steal fade unchanged. Namespace rules live in `SfxMix`
  (`AUTHORED_LAYER_GAIN_DB`, `_TIER`, `_MAX_VOICES`, `_MIN_GAP`,
  `_PITCH_JITTER`): identity tier 4, reflect/accent/evolution/synergy tier 5,
  impact/overload tier 6, tail tier 7; pitch jitter zero.
- Pitch is preserved exactly for profile hooks (capture perfect stays `1.15`);
  variation selection is a deterministic audio-owned FNV hash of seed `0x5F7`,
  accepted `profile_plays` and hook; **no RNG draw or sequence increment** on
  denied/coalesced/throttled requests and no gameplay RNG anywhere.
- Added direct adapter/lifecycle APIs:
  `retire_archetype_audio(reason)`, `owned_profile_voice_count(now)`,
  `owned_loop_count()` (0), `profile_hook_names()`,
  `resolve_weapon_profile(...)`, `weapon_profile_cache_size()`.
- Lifecycle retirement connected to existing signals without emitting
  release/counter: `pause_toggled(true)`, `prompt_open_changed(true)`,
  `typing_segment_started`, `run_started`, `run_ended`, `player_died`,
  `sector_cleared`; direct `&"cancel"`/`&"close"` supported. Profile-owned
  slots release their VoiceBudget ids and are cleared; legacy voices remain
  untouched. No sustain loop is started from `charge_threshold` or any cue.
- **Review corrections (WI-AUDIO-RUNTIME-REVIEW):**
  - `weapon_rack_changed` is a display/refresh announcement, not a swap fact.
    The first announcement establishes the active slot without retiring; a
    same-slot weave/draft/install refresh preserves live cues; only an actual
    active-slot transition retires profile audio (reason `swap`). `run_started`
    re-arms first-announce slot establishment. Direct Apply/close consumers use
    the published retire API.
  - `tunnel_camera_changed` is handled as idempotent phase boundaries: blend
    `<= 0.0` is side phase and `> 0.0` is tunnel phase; only crossing the
    boundary retires once. Repeated intermediate blend updates preserve newer
    accepted cues, including during a tunnel transition and repeated 0.0
    return-side updates.
  - `WeaponAudioProfile` ownership is isolated deeply; nested dictionaries and
    arrays mutated by a caller do not affect the private cache or another
    caller's returned plan.

### Remaining contract publication
`docs/integration/weapon_identity/audio_runtime_contract.md` records:
- the implemented profile/cue mapping, namespace tier/gain tables and direct
  adapter API;
- exact remaining build/profile, fire/volley, accepted-impact, charge
  start/sustain/threshold/release/cancel, reflection-perfect, evolution/
  synergy/modifier/Overdrive facts needed by the next package;
- side/rail shared-fact requirements, loop-owner lifecycle retirement reasons,
  and the explicit no-loop deferral until those facts land;
- existing-test amendment boundaries and GDScript `AuditionPlan` parity pending.

## New named tests written (parent to execute after import)
`tests/audio/test_archetype_weapon_audio.gd`:
- `test_mirror_and_solar_cues_resolve_distinct_rendered_layers`
- `test_all_twelve_profiles_resolve_only_authored_filenames`
- `test_profile_cache_is_bounded_by_signature`
- `test_semantic_cues_are_bounded_by_audio_director_voice_budget`
- `test_denied_and_coalesced_profile_requests_leave_rng_untouched`
- `test_perfect_and_nonperfect_capture_are_one_cue_with_explicit_pitch`
- `test_profile_cache_returns_isolated_ownership_copies`
- `test_rack_slot_transition_retires_only_real_swap`
- `test_tunnel_phase_boundaries_are_idempotent`
- `test_cancel_swap_tunnel_and_close_retire_owned_audio`

They cover distinct Mirror/Solar authored cue layers, authored-only filenames
against `assets/audio/weapons/manifest.json` + imported resources, bounded
profile caching/aliases, deep-isolated returned plan ownership, actual
AudioDirector VoiceBudget global/protected tier/coalescing behavior,
denied/coalesced RNG/variant/pitch immutability, one cue + explicit 1.15
capture perfect pitch, first-announce/same-slot-refresh vs changed-slot
retirement, idempotent tunnel phase boundaries with newer-cue preservation, and
cancel/swap/tunnel/close retirement with zero owned loops and untouched
legacy/charge-threshold one-shot behavior.

## Failures / blockers / honesty
- No engine/import/test execution was permitted for this worker, so the new
  tests are **written and source-reviewed only**; parent must run them and
  existing audio suites. No pass claim is made here.
- Existing tests were kept read-only and no assertion blocked this bounded
  design: new WAV profile hooks stay out of `hook_names()` (avoids
  `test_sfx_bank.gd::test_every_hook_ships_a_rendered_override` OGG requirements)
  and out of `_streams` (avoids `test_voice_budget_wiring.gd` `_streams` ->
  `HOOK_TIERS` assertion). For the later full runtime package, explicitly
  request contract amendments under that package for old
  `tests/audio/test_audition_plan.gd` assertions that encode 0-based variations
  and modifier `impact`/`reflect` layer vocabulary if GDScript audition
  parity is taken; this ticket did not edit them.
- **Scope evidence:** source handoff only; not runtime/full layered completion,
  not side/rail shared-feature proof, not listening verification
  (**PENDING**), not engine/import evidence. Parent independently reviews/reruns.
