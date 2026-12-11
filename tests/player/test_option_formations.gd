extends GutTest


func after_each() -> void:
	if InputMap.has_action("power"):
		Input.action_release("power")


func test_fixed_formation_keeps_offsets() -> void:
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	trail.reset(Vector2(200, 300))
	trail.set_count(4)
	var world := WorldContext.new()
	var ship := Vector2(200, 300)
	trail.update(1.0 / 60.0, world, ship)
	world.rules.values["option_formation"] = "fixed"
	trail.update(1.0 / 60.0, world, ship)
	var blending := trail.option_position(0, ship)
	assert_gt(absf(blending.y - ship.y), 0.0, "formation change starts blending")
	assert_lt(absf(blending.y - ship.y), OptionTrail.FIXED_VERTICAL_STEP,
		"formation change does not snap to the new offset")
	for i in 15:
		trail.update(1.0 / 60.0, world, ship)
	var expected: Array[float] = [-OptionTrail.FIXED_VERTICAL_STEP, OptionTrail.FIXED_VERTICAL_STEP,
		-2.0 * OptionTrail.FIXED_VERTICAL_STEP, 2.0 * OptionTrail.FIXED_VERTICAL_STEP]
	for i in 4:
		var p := trail.option_position(i, ship)
		assert_almost_eq(p.x, ship.x, 0.01)
		assert_almost_eq(p.y, ship.y + expected[i], 0.01)
	assert_lt(absf(trail.option_position(0, ship).y - ship.y), absf(trail.option_position(2, ship).y - ship.y),
		"later same-side options stack farther out")


func test_spread_options_fire_angled() -> void:
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	trail.reset(Vector2(300, 320))
	trail.set_count(3)
	var world := WorldContext.new()
	world.rules.values["option_formation"] = "spread"
	var ship := Vector2(300, 320)
	trail.update(1.0 / 60.0, world, ship)
	var angles := trail.option_angles()
	assert_eq(angles.size(), 3)
	assert_almost_eq(angles[0], -trail.spread_angle_step, 0.001)
	assert_almost_eq(angles[1], 0.0, 0.001)
	assert_almost_eq(angles[2], trail.spread_angle_step, 0.001)
	for i in 3:
		var offset := trail.option_position(i, ship) - ship
		assert_gt(offset.x, 0.0, "spread options fan around the ship's front")
		assert_almost_eq(offset.angle(), angles[i], 0.001)


func test_hold_power_cycles_formation() -> void:
	InputSetup.ensure_actions()
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	trail.reset(Vector2(200, 300))
	trail.set_count(1)
	var world := WorldContext.new()
	var ship := Vector2(200, 300)
	trail.update(1.0 / 60.0, world, ship)
	assert_eq(trail.formation, "trail")

	trail.can_cycle = false
	Input.action_press("power")
	for i in 32:
		trail.update(1.0 / 60.0, world, ship)
	Input.action_release("power")
	trail.update(1.0 / 60.0, world, ship)
	assert_eq(trail.formation, "trail", "can_cycle=false ignores the hold")

	trail.can_cycle = true
	Input.action_press("power")
	for i in 32:
		trail.update(1.0 / 60.0, world, ship)
	assert_eq(trail.formation, "orbit")
	for i in 20:
		trail.update(1.0 / 60.0, world, ship)
	assert_eq(trail.formation, "orbit", "one hold cycles only once")
	Input.action_release("power")
	trail.update(1.0 / 60.0, world, ship)

	Input.action_press("power")
	for i in 32:
		trail.update(1.0 / 60.0, world, ship)
	Input.action_release("power")
	assert_eq(trail.formation, "fixed")


func test_existing_trail_and_orbit_unchanged() -> void:
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	trail.reset(Vector2(100, 300))
	trail.set_count(2)
	for i in 60:
		trail.record(Vector2(100 + i * 4, 300), true)
	var ship := Vector2(100 + 59 * 4, 300)
	trail.update(1.0 / 60.0, WorldContext.new(), ship)
	assert_almost_eq(trail.option_position(0, ship).x, ship.x - OptionTrail.SPACING * 4.0, 0.01)
	assert_almost_eq(trail.option_position(1, ship).x, ship.x - OptionTrail.SPACING * 8.0, 0.01)

	var orbit: OptionTrail = add_child_autofree(OptionTrail.new())
	orbit.reset(Vector2(300, 300))
	orbit.mode = "orbit"
	orbit.set_count(3)
	orbit.update(1.0 / 60.0, WorldContext.new(), Vector2(300, 300))
	for i in 3:
		assert_almost_eq(orbit.option_position(i, Vector2(300, 300)).distance_to(Vector2(300, 300)),
			OptionTrail.ORBIT_RADIUS, 0.5)
