# LVL-2 progress: full-length horizontally scrolling level tracks

## Done
- **Data model** (`src/stage/track/`, all `.tres`-driven):
  - `LevelTrackDef` holds the ordered `SegmentDef`s, default layers, art root,
    overlap (64 px), loop crossfade (384 px), streaming lookahead (1024 px) and
    keep-behind (128 px), plus `use_stage_waves`. `LevelDef.track` points at it;
    a null track means today's tiled behaviour.
  - `SegmentDef` has an id, name, biome, width, `speed_scale`, its own layers
    (empty means the track defaults), an optional `TerrainStrip`, set pieces,
    waves (timed from the segment's arrival), an `enter_event`, an optional
    music cue, `boss_arena` with `boss_lock_ease`, and a placeholder palette.
  - `SegmentLayerDef` has a name, scroll factor, STRIP or LOOP mode, tint and a
    front flag. `SetPieceDef` has a position, size, label, an optional enemy,
    VFX id and stage event.
  - `TerrainStrip` (STG-2 folded in) holds ceiling and floor polylines in
    segment-local coordinates.
- **Distance math:** "distance" is the camera's left edge on the terrain plane.
  `LevelTrackDef` gives `start_of`/`end_of`/`segment_at`,
  `time_at_distance`/`distance_at_time` (piecewise, so `speed_scale` is
  honoured), `arrival_time`, `strip_span` and `strip_size_px`.
  `compose_stage()` merges the segment waves into a copy of the stage and sets
  its duration, so the boss warning finishes exactly as the camera reaches the
  arena.
- **Runtime:** `TrackRuntime` (RefCounted, owned by `GameWorld`) advances the
  distance every fixed step, emits `segment_entered` when the screen centre
  crosses a boundary, and fires set pieces when they reach the spawn edge
  (x 1340). It clamps at the end and eases the scroll to 0 on
  `lock_for_boss()`. `ctx.scroll_speed` follows it, so ground turrets stop with
  the backdrop.
- **Streaming:** `TrackStreamer` lives inside `ParallaxBackdrop`
  (`setup(stage, track)`). Each STRIP layer is a panorama in its own space
  (factor `f`). Chunk `i` covers `[f·start − M, f·end + M]`; chunks are created
  when they enter `[f·d − keep_behind, f·d + 1280 + f·lookahead]` and freed when
  they leave it. Later chunks draw over earlier ones and fade in across the 2M
  overlap (`track_fade.gdshader`, an instance uniform per chunk). The terrain
  plane streams the same way. LOOP layers (the sky) are screen-anchored tiles
  that crossfade between neighbouring segments. Textures load through
  `ResourceLoader.load_threaded_request` (`TrackArt`). About 4 or 5 segments
  (8 to 13 chunks) are alive at once.
- **Placeholders:** a missing `<art_root>/<segment>/<layer>.png` draws a
  procedural strip: gradient sky, ridge, skyline blocks with lit windows, in
  the segment's biome palette, captioned
  `PLACEHOLDER  <segment> / <layer>  x<factor>` every 900 px. Each segment start
  also gets a marker line with its number, name, biome and art path. Terrain
  bands are hatched; set pieces are labelled boxes.
- **Terrain gameplay:** the player dies on contact (`touches_terrain` samples
  three points across the hitbox). Player bullets stop on terrain
  (`BulletField.remove_where`, with an armor spark); enemy bullets pass
  through. `WorldContext.terrain_height_at(x)` returns `TerrainStrip.NONE`
  without a track. The Autopilot steers away from ceilings and floors ahead of
  it.
- **Events and audio:** `EventBus` gained `track_segment_entered`,
  `track_event` and `scroll_locked`. `MusicDirector` switches loops when a
  segment has a `music` cue (none in level 1 yet, so the level keeps its stage
  loop).
- **Level 1 track** (`data/levels/tracks/level_1_track.tres`): 8 × 2048 px =
  16384 px, about 182 s at 90 px/s.
  - s01 Neon Gate and s02 Neon Boulevard (neon city, open sky, billboard and
    holo tower set pieces).
  - s03 Foundry Intake, s04 Foundry Stacks and s05 Coolant Trench
    (industrial). Terrain ramps in, gets pillars, then narrows. s04 has a vent
    turret set piece that spawns a turret; each segment adds 4 or 5 waves.
  - s06 Storm Front and s07 Storm Eye (data storm). The terrain ramps out, the
    waves get denser and the boss approach begins.
  - s08 Core Arena (boss arena). The Core Warden spawns as the camera arrives;
    the scroll eases to a stop over 1.5 s.
  - The stage's own waves still play on top (`use_stage_waves`).
- **Sim check:** 6 seeds, all sectors cleared in about 174 to 191 s, the scroll
  locked at d ≈ 14405, 0 to 2 deaths, no terrain deaths.
- **Docs:** `docs/art/LEVEL_TRACK_SPEC.md` is the render contract.
  `tools/print_track_spec.gd` prints its file table from the data, and a test
  keeps them in sync.
- **Tests:** `tests/stage/test_level_track.gd`,
  `tests/stage/test_track_streamer.gd` and `tests/stage/test_track_world.gd`
  (27 tests). Full suite: 243 passing.

## Left
- Real art: the Blender renders per `docs/art/LEVEL_TRACK_SPEC.md`. Files drop
  in by path; no data edits needed.
- Segment music cues: the hook works, but `data/music` is off-limits for this
  ticket, so no segment sets one yet.
- Levels 2 to 5 can opt in by adding a track; until then they keep the tiled
  backdrop.

## Assumptions
- Terrain is a polyline query rather than CombatSpace static segments. It is
  cheaper, deterministic in the headless sim, and enough for a hitbox circle.
- Enemy bullets ignore terrain, as in Gradius; only player shots stop.
- The boss arena must be the last segment, and there is at most one per track.
- Level 1 is the only level, so in the game every sector replays its track
  until levels 2 to 5 land. `RunSim` keeps `track = null` by default, so the
  existing balance tests still play the plain `stage_1` timeline. The track
  balance was probed separately (see the sim check above).
