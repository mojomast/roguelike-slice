extends GutTest
## GHOST-1 contract tests: the standalone best-run GhostTrail. Recording is on a
## fixed rate and capped, playback interpolates and clamps, the packed form is a
## compact quantised round-trip and empty trails are safe.

const SAMPLES := 20


func test_records_positions_at_fixed_rate() -> void:
	var trail := GhostTrail.new()
	for i in SAMPLES * 2:
		var t := GhostTrail.SAMPLE_DT * 0.5 * float(i)
		trail.record(t, Vector2(float(i) * 10.0, float(i) * -4.0))
	assert_eq(trail.sample_count(), SAMPLES, "one sample per SAMPLE_DT is stored")
	for i in SAMPLES:
		var t := GhostTrail.SAMPLE_DT * float(i)
		var expected := Vector2(float(i * 2) * 10.0, float(i * 2) * -4.0)
		assert_almost_eq(trail.position_at(t).x, expected.x, 0.001,
			"sample %d x is the recorded one" % i)
		assert_almost_eq(trail.position_at(t).y, expected.y, 0.001,
			"sample %d y is the recorded one" % i)

	var capped := GhostTrail.new()
	for i in GhostTrail.MAX_SAMPLES + 5:
		capped.record(GhostTrail.SAMPLE_DT * float(i), Vector2(float(i), 0.0))
	assert_eq(capped.sample_count(), GhostTrail.MAX_SAMPLES, "the trail is capped")
	assert_true(capped.truncated(), "overflow flags truncation")
	var last_t := GhostTrail.SAMPLE_DT * float(GhostTrail.MAX_SAMPLES - 1)
	assert_almost_eq(capped.position_at(last_t).x, float(GhostTrail.MAX_SAMPLES - 1),
		0.001, "later samples are ignored")


func test_playback_interpolates() -> void:
	var trail := GhostTrail.new()
	trail.record(0.0, Vector2(0.0, 0.0))
	trail.record(1.0, Vector2(100.0, 50.0))
	assert_eq(trail.sample_count(), 2, "two samples are stored")

	assert_eq(trail.position_at(-5.0), Vector2(0.0, 0.0), "clamped before the start")
	assert_eq(trail.position_at(5.0), Vector2(100.0, 50.0), "clamped after the end")
	var mid := trail.position_at(0.5)
	assert_almost_eq(mid.x, 50.0, 0.001, "halfway x is interpolated")
	assert_almost_eq(mid.y, 25.0, 0.001, "halfway y is interpolated")
	var quarter := trail.position_at(0.25)
	assert_almost_eq(quarter.x, 25.0, 0.001, "quarter x is interpolated")
	assert_almost_eq(trail.duration(), 1.0, 0.001, "duration is the time span")


func test_trail_round_trips_compactly() -> void:
	var trail := GhostTrail.new()
	var count := 120
	for i in count:
		var t := GhostTrail.SAMPLE_DT * float(i)
		trail.record(t, Vector2(100.0 + float(i) * 3.7, 200.0 - float(i) * 1.3))

	var bytes := trail.to_packed()
	assert_gt(bytes.size(), 0, "a non-empty trail packs to bytes")
	assert_lt(bytes.size(), count * 8, "packed is smaller than raw float vectors")

	var restored := GhostTrail.from_packed(bytes)
	assert_eq(restored.sample_count(), trail.sample_count(), "sample count round-trips")
	for i in trail.sample_count():
		var t := GhostTrail.SAMPLE_DT * float(i)
		var original := trail.position_at(t)
		var copy := restored.position_at(t)
		assert_lt(original.distance_to(copy), GhostTrail.QUANT,
			"sample %d is restored within QUANT" % i)
	assert_almost_eq(restored.duration(), trail.duration(), GhostTrail.SAMPLE_DT,
		"duration round-trips within a sample step")


func test_empty_trail_is_safe() -> void:
	var trail := GhostTrail.new()
	assert_eq(trail.sample_count(), 0, "a fresh trail has no samples")
	assert_false(trail.truncated(), "a fresh trail is not truncated")
	assert_eq(trail.duration(), 0.0, "empty duration is zero")
	assert_eq(trail.position_at(0.0), Vector2.ZERO, "empty playback is the origin")
	assert_eq(trail.position_at(1000.0), Vector2.ZERO, "clamping an empty trail is safe")
	assert_true(trail.to_packed().is_empty(), "an empty trail packs to nothing")

	var restored := GhostTrail.from_packed(trail.to_packed())
	assert_eq(restored.sample_count(), 0, "an empty pack restores empty")
	assert_eq(restored.position_at(3.0), Vector2.ZERO, "restored empty playback is safe")

	var broken := GhostTrail.from_packed(PackedByteArray([0xFF, 0xFF, 0xFF]))
	assert_eq(broken.sample_count(), 0, "malformed bytes fall back to an empty trail")
