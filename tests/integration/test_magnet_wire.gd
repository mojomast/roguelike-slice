extends GutTest
## WIRE-MAGNET: PickupField pulls through MagnetModel (reach bonus, vacuum),
## but never slower than the original flat pull (PickupField.PULL_FLOOR).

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


func _bob(age: float) -> float:
	return sin(age * 3.0) * 12.0 * DT


func test_pull_speed_never_below_old_flat_pull() -> void:
	var f := _field()
	var player := Vector2(200, 300)
	for x in [210.0, 300.0, 450.0, 599.0]:
		assert_gte(f.pull_speed(Vector2(x, 300), player, 400.0), PickupField.PULL_FLOOR,
			"pull at %d px is at least the old flat pull" % int(x - 200.0))
	f.magnet.start_vacuum(1.0)
	assert_gte(f.pull_speed(Vector2(1200, 300), player, 0.0), PickupField.PULL_FLOOR,
		"a vacuum pull is at least the old flat pull")


func test_pickup_at_rim_moves_at_the_old_flat_pull() -> void:
	var f := _field()
	var w := _world(400.0)
	w.player_pos = Vector2(200, 300)
	var c := f.spawn(&"capsule", Vector2(590, 300))
	f.tick(DT, w)
	var age: float = c.get_meta("age")
	var drifted := Vector2(590, 300) + PickupField.DRIFT * DT + Vector2(0, _bob(age))
	var expected := drifted + (w.player_pos - drifted).normalized() * PickupField.PULL_FLOOR * DT
	assert_almost_eq(c.position.x, expected.x, 0.001, "rim pull is the old 420 px/s on top of drift")
	assert_almost_eq(c.position.y, expected.y, 0.001)


func test_radius_bonus_extends_reach() -> void:
	var f := _field()
	var w := _world(100.0)
	w.player_pos = Vector2(200, 300)
	var c := f.spawn(&"capsule", Vector2(340, 300))
	f.tick(DT, w)
	assert_almost_eq(c.position.x, 340.0 + PickupField.DRIFT.x * DT, 0.001,
		"outside the base reach the capsule only drifts")
	var g := _field()
	g.magnet.set_radius_bonus(0.5)
	var d := g.spawn(&"capsule", Vector2(340, 300))
	g.tick(DT, w)
	assert_lt(d.position.x, 340.0 + PickupField.DRIFT.x * DT - 1.0,
		"a +50% reach bonus pulls the same capsule in")


func test_vacuum_pulls_far_pickups() -> void:
	var f := _field()
	var w := _world()
	w.player_pos = Vector2(200, 300)
	var far := f.spawn(&"capsule", Vector2(1000, 300))
	f.magnet.start_vacuum(1.0)
	f.tick(DT, w)
	assert_true(f.magnet.is_vacuum_active(), "a fresh vacuum survives one tick")
	assert_almost_eq(far.position.x,
		1000.0 + PickupField.DRIFT.x * DT - PickupField.PULL_FLOOR * DT, 0.01,
		"a far pickup is pulled at the floor speed even outside the radius")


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
		expected_y += _bob(DT * float(i + 1))
	assert_almost_eq(c.position.y, expected_y, 0.001, "the old drift bob is unchanged")
