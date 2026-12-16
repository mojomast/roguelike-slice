extends GutTest


func test_destroyed_turret_is_not_an_aim_target_while_another_locks_the_core() -> void:
	var boss := BossFactory.build(load("res://data/bosses/dreadnought.tres"))
	add_child_autofree(boss)
	boss.position = Vector2(880, 360)
	(boss.get_component(BossBrain) as BossBrain).mode = BossBrain.Mode.FIGHT
	var world := WorldContext.new()
	world.enemies = [boss]
	var fore := boss.get_node("Part_turret_fore") as BossPart
	var aft := boss.get_node("Part_turret_aft") as BossPart
	var core := boss.get_node("CoreHitbox") as Hitbox
	var bot := Autopilot.new()
	var player := Vector2(300, 192)
	assert_eq(bot._pick_target(world, player), fore.hitbox.global_position)
	fore.health().damage(10000.0)
	assert_true(fore.dead)
	assert_true(core.armored, "A living exposing part still protects the core")
	assert_eq(bot._pick_target(world, player), aft.hitbox.global_position,
		"The retained dead part must not steal aim from a living turret")
	aft.health().damage(10000.0)
	assert_false(core.armored)
	assert_eq(bot._pick_target(world, player), core.global_position,
		"Aim returns to the exposed core once the protecting turrets die")
