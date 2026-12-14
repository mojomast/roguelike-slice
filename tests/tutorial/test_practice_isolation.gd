extends GutTest

const LAYOUT := preload("res://data/power_bar/classic.tres")
const TARGET := preload("res://data/enemies/weaver.tres")


func test_waiting_for_a_drill_neither_feeds_the_bar_nor_upgrades_drones() -> void:
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	var rules := RuleSet.new()
	var pilot := TypingDirector.NeutralIntent.new()
	world.setup_run(LAYOUT, rules, 3, pilot, false, true)
	_wait_and_spawn(world, rules)
	assert_eq(world.pickups.live.size(), 0)
	assert_null(world.ctx.enemies[0].get_component(EnemySize))

	world.setup_run(LAYOUT, rules, 3, pilot)
	_wait_and_spawn(world, rules)
	assert_eq(world.pickups.live.size(), 1)
	assert_not_null(world.ctx.enemies[0].get_component(EnemySize))


func _wait_and_spawn(world: GameWorld, rules: RuleSet) -> void:
	world.begin_sector(StageDef.new(), rules, SeededRng.new(7), 0)
	world.ctx.time = 60.0
	world._tick_supply(60.0)
	world.spawn_extra(TARGET, Vector2(1240, 320))
