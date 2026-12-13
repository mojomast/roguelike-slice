extends GutTest

const HIT_RADIUS := 10.0


func _at(x: float, y: float) -> Vector2:
	return Vector2(x, y)


func _bullet(id: int, pos: Vector2) -> Dictionary:
	return {"id": id, "pos": pos}


func test_near_miss_counts_once_per_bullet() -> void:
	var tracker := GrazeTracker.new()
	var band := HIT_RADIUS + GrazeTracker.GRAZE_MARGIN * 0.5
	var bullets: Array = [
		_bullet(4, _at(band, 0.0)),
		_bullet(2, _at(0.0, band)),
		_bullet(9, _at(0.0, HIT_RADIUS + GrazeTracker.GRAZE_MARGIN + 5.0)),
	]
	var first := tracker.check(Vector2.ZERO, HIT_RADIUS, bullets)
	assert_eq(first.size(), 2, "both near misses graze")
	assert_eq(int(first[0]), 2, "ids are sorted")
	assert_eq(int(first[1]), 4)
	var second := tracker.check(Vector2.ZERO, HIT_RADIUS, bullets)
	assert_eq(second.size(), 0, "each bullet id grazes at most once")
	assert_almost_eq(tracker.meter(), 2.0 * GrazeTracker.GRAZE_FILL, 0.0001)


func test_hit_is_not_a_graze() -> void:
	var tracker := GrazeTracker.new()
	var bullets: Array = [
		_bullet(1, _at(HIT_RADIUS * 0.5, 0.0)),
		_bullet(2, Vector2.ZERO),
	]
	assert_eq(tracker.check(Vector2.ZERO, HIT_RADIUS, bullets).size(), 0, "inside hit radius is a hit")
	assert_almost_eq(tracker.meter(), 0.0, 0.0001, "hits never fill the meter")
	assert_eq(tracker.check(Vector2.ZERO, HIT_RADIUS, [_bullet(3, _at(HIT_RADIUS, 0.0))]).size(), 1, "the band starts at hit_radius")


func test_graze_meter_fills_and_drains() -> void:
	var tracker := GrazeTracker.new()
	assert_almost_eq(tracker.meter(), 0.0, 0.0001)
	tracker.check(Vector2.ZERO, HIT_RADIUS, [_bullet(1, _at(HIT_RADIUS + 1.0, 0.0))])
	assert_almost_eq(tracker.meter(), GrazeTracker.GRAZE_FILL, 0.0001, "one graze adds GRAZE_FILL")
	var before := tracker.meter()
	tracker.tick(0.2)
	assert_almost_eq(tracker.meter(), before - GrazeTracker.DRAIN_PER_S * 0.2, 0.0001, "tick drains DRAIN_PER_S")
	var bullets: Array = []
	for id in range(2, 12):
		bullets.append(_bullet(id, _at(HIT_RADIUS + 1.0, 0.0)))
	tracker.check(Vector2.ZERO, HIT_RADIUS, bullets)
	assert_almost_eq(tracker.meter(), 1.0, 0.0001, "meter clamps at 1.0")
	assert_true(tracker.try_spend(), "full meter can be spent")
	assert_almost_eq(tracker.meter(), 0.0, 0.0001, "spending empties the meter")
	assert_false(tracker.try_spend(), "empty meter cannot be spent")
	tracker.tick(100.0)
	assert_almost_eq(tracker.meter(), 0.0, 0.0001, "drain clamps at 0.0")


func test_forget_allows_regraze() -> void:
	var tracker := GrazeTracker.new()
	var bullets: Array = [_bullet(7, _at(HIT_RADIUS + 2.0, 0.0))]
	assert_eq(tracker.check(Vector2.ZERO, HIT_RADIUS, bullets).size(), 1)
	assert_eq(tracker.check(Vector2.ZERO, HIT_RADIUS, bullets).size(), 0, "remembered id is skipped")
	tracker.forget(7)
	assert_eq(tracker.check(Vector2.ZERO, HIT_RADIUS, bullets).size(), 1, "forgotten id grazes again")
	assert_almost_eq(tracker.meter(), 2.0 * GrazeTracker.GRAZE_FILL, 0.0001)
