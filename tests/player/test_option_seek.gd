extends GutTest


func test_seek_formation_moves_options_toward_enemies() -> void:
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	var ship := Vector2(200, 300)
	trail.reset(ship)
	trail.set_count(2)
	var enemy := Entity.new()
	enemy.position = Vector2(420, 300)
	add_child_autofree(enemy)
	var world := WorldContext.new()
	world.enemies.append(enemy)
	world.rules.values["option_formation"] = "seek"
	trail.update(1.0 / 60.0, world, ship)
	var start_distance: Array[float] = []
	for p in trail.positions():
		start_distance.append(p.distance_to(enemy.global_position))
	for i in 120:
		trail.update(1.0 / 60.0, world, ship)
	for i in 2:
		var p := trail.option_position(i, ship)
		var distance := p.distance_to(enemy.global_position)
		assert_lt(distance, start_distance[i], "option %d drifts toward the enemy" % i)
		assert_almost_eq(distance, OptionTrail.SEEK_STANDOFF, 2.0, "option %d holds stand-off" % i)
		assert_true(p.distance_to(ship) <= OptionTrail.SEEK_LEASH + 0.5,
			"option %d never strays past the leash" % i)


func test_seek_options_return_without_targets() -> void:
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	var ship := Vector2(200, 300)
	trail.reset(ship)
	trail.set_count(2)
	var world := WorldContext.new()
	trail.update(1.0 / 60.0, world, ship)
	var home: Array[Vector2] = []
	for i in 2:
		home.append(trail.option_position(i, ship))
	var enemy := Entity.new()
	enemy.position = Vector2(420, 300)
	add_child_autofree(enemy)
	world.enemies.append(enemy)
	world.rules.values["option_formation"] = "seek"
	for i in 120:
		trail.update(1.0 / 60.0, world, ship)
	assert_gt(trail.option_position(0, ship).distance_to(home[0]), 20.0,
		"options leave the trail while hunting")
	world.enemies.clear()
	for i in 150:
		trail.update(1.0 / 60.0, world, ship)
	for i in 2:
		assert_almost_eq(trail.option_position(i, ship).distance_to(home[i]), 0.0, 1.0,
			"option %d eases back to its trail slot" % i)


func test_seeker_drones_card_sets_formation() -> void:
	var def: UpgradeDef = load("res://data/upgrades/seeker_drones.tres")
	assert_not_null(def)
	assert_eq(def.id, &"seeker_drones")
	assert_eq(def.rarity, UpgradeDef.Rarity.RARE)
	assert_true("option" in def.tags)
	assert_eq(String(def.effects.get("option_formation", "")), "seek")
	var rules := RuleSet.new()
	rules.apply(def)
	assert_eq(rules.s("option_formation"), "seek")
	var trail: OptionTrail = add_child_autofree(OptionTrail.new())
	trail.reset(Vector2(200, 300))
	trail.set_count(1)
	var world := WorldContext.new()
	world.rules = rules
	trail.update(1.0 / 60.0, world, Vector2(200, 300))
	assert_eq(trail.formation, "seek")
	assert_eq(trail.option_angles().size(), 1, "seeking options still fire")
	assert_almost_eq(trail.option_angles()[0], 0.0, 0.001, "seek keeps the classic forward shot")
