extends GutTest
## Powerups are stocked on a timer in every region, and a capsule reads as
## cyan and gold (never brown, tan or rust) with a bob and a pulse.

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")


func test_supply_capsules_spawn_in_every_region() -> void:
	for level in LevelLibrary.all():
		var world := GameWorld.new()
		add_child(world)
		world.set_physics_process(false)
		var run := RunState.new(3)
		world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())
		world.begin_sector(level.stage, run.rules(), run.sector_rng(), 0, null)
		for _i in int(2.0 / GameWorld.DT):
			world.step(GameWorld.DT)
		var capsules := 0
		for node in world.pickups.live:
			if node.get_meta("pickup_id") == &"capsule":
				capsules += 1
		assert_gt(capsules, 0, "%s spawned a capsule" % level.id)
		world.free()


func test_existing_drop_tables_are_more_generous() -> void:
	assert_gt(DropOnDeath.ABUNDANT_BONUS, 0.4, "enemy drops roll extra often")
	var table := DropTable.new()
	table.chance = 0.35
	var hits := 0
	var rng := SeededRng.new(5)
	for _i in 200:
		if table.roll(rng, DropOnDeath.ABUNDANT_BONUS) == &"capsule":
			hits += 1
	assert_gt(hits, 140, "a 0.35 table with the bonus drops most of the time")


func test_capsules_bob_pulse_and_use_a_hot_halo() -> void:
	var field: PickupField = add_child_autofree(PickupField.new())
	var world := WorldContext.new()
	world.player_pos = Vector2(-2000, -2000)
	world.player_alive = true
	var capsule := field.spawn(&"capsule", Vector2(500, 300))
	var ticks := 31
	var dt := 1.0 / 60.0
	for _i in ticks:
		field.tick(dt, world)
	var expected_y := 300.0
	for i in ticks:
		expected_y += sin(dt * float(i + 1) * 3.0) * 12.0 * dt
	assert_almost_eq(capsule.position.x, 500.0 + PickupField.DRIFT.x * dt * float(ticks), 0.001,
		"the capsule still drifts at the old speed")
	assert_almost_eq(capsule.position.y, expected_y, 0.001, "the old drift bob is unchanged")
	var age := float(capsule.get_meta("age"))
	assert_gt(absf(PickupField.halo_shift(age).y), 1.0, "the halo bobs around the capsule")
	assert_gt(absf(PickupField.halo_pulse(age) - 1.0), 0.01, "the halo pulses")
	assert_gt(PickupField.HALO_CYAN.g, 1.2, "the halo is a bright cyan")
	assert_gt(PickupField.HALO_CYAN.b, 1.2)
	assert_gt(PickupField.HALO_GOLD.r, 1.2, "the rim is hot gold, not brown")
	assert_gt(PickupField.HALO_GOLD.g, 1.0)
	assert_lt(PickupField.HALO_GOLD.b, 0.6)
