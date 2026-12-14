extends GutTest
## WIRE-MAGNET: the live PickupField tick drives its pull through MagnetModel.

const DT := 1.0 / 60.0


func _field() -> PickupField:
	return add_child_autofree(PickupField.new()) as PickupField


func _world(magnet: float = 0.0) -> WorldContext:
	var w := WorldContext.new()
	if magnet > 0.0:
		var u := UpgradeDef.new()
		u.effects = {"capsule_magnet": magnet}
		w.rules.apply(u)
	return w


func test_pickups_pull_with_magnet_model_velocity() -> void:
	var f := _field()
	var w := _world(400.0)
	w.player_pos = Vector2(200, 300)
	var c := f.spawn(&"capsule", Vector2(400, 300))
	var start := c.position
	var radius := f.magnet.effective_radius(400.0)
	var velocity := f.magnet.velocity_for(start, w.player_pos, radius, PickupField.DRIFT)
	f.tick(DT, w)
	var age: float = c.get_meta("age")
	var bob := Vector2(0, sin(age * 3.0) * 12.0 * DT)
	assert_lt(c.position.x, start.x, "the capsule moves toward the player")
	assert_almost_eq(c.position.x, start.x + velocity.x * DT, 0.001,
		"the step uses MagnetModel.velocity_for instead of the flat pull")
	assert_almost_eq(c.position.y, start.y + velocity.y * DT + bob.y, 0.001)


func test_vacuum_pulls_every_pickup_at_max_pull() -> void:
	var f := _field()
	var w := _world()
	w.player_pos = Vector2(200, 300)
	var far := f.spawn(&"capsule", Vector2(1000, 300))
	var near := f.spawn(&"capsule", Vector2(320, 300))
	f.magnet.start_vacuum(1.0)
	f.tick(DT, w)
	assert_true(f.magnet.is_vacuum_active(), "a fresh vacuum survives one tick")
	assert_almost_eq(far.position.x, 1000.0 - MagnetModel.MAX_PULL * DT, 0.001,
		"a far pickup is pulled at MAX_PULL even outside the radius")
	assert_almost_eq(near.position.x, 320.0 - MagnetModel.MAX_PULL * DT, 0.001,
		"a near pickup is pulled at MAX_PULL too")


func test_no_magnet_rule_keeps_the_old_drift() -> void:
	var f := _field()
	var w := _world()
	w.player_pos = Vector2(200, 600)
	var c := f.spawn(&"capsule", Vector2(800, 300))
	var start := c.position
	var ticks := 30
	for _i in ticks:
		f.tick(DT, w)
	assert_almost_eq(c.position.x, start.x + PickupField.DRIFT.x * DT * float(ticks), 0.001,
		"with no magnet rule the capsule drifts at the old speed")
	var expected_y := start.y
	for i in ticks:
		var age := DT * float(i + 1)
		expected_y += sin(age * 3.0) * 12.0 * DT
	assert_almost_eq(c.position.y, expected_y, 0.001, "the old drift bob is unchanged")
