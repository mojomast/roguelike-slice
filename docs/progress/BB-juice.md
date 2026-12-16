# BB-21..30 / BB-36 presentation contract

Own `src/ui/{hud,ballet_strip}.gd`, `src/audio/{audio_director,ballet_notes,sfx_mix,voice_budget_probe}.gd`,
`src/vfx/ballet_accents.gd` and `tests/ui/test_ballet_juice.gd`. Check EventBus-driven
streak/reset, musical steps, overdrive transitions, impact distinctions, death direction,
particle saturation and reduced motion. Parent handles shared signals, imports, GUT and CI.

## Handoff

- `Hud` mounts the lower-left segmented overdrive strip and a single pooled
  accent canvas. Score/combo pop locally. One priority message slot displays
  streaks, upgrades, cancels, breaks, finishers and death causes. Death brackets
  trace incoming velocity; a zero velocity shows brackets only.
- Graze phrases count batched deltas, rest after 1.25 s and resolve at 5 and
  multiples of 10. Ready, ignition, finish and milestone chords use one
  budgeted SFX voice each. All four shared BB signals are connected.
- At most 32 sampled cancellation sites per event, 96 live strokes total,
  80 ms impact gate. Reduced motion removes bursts, score/combo scaling and
  bracket movement. No new screen flash, post pass or gameplay timing changes.
- Material accents infer shield/soft/hull from enemy IDs. Authored `_elite`
  variants and scaled heavy kills receive break bursts. Runtime promotions
  without either marker need a core `elite_defeated(at: Vector2)` fact to
  distinguish them reliably. Boss phase bursts use the bar because phase
  events have no world position.
- `git diff --check` passed. Parent to generate UIDs and run
  `tools/run_tests.sh -gselect=test_ballet_juice.gd` plus full GUT, CI and
  visual/audio check. No local Godot run to avoid concurrent imports.
