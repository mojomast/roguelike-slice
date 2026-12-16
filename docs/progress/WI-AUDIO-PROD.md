# WI-AUDIO-PROD — progress note

Base: `3fa0b009616b94841800a673b160b78c43ddbd61`
(`/home/mojo/projects/pew-identity`, `gameplay/weapon-identity`), 2026-12-16.
Owner/mode: OpenCode Go / DeepSeek Flash only. No commits, pushes or subagents.

Lease touched (exact Lease A files):
- `tools/sfx/weapon_recipes.json`
- `tools/sfx/weapon_composer.py`
- `tools/sfx/render_weapon_audio.py`
- `tools/sfx/test_weapon_composer.py`
- `tools/sfx/test_render_weapon_audio.py`
- new `tools/sfx/test_weapon_audio_coverage.py`
- `assets/audio/weapons/*.wav`, `manifest.json`, `README.md` (generated)
- this progress note

Not touched: `src/`, `data/`, `tests/`, any GDScript test, `audition_export.py`,
`test_audition_export.py`, engine/import, or `.import` files. No Godot command
was run. Baseline audit directory `/tmp/opencode/wi-audio-audit/before` was
preserved read-only (30 files); own outputs are under
`/tmp/opencode/wi-audio-prod/`.

## What was done

### Recipe/content coverage (49 recipes, 14 layers)
- **12 archetype recipes**, all with all 14 layers (`attack`, `body`, `element`,
  `accent`, `charge_start`, `charge_sustain`, `charge_threshold`, `release`,
  `impact`, `tail`, `reflect`, `overload`, `evolution`, `synergy`):
  `mirror_engine`, `solar_lance`, `graviton_well`, `chrono_fracture`,
  `blood_bloom`, `orbital_foundry`, `phase_guillotine`, `prismatic_choir`,
  `singularity_driver`, `storm_harvester`, `thunder_cathedral`, `void_anchors`.
  - Existing 4 archetypes kept their authored layers/timbres and stable
    filenames; `evolution`/`synergy` were added.
  - 8 new archetypes were authored with distinct synthesis/rhythm/envelope
    fantasies: organic plucks/formants (Blood Bloom), inharmonic anvil clanks and
    gated ratchets (Orbital Foundry), band-swept air slices (Phase Guillotine),
    detuned choir stacks/prism bells (Prismatic Choir), compressed sub-FM charge
    (Singularity Driver), dry graze sparks/gated static (Storm Harvester), organ
    stacks/bells/rolling brown thunder (Thunder Cathedral), hollow sub thumps and
    dark fields (Void Anchors).
- **Declarative aliases**: `aliases` maps all 12 `archetype_<id>` values from
  `ArchetypeDef.audio_recipe` to recipe `<id>` (`archetype_mirror_engine` ->
  `mirror_engine`, etc.).
- **31 modifier accent recipes**: original 7 legacy recipes retained
  (`split`, `ricochet`, `pierce`, `chain`, `homing`, `returning`,
  `perfect_reflect`) and 24 new authored accents. `accent_recipes` maps all **32**
  `ModifierCatalog.audio_accent` keys: `split`, `chain`, `homing`, `returning`
  to their legacy recipes; `burn`, `freeze`, `poison`, `void` to the matching
  element recipe's `accent` layer; the other 24 to dedicated recipes named by
  key (`beam`, `fuse`, `orbit`, `deploy`, `echo`, `teleport`, `curved`, `wave`,
  `corkscrew`, `boomerang`, `gravity`, `pulse`, `field`, `bank`, `reflect`,
  `temporal`, `plasma`, `shatter`, `swap`, `shield_break`, `graze`, `impact`,
  `charge`, `combo`).
- **6 element recipes** (`kind: element`): `element_bleed`, `element_burn`,
  `element_freeze`, `element_poison`, `element_shock`, `element_void`, each with
  `element` + `accent` layers; `element_recipes` maps the 6 layer element ids
  (`bleed`, `burn`, `freeze`, `poison`, `shock`, `void`).
- **Evolution/synergy/Overdrive cues**: `evolution_cues` covers all 24
  archetype evolution ids (archetype `evolution` v1/v2); `synergy_cues` covers
  all 14 `WeaveComboDef` combos (archetype `synergy` v1/v2);
  `overdrive_finales` covers the 7 `PewOverdrive` finales (recipe `release` v1:
  `mirror_engine`, `solar_lance`, `graviton_well`, `phase_guillotine`,
  `prismatic_choir`, `singularity_driver`, `thunder_cathedral`).

### Composer and loudness/headroom
- Extended standard-library composer with new deterministic voices/primitives:
  `pluck` (tonal+noise Karplus-Strong), `stack` (detuned unison), `formant`
  (parallel SVF vowel resonators), `sweep_noise` (SVF band/low/high noise
  sweeps), `spark` (sparse crackle), `arp` (rhythmic note sequences), plus
  `ring_hz/ring_mix`, `ratio_end` FM, waveform/duty/phase LFO including rhythmic
  gating, per-layer target overrides and bus limiter/headroom helpers.
- Replaced peak-only normalization with editable **short-term loudness targets**
  (`loudness.metric = loudest_30ms_rms_dbfs`): each layer is RMS-matched on its
  loudest 30 ms unweighted window to `loudness.targets[layer]`, then peak-limited
  under `loudness.peak_dbfs = -1.0` if needed (`limit_peak` instant attack /
  40 ms release; `master_bus` reusable reference bus stage). Manifest records
  `loudness_dbfs`, `target_loudness_dbfs`, `loudness_error_db`,
  `limiter_reduction_db`, `peak_dbfs`, overall `rms_dbfs`, loop flag.
- Sustain loops (`charge_sustain`) target `-17.5 dBFS`, within 0.5 dB of attack
  `-17.0` and equal to body `-17.5`; stated tolerance
  `sustain_balance_tolerance_db = 1.5`.
- Fixed variation labels to **1-based** `v1`, `v2` in composer CLI, renderer
  filenames and manifest (`variation_labels: "v1-based"`); rendering covers all
  14 archetype layers as `v1` and `v2` for `attack`, `impact`, `accent`,
  `charge_start`, `charge_threshold`, `release`, `reflect`, `overload`,
  `evolution`, `synergy`; `charge_sustain` is v1 loop only. Modifier accents and
  element `element`/`accent` render `v1`/`v2`.

### Committed bank and measured results
- `assets/audio/weapons/`: **374 WAVs + `manifest.json` + `README.md` = 376
  files**; WAV bytes `10,338,172` (`9.86 MiB`), total folder bytes `10.52 MB`
  (`10.03 MiB`) under the updated `12 MiB` (`SIZE_BUDGET_BYTES`) budget.
- All 70 original stable WAV filenames are present (4 original archetype layers
  + 7 original modifier accents); 0 `.import` files rendered by this lease.
- No duplicate SHA-256 among the 374 WAVs; 0 clipped individual samples; max
  peak `-1.0452 dBFS`; max loudness error `0.0004 dB`; 0 layers needed limiter
  reduction in the final bank; 12/12 sustain loops pass seam/head/tail checks.
- Identity metrics from committed assets: attack spectral centroids span
  `126–5828 Hz` across the 12 archetypes; every archetype recipe uses >=3
  distinct voice types and >=2 envelope kinds; global recipes use 6+ voice
  types; minimum v1/v2 loudest-window spectral similarity `0.914` with bounded
  variation config (`detune <= 6 cents`, attack jitter 12%, decay jitter 8%,
  gain jitter 0.8 dB).
- Render command (deterministic, byte-identical repeat renders verified):
  `python3 tools/sfx/render_weapon_audio.py` (~11.4 s observed).

## Failures encountered and fixes (causal)
1. Initial full-file RMS loudness target over-boosted sparse arp/pluck/spark
   layers and drove the limiter to `-20 dB` (max RMS error `1.55 dB`). Switched
   to stated `loudest_30ms_rms_dbfs` target; final max loudness error `0.0004 dB`,
   limiter reduction 0 in the bank.
2. Initial gated sustain LFOs failed loop seam/head-tail RMS checks
   (`orbital_foundry`, `phase_guillotine`); detuned looping stacks caused beat
   nulls (`prismatic_choir`, `thunder_cathedral`). Changed new loop LFOs to
   smooth periodic sine with integer cycles, used formant/detune-stable loop
   arrangements; all 12 loops pass.
3. Variation spectral test sampled an inactive middle window of long decay/echo
   tails and random `stack`/pluck phases varied too much. Changed test spectral
   profile to the loudest 2048-sample window, made stack phase spread and pluck
   excitation deterministic (bounded variation), kept seeded detune/envelope
   jitter; min v1/v2 similarity `0.914` (threshold `0.8`).
4. Coverage test initially rejected element-backed accent keys (`burn`, etc.)
   as non-modifier; corrected assertion to accept `modifier` and `element`
   recipes with `accent` layer. Dense reference mix updated to a 40-shot stress
   mix through `master_bus`; final mastered mix has 0 clipped samples.

## Commands and observed test results
All four Python suites (leased three + untouched `test_audition_export.py`)
were run together:

```
python3 -B -m unittest tools/sfx/test_weapon_composer.py \
  tools/sfx/test_render_weapon_audio.py \
  tools/sfx/test_weapon_audio_coverage.py \
  tools/sfx/test_audition_export.py -v
```

Observed: `Ran 14 tests in 88.094s` — **OK**:
- `test_weapon_composer.py`: 4/4 pass (`test_every_recipe_has_all_twelve_layers`,
  `test_render_is_deterministic_and_unclipped`,
  `test_variations_differ_but_share_identity`,
  `test_sustain_loop_is_seamless`);
- `test_render_weapon_audio.py`: 3/3 pass
  (`test_rendered_set_matches_manifest_and_recipes`,
  `test_render_is_byte_identical_and_unclipped`,
  `test_sustain_loops_are_seamless_and_size_budget_holds`);
- new `test_weapon_audio_coverage.py`: 6/6 pass with the six contract names:
  `test_all_twelve_archetype_recipes_have_twelve_plus_layers`,
  `test_all_modifier_accent_keys_resolve_to_authored_accent`,
  `test_evolution_and_synergy_layers_render_deterministically`,
  `test_layer_loudness_targets_and_reference_mix_headroom`,
  `test_variation_file_labels_match_runtime_contract`,
  `test_render_manifest_has_no_orphan_or_missing_assets`;
- untouched `test_audition_export.py`: 1/1 pass (dense fresh render still
  reports clipped samples > 0 as encoded by its current contract).

## After audition package (actual, not overstated)
Command:
```
python3 -B /tmp/opencode/wi-audio-audit/build_package.py \
  --out /tmp/opencode/wi-audio-prod/after
python3 -B /tmp/opencode/wi-audio-audit/compare_packages.py \
  /tmp/opencode/wi-audio-audit/before/manifest.json \
  /tmp/opencode/wi-audio-prod/after/manifest.json \
  > /tmp/opencode/wi-audio-prod/compare.json
```
Actual output:
- before (preserved): 4/12 archetypes, 28 WAVs, 28 clipped WAVs, max 42,393
  clipped samples;
- after: **12/12 archetypes (0 missing), 84 WAVs**, 0 errors;
- per scenario: all 12 `single_c0`, all 12 `charge_c1..c4`, all 12
  `mods_compare` have **0 clipped samples**; all 12 `dense` scenarios still
  report clipping in the legacy unfixed summation exporter (182–7406 samples;
  max 7406 `chrono_fracture`), `peak_dbfs -0.0`, RMS `-11.6..-6.5 dBFS`.
- Therefore the Lease A audit sentence "build_package after must show 0 clipped
  WAVs" is **not achieved / not claimed** while `audition_export.py` /
  `build_package.py` keep unfixed raw-event summation. Their dense clip counts
  dropped substantially (max 7,406 vs 42,393 before) and non-dense scenarios are
  clean; fixing the exporter/mix headroom is owned by the runtime lease, and
  `test_audition_export.py` still explicitly requires dense clipping > 0.

## Production contract handoff for runtime/audio integration
- Assets are `<recipe>__<layer>__v<k>.wav`, 16-bit mono 44.1 kHz, **1-based**
  `v1..v2`; `charge_sustain` is the only loop (`loop: true`, v1 only). Do not
  assume v0 or 0-based labels.
- Resolve `ArchetypeDef.audio_recipe` (`archetype_<id>`) via `manifest.aliases`
  / recipes `aliases`; example: `archetype_mirror_engine` ->
  `mirror_engine__attack__v1.wav`.
- Example mappings in `manifest.json`:
  - element `void` -> `element_void__element__v1.wav` (element) /
    `element_void__accent__v1.wav` (accent);
  - accent key `burn` -> `element_burn:accent`; `split` -> `split:accent`;
  - evolution `parallax_choir` -> `mirror_engine:evolution:v1`;
  - synergy `sun_lance` -> `solar_lance:synergy:v1`;
  - Overdrive finale `solar_lance` -> `solar_lance:release:v1`.
- Load fields: `aliases`, `element_recipes`, `accent_recipes`,
  `overdrive_finales`, `evolution_cues`, `synergy_cues`, `variation_contract`,
  `loudness`, `layer_names`, `loop_layer`, `files` (per-file `target_loudness_dbfs`,
  `loudness_dbfs`, `loudness_error_db`, `limiter_reduction_db`, `loop`).
- Asset metadata/import files are intentionally left for parent integration
  import pass; README documents the import policy and fresh render command.

## Remaining / pending
- Parent/runtime: generate Godot `.import`/UID metadata and wire profile/loop/
  priority runtime against this manifest; fix owned `audition_export.py` label/
  clipping contract and reference package.
- Human listening: **PENDING / not performed** (no audio device; model cannot
  listen). Numerical signal/loudness/headroom checks are not listening evidence
  or quality sign-off.
