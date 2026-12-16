# EVO-AUD-3 progress

## Done

- Added `tools/sfx/render_weapon_audio.py`:
  - imports the EVO-AUD-1 `tools/sfx/weapon_composer.py` unchanged and reads
    `tools/sfx/weapon_recipes.json` unchanged;
  - renders the committed runtime set into `assets/audio/weapons/` as
    16-bit mono 44.1 kHz WAVs named `<recipe>__<layer>__v<k>.wav`;
  - weapon recipes (`mirror_engine`, `solar_lance`, `graviton_well`,
    `chrono_fracture`): all twelve layers as `v1`, plus `attack` and `impact`
    as `v2` (70 files total: 4 x 14 + 7 x 2);
  - modifier recipes (`split`, `ricochet`, `pierce`, `chain`, `homing`,
    `returning`, `perfect_reflect`): `accent` as `v1` and `v2`;
  - writes a deterministic `manifest.json` listing every file with recipe,
    kind, layer, variation, duration, peak dBFS, RMS, loop flag and composer
    seed (plus recipe seeds and format metadata);
  - writes `README.md` documenting the set and the one re-render command
    `python3 tools/sfx/render_weapon_audio.py`.
- Rendered the committed runtime set into `assets/audio/weapons/` (70 WAVs,
  `manifest.json`, `README.md`, total folder size ~1.68 MB, under 6 MB budget).
- Added `tools/sfx/test_render_weapon_audio.py` with the three named tests:
  `test_rendered_set_matches_manifest_and_recipes`,
  `test_render_is_byte_identical_and_unclipped`,
  `test_sustain_loops_are_seamless_and_size_budget_holds`.

## Test results

Named tests:

```
timeout 900 python3 -m unittest tools/sfx/test_render_weapon_audio.py -v
```

Observed: `Ran 3 tests in 1.058s` - `OK` (all 3 pass). The tests check the
committed set against the recipes and manifest, verify two fresh renders into
temporary folders are byte-identical to each other and to the committed files
(WAVs, manifest, README), confirm WAV format/peak limits/unclipped samples,
check `charge_sustain` loop seamlessness and the 6 MB size budget.

Whole suite:

```
timeout 900 tools/run_tests.sh
```

Observed: exit 0; 2280 tests, 2276 passing, 4 existing pending/skipped
(RenderingDevice unavailable and pre-existing stage_3 skip). Generated
`.import` files from the Godot import pass were removed afterwards so only the
assigned files remain.

## Left / follow-up

- Playback wiring is left to the later WIRE-AUD ticket; no game code, scenes,
  autoloads, project settings or input map were edited.
- No `.import` files are included for the WAVs.

## Assumptions

- `v1` maps to the composer's variation index 0 and `v2` to index 1; the
  manifest's `variation` field uses 1-based labels matching the file names.
- `charge_sustain` is the only looping layer (as defined by the EVO-AUD-1
  composer); modifiers only render `accent`, so the loop files are the four
  weapon `charge_sustain` layers.
- Peak limit is the recipes file's top-level `peak_dbfs` (-1.0 dBFS).
- Only the assigned new files plus this progress note were created; no existing
  files were edited.
