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


## The bonus is a second roll. The sector rng stays on the path a miss
## already took, which is what the autopilot seeds were tuned against.
func test_bonus_drop_does_not_advance_the_sector_rng() -> void:
	var parent := SeededRng.new(11)
	var twin := SeededRng.new(11)
	var table := DropTable.new()
	table.chance = 0.0
	var spawned: Array[Node2D] = []
	var world := WorldContext.new()
	world.rng = parent
	world.pickup_handler = func(id: StringName, at: Vector2) -> Node2D:
		var node := Node2D.new()
		node.position = at
		node.set_meta("pickup_id", id)
		spawned.append(node)
		return node
	var hits := 0
	for serial in 40:
		var entity := Entity.new()
		entity.serial = serial
		entity.position = Vector2(300, 200)
		var health := Health.new()
		health.max_hp = 1.0
		entity.add_child(health)
		var drop := DropOnDeath.new()
		drop.table = table
		entity.add_child(drop)
		add_child(entity)
		entity.tick(GameWorld.DT, world)
		var before := spawned.size()
		assert_true(entity.health().damage(1.0))
		if spawned.size() > before:
			hits += 1
			assert_true(bool(spawned[spawned.size() - 1].get_meta("abundant", false)))
		var missed := table.roll(twin, 0.0)
		assert_eq(missed, &"", "a zero table misses on the sector rng")
		assert_almost_eq(parent.randf(), twin.randf(), 0.00001, "the sector stream matches a plain miss")
		entity.free()
	assert_gt(hits, 8, "misses still drop from the side roll")
	assert_lt(hits, 40, "the side roll is not a certain drop")
	for node in spawned:
		node.free()


func test_the_soak_bot_leaves_bonus_drops() -> void:
	var field: PickupField = add_child_autofree(PickupField.new())
	var capsule := field.spawn(&"capsule", Vector2(200, 200))
	capsule.set_meta("abundant", true)
	var world := WorldContext.new()
	world.player_alive = true
	world.player_pos = Vector2(200, 200)
	world.set_meta(&"bot_pilot", true)
	field.tick(GameWorld.DT, world)
	assert_eq(field.live.size(), 1, "the autopilot does not collect the bonus drop")
	world.set_meta(&"bot_pilot", false)
	field.tick(GameWorld.DT, world)
	assert_eq(field.live.size(), 0, "a player still collects the bonus drop")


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
