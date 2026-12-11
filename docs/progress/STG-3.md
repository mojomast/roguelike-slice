# STG-3 progress: snake line, V and rear pincer

## Done
- `WaveDef.Formation` now appends `SNAKE` and `PINCER` after the existing values, so
  saved formation integers keep their meanings. `SNAKE` adds exported amplitude and
  period fields.
- `StageDirector` schedules snake members from the same spawn point at `interval`
  delays. Each wave uses a duplicated enemy definition whose movement is a shared sine
  path, so later members occupy the leader's earlier positions without mutating the
  source enemy data.
- The existing `V` formula was already centred on the wave's y, so its behaviour was
  left unchanged and is covered by a symmetry test.
- `PINCER` sends the first `count / 2` members (rounded down, after rank bonus members
  are added) from a negative x position with a duplicated rightwards linear movement
  recipe; the rest use the normal right-edge spawn and original movement. Entries carry
  a `rear` flag while the existing `spawn_requested` signature stays unchanged.
- A pincer wave records one telegraph in its schedule entry. `tick()` emits
  `EventBus.vfx_requested(&"telegraph", position, rotation)` shortly before the first
  rear spawn.
- Added `tests/stage/test_formations.gd` with the four contract tests:
  `test_snake_members_trail_the_leader`, `test_v_formation_is_symmetric`,
  `test_pincer_spawns_half_from_left`, and `test_existing_formations_unchanged`.

## Left
- The coordinator still needs to run the GUT suite on a machine with Godot 4.8; this
  sandbox has neither Godot nor network access, so the tests were written but could not
  be executed here.

## Assumptions
- Rear pincer members intentionally use simple rightwards linear movement even when
  their enemy normally has a more complex entrance, because the movement component and
  spawn plumbing are owned by other tickets. This preserves the ticket boundary while
  making rear spawns enter the playfield correctly.
- A pincer with fewer than two members has no rear half and therefore no rear warning;
  normal content is expected to use larger formations.
