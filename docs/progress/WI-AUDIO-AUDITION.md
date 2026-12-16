# WI-AUDIO-AUDITION — progress note

Base: `3fa0b009616b94841800a673b160b78c43ddbd61`
(`/home/mojo/projects/pew-identity`, `gameplay/weapon-identity`), 2026-12-16.
Owner route: DeepSeek Flash (OpenCode Go only). No commits, pushes, subagents,
Godot/import commands, GDScript/runtime edits, or recipe/composer/bank edits.

Lease touched (exact):
- `tools/sfx/audition_export.py`
- `tools/sfx/test_audition_export.py`
- `docs/progress/WI-AUDIO-AUDITION.md`

Read-only: `tools/sfx/weapon_recipes.json`, `tools/sfx/weapon_composer.py`,
`assets/audio/weapons/` (including parent-generated `.import` metadata),
`/tmp/opencode/wi-audio-audit/before` (preserved untouched: 30 files, original
mtime 02:11–02:14).

## What was done

### Resolution and assets (1-based, aliases, authored layers only)
- `load_reference_config()` reads the recipe contract and overlays declarative
  maps (`aliases`, `variation_contract`, `element_recipes`, `accent_recipes`,
  `overdrive_finales`, `evolution_cues`, `synergy_cues`, `loudness`) from a
  directory manifest when present.
- Weapons resolve bare ids and `archetype_<id>` aliases to canonical archetype
  recipe ids; all 12 families accepted; unknown/non-weapon recipes raise
  `ValueError`.
- Modifier inputs resolve all 32 `ModifierCatalog.audio_accent` keys, all 6
  element ids, and the legacy `ricochet`/`pierce`/`perfect_reflect` recipes to
  their authored `accent` layer. Unknown inputs raise `ValueError`.
- Removed modifier `impact`/`reflect` requests: `MODIFIER_LAYERS` now contains
  only `['accent']` and every modifier/element event is `layer: "accent"` on an
  authored modifier/element recipe.
- Variations are authored **1-based** labels (`v1`, `v2`) selected by
  `variation_for(..., variation_labels)`; archetype layers without authored v2
  (for example `body`, `charge_sustain`, `tail`) always get `v1`; unsupported
  `v0`/`v3`/non-authored layer requests raise `ValueError`.
- Missing on-disk authored layers regenerate deterministically through the
  composer using `variation - 1` as the 0-based composer index and a 1-based
  filename; verified byte-identical to the committed WAV for every tested
  v1/v2/alias/modifier/element layer. Duration fallback matches the composer
  length formula exactly across all 374 committed WAVs (0 mismatches).

### Admission, real durations, steal lifetime and voice accounting
- `plan_report` / `render_plan` pass the **real** layer duration (from the WAV
  header if present, otherwise the exact deterministic composer length formula)
  into `VoiceBudget.request`, so admission/pruning/coalescing uses actual layer
  durations rather than fixed `LAYER_LENGTH_S`.
- Only events with `play: true` become voice records. Coalesced and denied
  events have no voice id, no sample load, zero mixed duration and are never
  passed to the mixer (spy test asserts loaded `(recipe, layer, variation)`
  triples equal the audible voice set).
- Offline pool/slot scheduling (24 slots, mirroring the 24-voice budget) keeps
  one non-overlapping audible segment per slot: new voices take free slots or
  wait for an existing segment, and a steal truncates/fades the active stolen
  voice over the bounded `STEAL_FADE_S = 0.015` s linear fade, starts the
  replacement after that fade on the same slot, and cancels voices stolen
  before their first audible sample. Thus actual mixed concurrency is bounded
  by 24 (verified from half-open intervals, per-slot non-overlap and rendered
  report). Voice records expose `start_s`, `end_s`, `full_duration_s`,
  `mixed_duration_s`, `slot`, `stolen_at_s`, `fade_end_s`; report exposes
  `played`, `coalesced`, `denied`, `canceled_before_start`, `stolen`,
  `mixed_voices`, `max_voices` (actual audible intervals), and
  `budget_max_voices` separately. `played == mixed_voices +
  canceled_before_start`, and `played + coalesced + denied == events_total`.
- `plan_report` returns the full event decisions plus `voices`/`windows` and
  actual/budget max voice counts; `plan_report` and `render_plan` validate
  weapon, modifiers, scenario, charge stage (integer 0..4), and seed (integer),
  raising clear `ValueError`s and nonzero CLI exits without writing output.
- Final mixes are written only from audible voice segments; a stolen voice is
  sample-truncated at its fade end and linearly ramped to zero.

### Raw overload vs final PCM / headroom
- Raw float mix is measured separately as `raw_peak_dbfs`,
  `raw_clipped_samples`, `raw_overload` before processing.
- The reviewed composer `master_bus()` applies the configured reference bus
  ceiling (`loudness.peak_dbfs`, with the exact integer-safe -1 dBFS ceiling)
  and limiter release (`40 ms`), reporting `limiter_reduction_db`,
  `limited_samples`, final PCM `peak_dbfs`, and final `clipped_samples`.
- Report also states `runtime_mixer_proof: false` and
  `listening_status: "pending"`; this is offline reference evidence only.

## Named regression tests (`tools/sfx/test_audition_export.py`)
Implemented and passing:
1. `test_authored_variation_and_alias_mapping`
2. `test_missing_layer_regenerates_identical_bytes_for_1_based_variation`
3. `test_denied_and_coalesced_events_are_silent`
4. `test_stolen_voice_retires_with_bounded_fade`
5. `test_all_twelve_dense_mixes_have_zero_final_clipping_and_bounded_actual_voices`
6. `test_export_is_deterministic_pcm_and_report`
7. `test_invalid_recipe_and_input_are_rejected`

The old assertion that dense output must clip was explicitly replaced under
this ticket. Tests now verify actual mixed voice intervals, per-slot overlap,
spy-checked sample loading, raw/final separation, byte parity, determinism and
validation.

## Commands and observed results

```
python3 -B -m unittest tools/sfx/test_audition_export.py \
  tools/sfx/test_weapon_composer.py \
  tools/sfx/test_render_weapon_audio.py \
  tools/sfx/test_weapon_audio_coverage.py -v
```

Observed: **Ran 20 tests in 109.108s — OK**:
- audition suite: 7/7 pass (`test_audition_export.py`, ~9.2 s alone)
- composer regression: 4/4 pass
- render regression: 3/3 pass
- coverage regression: 6/6 pass

Development failures fixed before final run:
- final quantized sample could be 1 LSB over `max_int` (`29204 > 29203`) from
  master ceiling rounding; switched limiter ceiling to the exact integer-safe
  dBFS ceiling (`max_int / 32768`) → all final peaks <= -1 dBFS and 0 final
  clips.
- test mistakenly expected `element_burn:element` to be unauthored (it is an
  authored element layer); replaced with an unauthored element `body` layer
  check.
- a ~1e-17 s float overlap between an expiring budget voice and a replacement
  slot segment caused a transient reported 25-voice count on one recipe; strict
  slot pruning plus per-slot segment snapping removed overlap; all 12 dense
  recipes now report and recompute actual max 24.

## Fixed after package (new directory; before preserved)

Created only under `/tmp/opencode/wi-audio-fixed/`:
```
python3 -B /tmp/opencode/wi-audio-fixed/build_package.py \
  --out /tmp/opencode/wi-audio-fixed/after
python3 -B /tmp/opencode/wi-audio-audit/compare_packages.py \
  /tmp/opencode/wi-audio-audit/before/manifest.json \
  /tmp/opencode/wi-audio-fixed/after/manifest.json \
  > /tmp/opencode/wi-audio-fixed/compare.json
```

Actual outputs:
- `/tmp/opencode/wi-audio-fixed/after`: **84 scenario WAVs + manifest.json =
  85 files**, 12/12 archetypes resolved, 0 missing; `build_summary.json` saved.
- final clipping: **0 clipped WAVs, 0 clipped samples** across all 84 outputs;
  final max peak `-1.0007 dBFS`; limiter engaged on 6 dense WAVs, max reduction
  `-2.9973 dB`.
- raw pre-limiter overload: 4 dense WAVs had raw clipped samples
  (`chrono_fracture` 1, `phase_guillotine` 1, `prismatic_choir` 7,
  `storm_harvester` 20; max raw peak `+1.9968 dBFS`), all reduced to 0 final
  clipped samples.
- actual maximum concurrent voices: `single_c0` 5, `charge_c1` 6, `charge_c2`
  7, `charge_c3` 7, `charge_c4` 9, `mods_compare` 11, `dense` **24** (max
  budget max also 24); never above `BUDGET_MAX_VOICES`.
- aggregate events/decisions across 84 clips: events 5940, played 3298,
  coalesced 1574, denied 1068, canceled-before-start 668, stolen-after-start
  1184, mixed audible voices 2630.
- preserved before (`/tmp/opencode/wi-audio-audit/before`): 30 files untouched,
  including 28 clipped WAVs (max 42,393 clipped samples) from the pre-fix
  4-archetype/unbounded exporter; `compare.json` records before vs after.

## Parity / listening / remaining
- **GDScript parity is PENDING, not claimed.** `src/audio/audition/audition_plan.gd`
  and the runtime audio/audition scene were untouched by this lease; they still
  contain the older 4-variation/0-based/generic-length/modifier-layer contract
  and are a later runtime integration responsibility. This offline exporter is
  not a runtime-mixer proof or shared side/rail runtime proof.
- **Listening remains PENDING**; no audio device/human listening verification
  was performed and numerical metrics are not perceptual quality evidence.
- Parent independent review/rerun remains; no engine/import/commit/push actions
  were taken.
