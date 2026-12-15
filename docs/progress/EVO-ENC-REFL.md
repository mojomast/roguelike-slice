# EVO-ENC-REFL progress

Done:
- Added `data/enemies/mirror_tutor.tres` and `data/enemies/mirror_tutor_elite.tres`, reusing the existing `enemy_sentinel` sprite key and the existing STOP_AND_GO move behaviour. Tutor: slow move, 0.7 s telegraph, single aimed `mirror_tutor_lob` enemy_round shot at 120 px/s. Elite: 0.55 s telegraph, tougher and worth more, `mirror_tutor_volley` fan with a `fan_with_gap` generator (5 candidates, 4 bullets, gap centred on the aim line).
- Added `data/patterns/mirror_tutor_lob.tres` (SINGLE, aimed, speed 120) and `data/patterns/mirror_tutor_volley.tres` (GENERATED `fan_with_gap`, count 5, speed 150, 1.2 rad spread, 0.42 rad centre gap).
- Added `src/stage/reflect_formation_def.gd` (`ReflectFormationDef extends Resource`) with the required exported fields: `id`, `enemy`, `count`, `slot_layout`, `entry_delay_s`, `spacing_s`, `teaching_text_key`. Added optional `escort_enemy` / `escort_count` so `reflect_lesson_b` can carry the elite lead plus tutor escorts with the single-resource contract.
- Added `data/formations/reflect_lesson_a.tres` (3 tutors, line, 2.4 s spacing, 0.5 s entry delay) and `data/formations/reflect_lesson_b.tres` (1 elite lead + 2 tutor escorts, v layout, 1.6 s spacing, 0.6 s entry delay). `data/formations/` is a new data folder because no existing formation resource folder exists; `FormationSlots` is a code-only helper.
- Added `tests/stage/test_reflect_formations.gd` with the three named tests using the real resources, production `PatternRunner`/`PatternGenerators`, `Emitter` windup timing and `SeededRng`.

Test results:
- `timeout 600 tools/run_tests.sh -gselect=test_reflect_formations.gd`: 3/3 passed, 83 asserts.
- `timeout 2400 tools/run_tests.sh`: exit 0, 534 scripts, 2266 tests, 2262 passing, 4 risky/pending (pre-existing RenderingDevice and stage-3 chronological skips), 0 failures.

Left:
- Nothing in this ticket. Wiring these formations into a stage schedule is intentionally left for the coordinator WIRE ticket.

Assumptions:
- `slot_layout` is a `FormationSlots.SHAPES` name (`line`, `v`, `ring`, `snake`) because `FormationSlots.configure` takes that string; `FormationLayout` only has shape-specific static helpers.
- `spacing_s` is seconds between formation members (the `_s` suffix), matching `WaveDef.interval`.
- The optional escort fields are additive to the specified contract; a WIRE consumer that only reads the required fields will spawn the elite lead and can choose to ignore the escort group until wired.
- Both new enemies reuse `enemy_sentinel` art and standard `EnemyDef`/`MoveDef`/`PatternDef` behaviour; no new code behaviour or art keys were added.
