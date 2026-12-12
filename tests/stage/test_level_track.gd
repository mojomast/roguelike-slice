extends GutTest
## LVL-2: full-length level tracks. Loading, segment order, distance and
## time math, stage composition, terrain and validation, and the runtime
## clock (segment entry, set pieces, end clamp, boss lock).

const TRACK_PATH := "res://data/levels/tracks/level_1_track.tres"
const SPEC := "res://docs/art/LEVEL_TRACK_SPEC.md"
const STAGE := preload("res://data/stages/stage_1.tres")
const ROUTE := ["neon city", "neon city", "industrial", "industrial", "industrial", "data storm", "data storm",
	"boss arena"]


func _track() -> LevelTrackDef:
	return load(TRACK_PATH)


func _layer(n: StringName, f: float) -> SegmentLayerDef:
	var l := SegmentLayerDef.new()
	l.name = n
	l.factor = f
	return l


## Three-segment track: 2048, 4096 at half speed, 2048 arena.
func _synthetic() -> LevelTrackDef:
	var t := LevelTrackDef.new()
	t.id = &"synthetic"
	t.default_layers = [_layer(&"far", 0.25), _layer(&"near", 0.75)]
	for i in 3:
		var s := SegmentDef.new()
		s.id = StringName("seg%d" % i)
		s.width = 4096.0 if i == 1 else 2048.0
		s.speed_scale = 0.5 if i == 1 else 1.0
		s.boss_arena = i == 2
		t.segments.append(s)
	return t


func _strip(ceil: Array, flr: Array) -> TerrainStrip:
	var s := TerrainStrip.new()
	s.ceiling_line = PackedVector2Array(ceil)
	s.floor_line = PackedVector2Array(flr)
	return s


func test_level_one_points_at_its_track() -> void:
	var level := LevelLibrary.by_id(&"level_1")
	assert_not_null(level.track, "level 1 is a full-length track")
	assert_eq(level.track, _track())
	assert_eq(level.validate(), PackedStringArray())


func test_level_one_track_follows_the_route() -> void:
	var t := _track()
	assert_eq(t.size(), 8)
	assert_eq(t.validate(), PackedStringArray())
	for i in t.size():
		assert_eq(t.segments[i].biome, ROUTE[i], "segment %d biome" % (i + 1))
		assert_almost_eq(t.segments[i].width, 2048.0, 1.0)
	assert_eq(t.arena_index(), t.size() - 1, "the Core Warden arena closes the track")
	assert_almost_eq(t.length(), 16384.0, 1.0)
	var seconds := t.time_at_distance(t.length(), STAGE.scroll_speed)
	assert_between(seconds, 170.0, 190.0, "about three minutes at 90 px/s")


func test_segment_starts_and_lookup() -> void:
	var t := _synthetic()
	assert_eq(t.start_of(0), 0.0)
	assert_eq(t.start_of(1), 2048.0)
	assert_eq(t.start_of(2), 6144.0)
	assert_eq(t.end_of(2), 8192.0)
	assert_eq(t.length(), 8192.0)
	assert_eq(t.max_distance(), 8192.0 - 1280.0)
	assert_eq(t.segment_at(-5.0), 0)
	assert_eq(t.segment_at(2047.9), 0)
	assert_eq(t.segment_at(2048.0), 1)
	assert_eq(t.segment_at(6143.0), 1)
	assert_eq(t.segment_at(99999.0), 2)


func test_distance_and_time_round_trip_through_speed_changes() -> void:
	var t := _synthetic()
	assert_almost_eq(t.time_at_distance(2048.0, 100.0), 20.48, 0.001)
	assert_almost_eq(t.time_at_distance(6144.0, 100.0), 20.48 + 81.92, 0.001, "half speed through segment 2")
	assert_almost_eq(t.speed_at(3000.0, 100.0), 50.0, 0.001)
	for d in [0.0, 100.0, 2048.0, 3000.0, 6143.0, 7000.0, 9000.0]:
		var secs := t.time_at_distance(d, 100.0)
		assert_almost_eq(t.distance_at_time(secs, 100.0), d, 0.01, "round trip at %d" % d)


func test_strip_chunks_overlap_and_cover_the_end() -> void:
	var t := _track()
	for l in t.default_layers:
		if l.mode != SegmentLayerDef.Mode.STRIP:
			continue
		for i in range(1, t.size()):
			var prev := t.strip_span(i - 1, l.factor)
			var span := t.strip_span(i, l.factor)
			assert_almost_eq(prev.y - span.x, t.overlap * 2.0, 0.01, "%s %d overlaps %d" % [l.name, i - 1, i])
		var last := t.strip_span(t.size() - 1, l.factor)
		assert_gte(last.y, l.factor * t.max_distance() + 1280.0, "%s still fills the screen at the end" % l.name)


func test_art_sizes_follow_the_spec_formula() -> void:
	var t := _track()
	assert_eq(t.strip_size_px(0, 0.25), Vector2i(960, 1080))
	assert_eq(t.strip_size_px(0, 0.5), Vector2i(1728, 1080))
	assert_eq(t.strip_size_px(0, 0.75), Vector2i(2496, 1080))
	assert_eq(t.strip_size_px(0, 1.0), Vector2i(3264, 1080), "terrain strips")
	assert_eq(t.strip_size_px(7, 0.25), Vector2i(2400, 1080), "the last segment is widened")
	assert_eq(t.art_path(2, &"mid"), "res://assets/level1/track/s03_foundry_intake/mid.png")


func test_spec_lists_every_file_and_size() -> void:
	var text := FileAccess.get_file_as_string(SPEC)
	assert_ne(text, "", "docs/art/LEVEL_TRACK_SPEC.md exists")
	for f in _track().art_spec():
		var rel := String(f.path).trim_prefix("res://assets/level1/track/")
		assert_string_contains(text, "`%s`" % rel)
		if f.mode != "loop":
			var size: Vector2i = f.size
			assert_string_contains(text, "| `%s` | %dx%d" % [rel, size.x, size.y], "%s size" % rel)


func test_compose_stage_shifts_segment_waves_to_arrival() -> void:
	var t := _track()
	var before := STAGE.waves.size()
	var composed := t.compose_stage(STAGE)
	var segment_waves := 0
	for s in t.segments:
		segment_waves += s.waves.size()
	assert_eq(composed.waves.size(), before + segment_waves)
	assert_eq(STAGE.waves.size(), before, "the source stage is untouched")
	var first: WaveDef = t.segments[2].waves[0]
	var arrive := t.arrival_time(2, STAGE.scroll_speed)
	assert_almost_eq(arrive, (t.start_of(2) - 1280.0) / STAGE.scroll_speed, 0.001)
	var found := false
	for w in composed.waves:
		if w.enemy == first.enemy and is_equal_approx(w.time, arrive + first.time):
			found = true
	assert_true(found, "segment waves are timed from the segment's arrival")
	var boss_at := composed.duration + STAGE.boss_warning_time
	assert_almost_eq(boss_at, t.time_at_distance(t.start_of(t.arena_index()), STAGE.scroll_speed), 0.01,
		"the boss spawns as the camera reaches the arena")


func test_terrain_height_query_matches_polyline() -> void:
	var s := _strip([Vector2(0, 0), Vector2(1000, 100), Vector2(2048, 100)], [Vector2(0, 720), Vector2(2048, 620)])
	assert_almost_eq(s.ceiling_at(500.0), 50.0, 0.001)
	assert_almost_eq(s.ceiling_at(1500.0), 100.0, 0.001)
	assert_almost_eq(s.floor_at(1024.0), 670.0, 0.001)
	assert_almost_eq(s.floor_at(-10.0), 720.0, 0.001, "clamped to the ends")
	var open := TerrainStrip.new()
	assert_eq(open.ceiling_at(5.0), TerrainStrip.OPEN_CEILING)
	assert_eq(open.floor_at(5.0), TerrainStrip.OPEN_FLOOR)


func test_validate_catches_bad_tracks() -> void:
	var t := _synthetic()
	assert_eq(t.validate(), PackedStringArray())
	t.segments[1].terrain = _strip([Vector2(0, 40), Vector2(4096, 0)], [])
	assert_gt(t.validate().size(), 0, "a ceiling that doesn't start open next to an open segment")
	t.segments[1].terrain = _strip([Vector2(0, 0), Vector2(2000, 330), Vector2(4096, 0)], [])
	assert_gt(t.validate().size(), 0, "a ceiling that closes the respawn lane")
	t.segments[1].terrain = _strip([Vector2(0, 0), Vector2(2000, 120), Vector2(4096, 0)], [])
	assert_eq(t.validate(), PackedStringArray(), "matched edges and an open lane are fine")
	t.segments[0].boss_arena = true
	assert_gt(t.validate().size(), 0, "the arena must be last")
	t.segments[0].boss_arena = false
	t.segments[1].id = &"seg0"
	assert_gt(t.validate().size(), 0, "duplicate ids")


func test_runtime_enters_segments_in_order_and_clamps_at_the_end() -> void:
	var t := _track()
	var rt := TrackRuntime.new(t, 90.0)
	var entered: Array[int] = []
	rt.segment_entered.connect(func(i: int) -> void: entered.append(i))
	for i in 60 * 200:
		rt.step(1.0 / 60.0)
	assert_eq(entered, [0, 1, 2, 3, 4, 5, 6, 7])
	assert_almost_eq(rt.distance, t.max_distance(), 0.01, "the camera stops with the track's end at the right edge")


func test_runtime_fires_each_set_piece_once_at_the_spawn_edge() -> void:
	var t := _track()
	var rt := TrackRuntime.new(t, 90.0)
	var fired: Array = []
	rt.set_piece_triggered.connect(func(i: int, p: SetPieceDef, at: Vector2) -> void: fired.append([i, p.id, at]))
	for i in 60 * 200:
		rt.step(1.0 / 60.0)
	var total := 0
	for s in t.segments:
		total += s.set_pieces.size()
	assert_eq(fired.size(), total)
	for f in fired:
		var at: Vector2 = f[2]
		assert_between(at.x, TrackRuntime.TRIGGER_X - 3.0, TrackRuntime.TRIGGER_X + 0.01, "%s fires at the spawn edge" % f[1])


func test_boss_lock_eases_the_scroll_to_a_stop() -> void:
	var t := _track()
	var rt := TrackRuntime.new(t, 90.0)
	rt.distance = t.start_of(t.arena_index())
	rt.lock_for_boss()
	assert_true(rt.locked)
	rt.step(0.5)
	assert_between(rt.speed(), 1.0, 89.0, "easing, not snapping")
	for i in 120:
		rt.step(1.0 / 60.0)
	assert_eq(rt.speed(), 0.0)
	var held := rt.distance
	for i in 600:
		rt.step(1.0 / 60.0)
	assert_eq(rt.distance, held, "locked for the rest of the fight")


func test_terrain_on_screen_follows_the_distance() -> void:
	var t := _track()
	var rt := TrackRuntime.new(t, 90.0)
	assert_eq(rt.terrain_at(640.0), TerrainStrip.NONE, "the neon opening is open sky")
	rt.distance = t.start_of(3)
	var h := rt.terrain_at(0.0)
	assert_almost_eq(h.x, t.segments[3].terrain.ceiling_at(0.0), 0.01)
	assert_almost_eq(h.y, t.segments[3].terrain.floor_at(0.0), 0.01)
	assert_true(rt.touches_terrain(Vector2(10, h.y), 4.0))
	assert_false(rt.touches_terrain(Vector2(10, 360), 4.0))
	assert_true(rt.inside_terrain(Vector2(10, h.y + 20.0)))
