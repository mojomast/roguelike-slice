# EVO-AUD-4 progress

## Done

- Added `src/audio/audition/audition_plan.gd` (`AuditionPlan`, RefCounted,
  headless-safe static scheduler):
  - Twelve-layer vocabulary (`LAYER_NAMES`) matching `weapon_composer.py`.
  - Deterministic plans for `single`, `rapid_fire`, `compare` and
    `dense_combat`, driven by weapon id, modifier accent ids, charge stage
    (0-4) and a seed. Variation choice is a portable FNV-1a hash of
    (seed, recipe, layer, shot index), mirrored in Python.
  - Events are time-ordered `{t, recipe, layer, variation, tier, gain}` dicts.
  - `run(...)` feeds events through `VoiceBudget` and reports active voices
    per 50 ms window plus played, coalesced and denied counts.
- Added `src/audio/audition/weapon_audition.gd` and
  `src/audio/audition/weapon_audition.tscn`: dev scene with weapon, modifier,
  charge-stage, scenario, seed and WAV-directory pickers (default
  `res://assets/audio/weapons`). Loads WAV layers directly without import,
  plays the plan through a pooled set of players and shows active voices plus a
  peak/clip meter. Returns as a no-op on headless display.
- Added `tools/sfx/audition_export.py`: mirrors the GDScript plan constants,
  schedule, FNV variations and `VoiceBudget` semantics. Renders missing layers
  into a temporary directory with `weapon_composer.py` helpers, mixes all
  events to 16-bit mono 44.1 kHz WAV and prints JSON
  `{peak_dbfs, clipped_samples, max_voices}`.
- Added `tests/audio/test_audition_plan.gd` with
  `test_plan_layers_weapon_modifiers_and_charge_stages` and
  `test_dense_combat_plan_reports_voices_through_the_budget`.
- Added `tools/sfx/test_audition_export.py` with
  `test_export_is_deterministic_and_reports_clipping`.

## Test results

- `timeout 600 tools/run_tests.sh -gselect=test_audition_plan.gd`:
  2/2 passed, 284 asserts.
- `timeout 900 python3 -m unittest tools/sfx/test_audition_export.py -v`:
  1 test passed in 1.561s; byte-identical exports, dense combat reported
  143 clipped samples, max 24 voices, peak -0.0003 dBFS.
- `timeout 30 godot --headless --path . --quit-after 5 res://src/audio/audition/weapon_audition.tscn`:
  clean exit 0 with no output errors.
- `timeout 2400 tools/run_tests.sh`: 542 scripts, 2288 tests, 2284 passing,
  4 pre-existing pending (3 GPU-only Neon Storm tests, 1 stage 3 pending),
  0 failing.

## What is left

- No wiring into the game: this ticket is new-files-only. `AudioDirector`,
  `WeaponSystem`, `CombatKit` and asset generation are left for later tickets.
- No files were written under `assets/audio/weapons/`; the scene and exporter
  render or read layers from that directory when another ticket fills it.

## Assumptions

- The twelve layer names, tiers, gains and lengths are declared as constants in
  both `audition_plan.gd` and `audition_export.py`; keep them in sync when the
  recipe format changes.
- Coalescing keys are `<recipe>:<layer>` so repeated identical layers within
  the 40 ms window fold into one voice, matching how the budget is exercised in
  dense combat.
- `compare` schedules a bare weapon block at t=0 and the same weapon with
  modifiers at t=0.8 s; charge stages apply to both blocks.
- Charge stages add pre-release layers at offsets before the release block:
  stage 1 start, stage 2 start+sustain, stage 3 adds threshold, stage 4 adds
  release+overload.
- The offline exporter mixes events at their plan gain and reports the peak of
  the final clipped 16-bit PCM; `clipped_samples` counts pre-clamp samples with
  magnitude above 1.0.
- Only the assigned new files, their Godot-generated `.uid` files and this
  progress note were added; no existing file was edited.
