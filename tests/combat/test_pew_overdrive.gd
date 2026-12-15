extends GutTest


func test_full_meter_locks_until_exactly_four_seconds() -> void:
	var drive := PewOverdrive.new()
	var world := GameWorld.new()
	add_child_autofree(world)
	drive.credit(99)
	assert_false(drive.activate(&"beam"))
	drive.credit(10)
	assert_true(drive.activate(&"beam"))
	drive.credit(100)
	assert_false(drive.activate(&"wave"))
	watch_signals(EventBus)
	for tick in 239:
		drive.advance(world.bullets, Vector2.ZERO)
	assert_signal_not_emitted(EventBus, "overdrive_finished")
	drive.advance(world.bullets, Vector2.ZERO)
	assert_signal_emitted_with_parameters(EventBus, "overdrive_finished", [Vector2.ZERO, 0, &"solar_lance"])
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 7)
	assert_eq(drive.energy, 0)


func test_conversion_caps_apply_to_dense_front_but_leave_rear_and_specials() -> void:
	var world := GameWorld.new()
	add_child_autofree(world)
	var drive := world.overdrive
	drive.credit(100)
	drive.activate(&"wave")
	var field := world.bullets
	var round_def := BulletDef.new()
	round_def.interaction = ProjectileClass.Kind.ABSORBABLE
	for i in 70:
		field.spawn(round_def, Vector2.RIGHT, Vector2.LEFT, BulletField.Team.ENEMY)
	field.spawn(round_def, Vector2.LEFT, Vector2.LEFT, BulletField.Team.ENEMY)
	var spike := BulletDef.new()
	spike.interaction = ProjectileClass.Kind.UNREFLECTABLE
	field.spawn(spike, Vector2.RIGHT, Vector2.LEFT, BulletField.Team.ENEMY)
	assert_eq(drive.intercept(field, Vector2.ZERO).size(), 6)
	for tick in 12:
		drive.advance(field, Vector2.ZERO)
		drive.intercept(field, Vector2.ZERO)
	assert_eq(drive.absorbed, 64)
	assert_eq(field.count(BulletField.Team.ENEMY), 8)
	assert_eq(field.count(BulletField.Team.PLAYER), 0)
