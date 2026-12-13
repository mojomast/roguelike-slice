# TYP-9 — Typing feedback cues as data

## Done

- **Five new VfxDefs** in `data/vfx/defs/`, each shaped after the closest
  existing cue and reusing the shipped emitter/glow/ring textures:
  - `typing_letter_ok.tres` — `typing_letter_ok`: cyan spark + small glow.
  - `typing_mistake.tres` — `typing_mistake`: magenta flash/ring, 10 sparks,
    small camera shake.
  - `typing_word_done.tres` — `typing_word_done`: cyan/white double ring,
    16 sparks, bright glow.
  - `typing_phrase_done.tres` — `typing_phrase_done`: big gold ring, flare
    glow, 24 sparks and a gold light pop.
  - `typing_combo_tier.tres` — `typing_combo_tier`: wide ring, flare glow,
    12 sparks and a post-process pulse (screen-wide).
  Every cue has `lifetime < 0.6 s` and at most 24 emitter particles.
- **`data/vfx/event_map.tres`**: appended five bindings, every existing
  binding left byte for byte:
  - `typing_letter -> typing_letter_ok`
  - `typing_mistake -> typing_mistake`
  - `typing_word_completed -> typing_word_done`
  - `typing_phrase_completed -> typing_phrase_done`
  - `typing_combo_changed -> typing_combo_tier`
- **`src/audio/audio_director.gd`**: five synth-only cue streams added in
  `_build_streams()` and five EventBus typing signals connected in
  `_connect_events()`: rising blip (letter), low buzz (mistake), chime
  (word), two-note chime (phrase), riser (tier). The letter pitch rises with
  the letter index and the tier pitch with the tier.
- **`tests/vfx/test_typing_cues.gd`** (plus its `.uid`) with exactly the six
  named contract tests.

## Audio note

`audio_director.gd` does keep an event-to-sound table and connects EventBus
signals, so the five cues were added there. They are **not** added to
`hook_names()`: that list is the contract for hooks that ship a rendered
`assets/audio/<hook>.ogg`, and TYP-9 does not own `assets/audio`. The cues
still play through the director's existing `SfxSynth` fallback streams, so
`has_hook()`/`play()` work for them without new files. `src/audio/sfx_synth.gd`
was read but not changed; all synth recipes use its existing `make()` API.

## Test results

- Target: `timeout 600 tools/run_tests.sh -gselect=test_typing_cues.gd`
  -> 1 script, 6/6 tests passed, 120 asserts.
- Whole suite: `timeout 900 tools/run_tests.sh`
  -> 239 scripts, 953 tests, 952 passing, 1 pending/risky
  (`tests/gpu_fx/test_neon_storm.gd::test_impulse_semantics_match_cpu`:
  "RenderingDevice is not available", the existing headless GPU skip),
  35981 asserts. No failures.

## Assumptions / notes

- The five typing EventBus signals already exist, so no `event_bus.gd` edit
  was needed.
- `typing_word_completed` is the only typing signal with a position; the
  binder uses `at` for it. The others default to screen centre, which matches
  the screen-wide tier pulse.
- `typing_combo_changed` fires on any combo/tier change; the VFX and audio
  therefore cue on both, mirroring the event map binding.
- Running the test suite generated untracked `*.import` files for pre-existing
  art (import pass). They are repository artifacts, not edits to assigned
  files, and were left uncommitted.
- Nothing was committed or pushed.

## Left

Nothing. All six named tests and the full suite pass.
