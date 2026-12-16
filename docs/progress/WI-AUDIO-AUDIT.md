# WI-AUDIO-AUDIT — progress note

Base `3fa0b009616b94841800a673b160b78c43ddbd61`; read-only audit completed
2026-12-16. Owned/edited only
`docs/integration/weapon_identity/audio_audit.md` and this note. No source,
resource, asset, tool or test edits; no Godot/import; no commit/push/subagents.

## What was done

- Read AGENTS/ARCHITECTURE/BACKLOG, `docs/integration/weapon_identity/*`,
  `docs/AUDIO_SFX.md`/`docs/MUSIC.md`, `docs/evolution/WEAVE_CONVERGENCE.md`/
  `CONTRACTS.md`/`STATUS.md`/`CHARGE_AUDIT.md`, `docs/TYPING.md`, and the
  BB-campaign/audio/rail-runtime/rail-weapons/rail-weapon-review/typing notes,
  EVO-AUD-1..4, EVO-WIRE-AUD, EVO-WPN/MOD progress notes, and current audio/
  weapon/rail/charge/overdrive/typing source and tests.
- Audited committed `assets/audio/weapons/` (70 WAVs + manifest + README = 72
  files; 0 `.import`; 1,654,184 WAV bytes), `tools/sfx/` recipes/composer/
  renderer/DSP/audition, `AudioDirector`/`SfxMix`/`VoiceBudget`/`DuckPlanner`,
  and side/rail callers.
- Reran existing Python audio tests (all pass):
  `test_render_weapon_audio.py` 3/3, `test_audition_export.py` 1/1,
  `test_weapon_composer.py` 4/4.
- Ran read-only signal analysis (`audit_signals.py` → `signals.json`) and built
  the reproducible before package (`build_package.py` → 28 WAVs + manifest +
  `reel_before.wav`) under `/tmp/opencode/wi-audio-audit/`; no repo files
  written. Signal analysis measured per-layer RMS/peak/centroid/loop seam/
  variation identity and reproduced clipping in all 28 before-package mixes
  (dense up to 42,393 clipped samples at 24 voices).
- Produced the 12-archetype coverage map, defects/risks, bounded profile +
  loop-owner + priority/coalescing/variation/music-warning contract, and
  independent leases (WI-AUDIO-PROD, WI-AUDIO-RUNTIME, WI-AUDIO-FACTS) with
  named existing/new tests in `audio_audit.md`.

## Key results

- 70 WAVs confirmed (56 weapon + 14 modifier), not 72 assets; 72 files include
  manifest/README. Only 4/12 archetypes have recipes/assets; 8 pending have
  none. Only 10/70 WAVs are loaded by runtime (3 finish release, 6 weave
  accents, 1 generic `charge_threshold`); no `v2`, loops or attack/body/
  element/impact/reflect/overload/evolution/synergy live; 4/7 Overdrive finales
  fall back to synth; `perfect_reflect`/`chrono_fracture` assets dead;
  `audio_recipe = archetype_<id>` matches no recipe.
- Modifier catalog has 35 choices / 32 `audio_accent` keys; only 4 exact-name
  accents exist; 28 lack assets. 6 legacy hooks live (`perfect_reflect` not).
- Confirmed defects: loop ownership absent (manifest loop flag never applied);
  variation off-by-one (`__v1/__v2` assets vs audition `0..3`); peak-only
  normalization/loudness spread (sustain 8–10 dB hotter) and clipped reference
  mixes; double music duck (`MusicDirector` absolute -12 dB/1 s vs
  `AudioDirector` DuckPlanner delta -9 dB on `player_die`); existing tests
  hard-code 4 weapons/11 recipes/70 files and must be explicitly leased for
  update.
- No gameplay-RNG violation found in current audio code; new tests must prove
  audio-only RNG and unchanged pinned sims.

## Listening / human evidence

**PENDING, not verified.** No `/dev/snd`, no display (`DISPLAY`/`WAYLAND_DISPLAY`
empty); `ffplay`/`ffmpeg` exist but cannot be heard headlessly. The model cannot
listen. `docs/evolution/STATUS.md`, `BB-audio.md`, `AUD-2.md` all state
listening review is pending; no human listening artifact exists. `reel_before.wav`
and individual package WAVs are machine-rendered evidence only, not quality
sign-off.

## What failed / limits

- No failures in the three existing Python suites; findings are source/audio
  audit defects, not test failures.
- GUT tests were not run (forbidden by task); existing GUT evidence is from
  committed progress notes and was not revalidated here.
- Numerical analyses cannot establish perceptual quality/mix approval; after
  production/runtime changes a human must listen and record separate A/H
  evidence.

## What is left / immediate handoff

Parent to dispatch: `WI-AUDIO-PROD` (recipes/composer/render/assets/Python
tests, offline only), `WI-AUDIO-RUNTIME` (audio director/mix/budget/profile/
loops/audition, existing + new GUT tests), and Lease C facts owned by
WI-RUNTIME/WI-RAIL/EventBus. Run `after` package via
`python3 -B /tmp/opencode/wi-audio-audit/build_package.py --out /tmp/opencode/wi-audio-audit/after`
after assets land, compare with `compare_packages.py`, then targeted/full CI and
human listening. Full details, leases and named tests are in
`docs/integration/weapon_identity/audio_audit.md`.
