extends GutTest
## LVL-2: the TrackStreamer loads segments ahead of the camera and frees the
## ones behind, crossfades neighbouring chunks, draws labelled placeholders
## for missing art and streams real art when it exists. Levels without a
## track keep the tiled ParallaxBackdrop.

const TRACK_PATH := "res://data/levels/tracks/level_1_track.tres"
const STAGE := preload("res://data/stages/stage_1.tres")


func after_each() -> void:
	TrackArt.synchronous = false
	LevelLibrary.reset()


func _streamer(track: LevelTrackDef = null) -> TrackStreamer:
	var s := TrackStreamer.new()
	s.auto_follow = false
	add_child_autofree(s)
	s.setup(TrackRuntime.new(track if track else load(TRACK_PATH), 90.0))
	return s


func test_streams_the_next_segment_ahead_and_frees_the_ones_behind() -> void:
	var s := _streamer()
	var t := s.track
	s.update(0.0)
	var at_start := s.loaded_segments()
	assert_has(at_start, 0)
	assert_has(at_start, 1, "the next segment is loaded before it reaches the screen")
	assert_does_not_have(at_start, 5, "nothing far ahead")
	var d := t.start_of(4) + 300.0
	s.update(d)
	var mid := s.loaded_segments()
	assert_has(mid, 4)
	assert_has(mid, 5)
	assert_does_not_have(mid, 0, "segments well behind are freed")
	assert_does_not_have(mid, 1)
	assert_null(s.strip_chunk(0, &"near"))
	assert_lt(mid.size(), 6, "only a handful of segments are in memory at once")


func test_every_distance_is_covered_by_streamed_chunks() -> void:
	var s := _streamer()
	var t := s.track
	var d := 0.0
	while d <= t.max_distance():
		s.update(d)
		for l in t.default_layers:
			if l.mode != SegmentLayerDef.Mode.STRIP:
				continue
			var lo := l.factor * d
			var hi := lo + 1280.0
			var covered_to := lo
			for i in t.size():
				var c := s.strip_chunk(i, l.name)
				if c != null and c.span.x <= covered_to + 0.01:
					covered_to = maxf(covered_to, c.span.y)
			assert_gte(covered_to, hi, "%s layer covers the screen at %d" % [l.name, int(d)])
		var seg := t.segment_at(d)
		assert_not_null(s.terrain_chunk(seg), "terrain plane streamed at %d" % int(d))
		d += 731.0


func test_chunks_sit_in_their_layer_space_and_crossfade() -> void:
	var s := _streamer()
	var t := s.track
	var d := t.start_of(2) - 200.0
	s.update(d)
	var near := s.strip_chunk(2, &"near")
	assert_not_null(near)
	assert_almost_eq(near.position.x, t.strip_span(2, 0.75).x - 0.75 * d, 0.01)
	assert_almost_eq(float(near.get_instance_shader_parameter(&"fade_px")), t.overlap * 2.0, 0.01,
		"fades in across the overlap")
	s.update(0.0)
	assert_eq(float(s.strip_chunk(0, &"near").get_instance_shader_parameter(&"fade_px")), 0.0, "the first one doesn't")
	var root := near.get_parent()
	var order: Array[int] = []
	for c in root.get_children():
		if not c.is_queued_for_deletion():
			order.append(c.segment_index)
	var sorted := order.duplicate()
	sorted.sort()
	assert_eq(order, sorted, "later segments draw over earlier ones")


func test_missing_art_draws_a_labelled_placeholder() -> void:
	# Point the track at a folder with no art so the test holds once real art lands.
	var t: LevelTrackDef = (load(TRACK_PATH) as LevelTrackDef).duplicate()
	t.art_root = "res://assets/level1/_missing_track_art"
	var s := _streamer(t)
	s.update(0.0)
	var c := s.strip_chunk(0, &"far")
	assert_true(c.is_placeholder())
	assert_null(c.texture)
	assert_string_contains(TrackPlaceholder.caption(c.segment, c.layer.name), "PLACEHOLDER  s01_neon_gate / far")
	assert_true(s.terrain_chunk(0).is_placeholder())


func test_existing_art_is_streamed_in() -> void:
	TrackArt.synchronous = true
	var t := LevelTrackDef.new()
	t.art_root = "res://assets/level1"
	var l := SegmentLayerDef.new()
	l.name = &"bg_l1a_far"
	l.factor = 0.25
	t.default_layers = [l]
	var seg := SegmentDef.new()
	seg.id = &"backgrounds"
	t.segments = [seg]
	var s := _streamer(t)
	var c := s.strip_chunk(0, &"bg_l1a_far")
	if not FileAccess.file_exists(c.path):
		pending("assets/level1 is not in this checkout")
		return
	assert_false(c.is_placeholder())
	assert_not_null(c.texture, "the PNG at <art_root>/<segment>/<layer>.png is loaded")


func test_loop_layer_crossfades_at_segment_boundaries() -> void:
	var t: LevelTrackDef = load(TRACK_PATH)
	var b := t.start_of(3)
	var half := t.loop_crossfade * 0.5
	var before := TrackLoopLayer.blend_at(t, b - 640.0 - half - 10.0)
	assert_eq(before.z, 0.0, "one tile away from boundaries")
	var mid := TrackLoopLayer.blend_at(t, b - 640.0)
	assert_eq(Vector2(mid.x, mid.y), Vector2(2, 3))
	assert_almost_eq(mid.z, 0.5, 0.01, "half way through the crossfade at the boundary")
	var s := _streamer()
	assert_not_null(s.loop_layer(&"sky"), "the sky is a LOOP layer")


func test_level_without_a_track_keeps_the_tiled_backdrop() -> void:
	var b: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	b.setup(STAGE)
	assert_false(b.is_tracked())
	assert_gt(b.visible_layer_count(), 0, "tiled layers")
	b.setup(STAGE, TrackRuntime.new(load(TRACK_PATH), 90.0))
	assert_true(b.is_tracked())
	assert_eq(b.visible_layer_count(), 0, "the track replaces the tiled layers")
	b.setup(STAGE)
	assert_false(b.is_tracked(), "the next level without a track goes back to tiles")
	assert_gt(b.visible_layer_count(), 0)
