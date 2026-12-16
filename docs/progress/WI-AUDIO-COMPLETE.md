# WI-AUDIO-COMPLETE — producer handoff

Use `EventBus.weapon_audio_requested.emit(cue)` **once per accepted fact** in
both perspectives. `archetype_id` (canonical or `archetype_` alias) and `phase`
are required. No new signal or mandatory fields:

- `build` on active build install, restore, change and swap commit. Supply
  `slot` (0/1), `revision` (monotonic per slot), `signature` (stable, change it
  or revision on replacement), `element_ids` and `modifier_ids` (selected ids
  in priority order, Array or PackedStringArray; audio_accent ids also valid).
  A repeated identical announcement is safe. Send `cancel` before removal to
  classic/no identity and on abandon/close. A restore needs fresh charge edges.
- `charge_start`, `charge_sustain`, `charge_threshold` are rising edges in
  that order. `release` ends charge; set `perfect: true` for overload or use
  `overload` directly (Solar overloaded release replaces ordinary release).
  `cancel` ends charge silently. Supply consistent slot/revision/signature on
  those facts to reject stale owners. Send `attack` per accepted volley and
  `impact` per accepted contact, using launch metadata for old shots. `reflect`
  uses explicit `perfect: true` for 1.15 pitch. Existing six Mirror/Solar hooks
  can coincide on the same tick, with matching phase and pitch.
- `evolution` / `synergy`: to pin the manifest's named variation, put its id
  first in `modifier_ids` for this event. Otherwise the family layer varies
  deterministically. `overdrive` means finale, not ready/start; send on finish.

Additional producer details: the lifecycle producer's optional `stage` integer
distinguishes successive thresholds (1–3) and stage 3 counts as overload. Its
`cancel.reason` is honored; send `replace` **from the old identity** before a
slot's revision resets, or `close` when discarding the whole rack. Build facts
must precede charge edges. A parked build can return through the rack signal
without repeating its build; this never resumes sustain. Identity finales also
consume `overdrive_finished` using the installed build (including the existing
1.5 pitch for >=30 conversions); send this first for that pitch. Both paths
share 40 ms deduplication. Without build metadata the old finale fallback stays.

## Implementation (Astra author, 2026-12-16, base `8d87929e`)

- `WeaponAudioBank` loads the 374 authored WAV entries at startup, canonicalizes
  six aliases onto the same hooks, maps modifier families via their data, and
  duplicates only sustain resources to enable forward looping. Static profiles
  remain non-playing metadata. `WeaponAudioRuntime` owns edges and bounded
  build selection. Attack = attack/body/element/up to two accents/tail; impact
  = impact plus at most one accent. Named evolution and synergy follow the
  manifest, finales use release v1 at reward priority for all twelve.
- `AudioDirector` admits every live layer through its existing DuckPlanner,
  TrackedBudget, SfxMix tables, 24 players and steal fades. The single sustain
  reserves a voice beyond the sample duration and is last among equal-tier
  steal candidates. Release/cancellation and lifecycle retirement release the
  budget id; protected warnings and damage retain precedence. Only successful
  admissions advance the cosmetic hash sequence. No gameplay RNG or callbacks.
- `AuditionPlan.build_events` follows Python's canonical recipes, accent-only
  modifiers, authored 1-based variations and FNV schedule. The dev scene uses
  `AuditionPlayback.plan/render` for actual manifest lengths, budget admission,
  delayed starts, fade segments and a limited mono preview. `AuditionPlan.run`
  retains the fixed-length diagnostic replay used by existing budget tests.
  The authorized existing test amendment changes only variation/recipe layer
  checks. No new media assets.

## Verification

`GODOT=/tmp/opencode/g48/Godot_v4.8-stable_linux.x86_64 XDG_DATA_HOME=/tmp/opencode/wi-audio-user tools/run_tests.sh -gdir=res://tests/audio`

Godot 4.8.stable.official.6b1d9928d / GUT 9.7.1, exit 0: **21 scripts,
112/112 passing, 5,393 assertions**, 17.168 s. No script/parse errors. Three
intentional `not_a_hook` warnings. Shutdown reports two leaked objects and one
resource; verbose targeted run identified `src/bullets/projectile_class_style.gd`
and GDScriptNativeClass, outside lease. Headless audition scene startup also
exited 0. First new test run exposed invalid fades of expired voices on build
change; retirement now skips expired slots and all nine new tests pass.

`tests/audio/test_identity_audio_lifecycle.gd` exercises all 12 families via
EventBus on real pooled directors, selections, 90-second loop accounting and
boundaries, ownership, stages, denials and tier protection, both legacy-event
orders, 24 evolution/14 synergy mappings, finales and authored names. Compared
Python `build_events` Solar seed 19 and `plan_report('solar_lance', ['split',
'chain', 'ricochet'], 4, 'dense_combat', 99)`: 281 admitted / 149 coalesced /
90 denied in both; checked limited GDScript preview in memory. No PCM identity
claim. No human listening, independent review, integrated producer gameplay or
CI claim; parent owns end-to-end side/rail verification and PR.
