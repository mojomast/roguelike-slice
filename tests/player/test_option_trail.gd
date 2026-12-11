extends GutTest


func test_options_follow_recorded_path_at_spacing() -> void:
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	trail.reset(Vector2(100, 300))
	trail.set_count(2)
	for i in 60:
		trail.record(Vector2(100 + i * 4, 300), true)
	var ship := Vector2(100 + 59 * 4, 300)
	var p0 := trail.option_position(0, ship)
	var p1 := trail.option_position(1, ship)
	assert_almost_eq(p0.x, ship.x - OptionTrail.SPACING * 4.0, 0.01)
	assert_almost_eq(p1.x, ship.x - OptionTrail.SPACING * 8.0, 0.01)


func test_parked_ship_does_not_collapse_options() -> void:
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	trail.reset(Vector2(100, 300))
	trail.set_count(1)
	for i in 30:
		trail.record(Vector2(100 + i * 5, 300), true)
	var before := trail.option_position(0, Vector2(245, 300))
	for i in 60:
		trail.record(Vector2(245, 300), false)
	assert_eq(trail.option_position(0, Vector2(245, 300)), before)


func test_orbit_mode_circles_the_ship() -> void:
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	trail.reset(Vector2(300, 300))
	trail.mode = "orbit"
	trail.set_count(3)
	for i in 3:
		assert_almost_eq(trail.option_position(i, Vector2(300, 300)).distance_to(Vector2(300, 300)),
			OptionTrail.ORBIT_RADIUS, 0.5)
