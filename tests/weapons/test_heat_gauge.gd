extends GutTest


func _overheat(g: HeatGauge, now_s: float = 0.0) -> void:
	g.try_fire(now_s)


func test_firing_builds_heat_and_overheats() -> void:
	var g := HeatGauge.new()
	g.configure(0.25, 0.5, 1.0)
	assert_almost_eq(g.heat(), 0.0, 0.0001, "starts cool")
	assert_false(g.is_overheated(0.0))

	assert_true(g.try_fire(0.0), "first shot fires")
	assert_almost_eq(g.heat(), 0.25, 0.0001)
	assert_true(g.try_fire(0.1))
	assert_almost_eq(g.heat(), 0.5, 0.0001)
	assert_true(g.try_fire(0.2))
	assert_almost_eq(g.heat(), 0.75, 0.0001)

	assert_true(g.try_fire(0.3), "the shot that fills the gauge still fires")
	assert_almost_eq(g.heat(), 1.0, 0.0001)
	assert_true(g.is_overheated(0.3), "1.0 heat overheats")
	assert_false(g.try_fire(0.4), "no firing while overheated")
	assert_almost_eq(g.heat(), 1.0, 0.0001, "a refused shot adds no heat")


func test_overheat_locks_until_cooled() -> void:
	var g := HeatGauge.new()
	g.configure(0.5, 5.0, 1.0)
	_overheat(g, 0.0)
	_overheat(g, 0.1)
	assert_true(g.is_overheated(0.1))

	g.tick(0.5, 0.4)
	assert_almost_eq(g.heat(), 0.0, 0.0001, "cooled past the resume threshold")
	assert_true(g.is_overheated(0.5), "still locked inside the lockout window")
	assert_false(g.try_fire(0.5), "locked even though heat is gone")
	assert_false(g.is_overheated(1.2), "lockout elapsed and heat below resume")
	assert_true(g.try_fire(1.2), "fires again after the lock clears")


func test_cooling_rate_and_vent_bonus() -> void:
	var g := HeatGauge.new()
	g.configure(0.2, 0.4, 1.0)
	g.try_fire(0.0)
	assert_almost_eq(g.heat(), 0.2, 0.0001)

	g.tick(0.1, 0.1)
	assert_almost_eq(g.heat(), 0.16, 0.0001, "base cooling before the vent delay")

	g.tick(0.5, 0.1)
	assert_almost_eq(g.heat(), 0.08, 0.0001, "vent cooling at VENT_MULT")

	g.tick(0.6, 0.5)
	assert_almost_eq(g.heat(), 0.0, 0.0001, "heat never goes below zero")


func test_round_trips_through_dict() -> void:
	var g := HeatGauge.new()
	g.configure(0.25, 0.5, 1.0)
	g.try_fire(0.0)
	g.try_fire(0.1)
	var copy := HeatGauge.new().from_dict(g.to_dict())
	assert_almost_eq(copy.heat(), g.heat(), 0.0001)
	assert_almost_eq(copy.heat_per_shot, 0.25, 0.0001)
	assert_almost_eq(copy.cool_per_s, 0.5, 0.0001)
	assert_almost_eq(copy.overheat_lockout_s, 1.0, 0.0001)
	assert_true(copy.try_fire(0.2), "restored gauge keeps firing")
	assert_almost_eq(copy.heat(), 0.75, 0.0001)

	var locked := HeatGauge.new()
	locked.configure(0.5, 0.5, 1.0)
	_overheat(locked, 0.0)
	_overheat(locked, 0.1)
	var restored := HeatGauge.new().from_dict(locked.to_dict())
	assert_true(restored.is_overheated(0.2), "overheat state survives the round trip")
	assert_false(restored.try_fire(0.2))
