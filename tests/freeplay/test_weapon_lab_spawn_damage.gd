extends GutTest

const LAYOUT := preload("res://data/power_bar/classic.tres")
const SHOT := preload("res://data/bullets/player_shot.tres")
const WEAVER := preload("res://data/enemies/weaver.tres")

var world: GameWorld
var spawner: WeaponLabSpawner
var numbers: WeaponLabDamageNumbers


func before_each() -> void:
	world = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	var run := RunState.new(TrainingSession.SEED)
	world.setup_run(LAYOUT, run.rules(), 3, null, false, true)
	world.begin_sector(StageDef.new(), run.rules(), run.sector_rng(), 0)
	world.step_hook = _step
	spawner = WeaponLabSpawner.new()
	spawner.setup(world)
	numbers = WeaponLabDamageNumbers.new()
	world.add_child(numbers)
	numbers.watch_world(world)


func _step(dt: float, _alive: int) -> void:
	spawner.tick(dt)
	numbers.watch_world(world)
	numbers.tick(dt)


func _hurt(enemy: Entity, amount: float) -> void:
	world.ctx.damage(enemy.get_component(Hitbox) as Hitbox, amount, enemy.global_position)


func test_empty_stays_empty_after_reset_and_switches_back() -> void:
	var targets := WeaponLabTargets.new()
	targets.setup(world)
	assert_true(targets.set_scenario(WeaponLabTargets.SCENARIO_EMPTY))
	assert_eq(targets.scenario_name(targets.scenario), "Empty range")
	targets.reset()
	for _i in 180:
		targets.tick(GameWorld.DT)
	assert_eq(world.ctx.enemies.size(), 0)
	assert_eq(targets.incoming_count(), 0)
	assert_true(targets.set_scenario(WeaponLabTargets.SCENARIO_GROUP))
	assert_eq(targets.live_count(), 3)
	_hurt(targets.live_targets()[0], 0.25)
	assert_eq(numbers.live_count(), 1, "standard range targets also report damage")


func test_all_authored_enemies_are_selectable_in_id_order() -> void:
	var defs := ResourceDirectory.index_by_id("res://data/enemies")
	var catalog := WeaponLabSpawner.catalog()
	assert_eq(catalog.size(), defs.size())
	var previous := ""
	for row in catalog:
		var id: StringName = row.id
		var def := defs[id] as EnemyDef
		assert_true(String(id) > previous, String(id))
		previous = String(id)
		assert_eq(row.display_name, def.display_name)
		assert_eq(spawner.spawn(id, 1, false), 1, String(id))
		var enemy := world.ctx.enemies[0]
		assert_eq(enemy.def, def)
		assert_eq(enemy.health().hp, def.hp)
		assert_true((enemy.get_component(Hitbox) as Hitbox).is_attached())
		spawner.clear()


func test_refuses_unknown_and_invalid_counts_and_admits_only_remaining_budget() -> void:
	assert_eq(spawner.spawn(&"unknown", 1, true), 0)
	assert_eq(spawner.spawn(&"dart", 2, true), 0)
	assert_eq(spawner.spawn(&"dart", 999, true), 0)
	assert_eq(world.ctx.enemies.size(), 0)
	assert_eq(spawner.spawn(&"dart", 5, true), 5)
	assert_eq(spawner.spawn(&"weaver", 3, true), 3)
	assert_eq(spawner.spawn(&"carrier", 5, true), 4)
	assert_eq(spawner.spawn(&"dart", 1, true), 0)
	assert_eq(spawner.live_count(), WeaponLabSpawner.MAX_ENEMIES)
	var positions: Dictionary = {}
	for enemy in world.ctx.enemies:
		assert_true(world.ctx.on_screen(enemy.position))
		positions[enemy.position] = true
	assert_eq(positions.size(), WeaponLabSpawner.MAX_ENEMIES)
	var first := world.ctx.enemies[0].position
	_hurt(world.ctx.enemies[0], 10.0)
	assert_eq(spawner.spawn(&"dart", 1, true), 1)
	assert_eq(world.ctx.enemies[-1].position, first)
	world.clear_field()
	spawner.tick(GameWorld.DT)
	assert_eq(spawner.live_count(), 0)


func test_stationary_holds_even_scripted_motion_and_keeps_fire_and_authored_hp() -> void:
	var velocity := WEAVER.move.velocity
	var hp := WEAVER.hp
	world.ctx.enemy_hp_scale = 2.0
	var homes: Array[Vector2] = []
	for id: StringName in [&"weaver", &"walker", &"lancer", &"crayon_sprinter"]:
		assert_eq(spawner.spawn(id, 1, true), 1)
		homes.append(world.ctx.enemies[-1].position)
	assert_eq(spawner.spawn(&"weaver", 1, false), 1)
	var moving := world.ctx.enemies[-1]
	var start := moving.position
	for _i in 90:
		world.step(GameWorld.DT)
	for i in homes.size():
		assert_eq(world.ctx.enemies[i].position, homes[i])
	assert_lt(moving.position.x, start.x)
	assert_eq(moving.health().hp, hp)
	assert_eq(world.ctx.enemies[0].health().hp, hp)
	assert_eq(WEAVER.move.velocity, velocity)
	assert_eq(WEAVER.hp, hp)
	assert_gt((moving.get_component(Emitter) as Emitter).shots_fired, 0)
	assert_gt(world.bullets.count(BulletField.Team.ENEMY), 0)
	spawner.clear()
	assert_eq(world.ctx.enemies.size(), 0)
	assert_eq(world.bullets.count(BulletField.Team.ENEMY), 0)


func test_death_children_share_budget_and_are_watched_in_the_same_step() -> void:
	spawner.spawn(&"brood_pod", 1, false)
	spawner.spawn(&"dart", 5, true)
	spawner.spawn(&"dart", 5, true)
	_hurt(world.ctx.enemies[0], 100.0)
	assert_eq(world.ctx.enemies.size(), WeaponLabSpawner.MAX_ENEMIES)
	assert_eq(spawner.live_count(), WeaponLabSpawner.MAX_ENEMIES)
	var child := world.ctx.enemies[-1]
	assert_eq(child.entity_id, &"swarmling")
	_hurt(child, 0.1)
	assert_eq(numbers.live_count(), 2)
	spawner.clear()
	assert_eq(world.ctx.enemies.size(), 0)
	assert_true(child.dead)
	assert_false((child.get_component(Hitbox) as Hitbox).is_attached())
	spawner.spawn(&"splitter", 1, true)
	_hurt(world.ctx.enemies[0], 10.0)
	assert_eq(spawner.live_count(), 3)


func test_carrier_children_are_bounded_and_cleared_even_after_parent_death() -> void:
	spawner.spawn(&"carrier", 5, true)
	spawner.spawn(&"carrier", 5, true)
	for _i in 155:
		world.step(GameWorld.DT)
	assert_eq(spawner.live_count(), WeaponLabSpawner.MAX_ENEMIES)
	assert_eq(world.ctx.enemies.size(), spawner.live_count())
	assert_eq(world.ctx.enemies[-1].entity_id, &"dart")
	_hurt(world.ctx.enemies[0], 100.0)
	assert_eq(spawner.live_count(), WeaponLabSpawner.MAX_ENEMIES - 1)
	spawner.clear()
	assert_eq(world.ctx.enemies.size(), 0)
	assert_eq(spawner.live_count(), 0)


func test_only_accepted_hits_display_and_lethal_amount_outlives_despawn() -> void:
	spawner.spawn(&"dart", 1, true)
	var enemy := world.ctx.enemies[0]
	var at := enemy.global_position
	var box := enemy.get_component(Hitbox) as Hitbox
	box.armored = true
	assert_true(world.bullets.spawn(SHOT, at, Vector2.ZERO, BulletField.Team.PLAYER))
	world.step(GameWorld.DT)
	assert_eq(world.bullets.count(BulletField.Team.PLAYER), 0)
	assert_eq(numbers.live_count(), 0)
	box.armored = false
	enemy.health().invulnerable_time = 1.0
	_hurt(enemy, 2.0)
	world.controller.health.invulnerable_time = 0.0
	world.controller.health.damage(0.1)
	assert_eq(numbers.live_count(), 0)
	enemy.health().invulnerable_time = 0.0
	box.damage_mult = 2.5
	assert_true(world.bullets.spawn(SHOT, at, Vector2.ZERO, BulletField.Team.PLAYER))
	world.step(GameWorld.DT)
	assert_true(enemy.dead)
	assert_eq(numbers.live_count(), 1)
	var row := numbers.records[0]
	assert_eq(row.amount, SHOT.damage * box.damage_mult, "Health reports full lethal damage")
	assert_eq(row.remaining, 0.0)
	assert_eq(row.origin, at)
	assert_lt(row.position.y, at.y)
	await get_tree().process_frame
	assert_false(is_instance_valid(enemy))
	assert_true(row.active, "without a fixed tick the readout is frozen")
	numbers.tick(WeaponLabDamageNumbers.LIFETIME)
	assert_eq(numbers.live_count(), 0)


func test_fractional_hits_merge_per_enemy_and_stop_rising_in_reduced_motion() -> void:
	spawner.spawn(&"weaver", 3, true)
	var first := world.ctx.enemies[0]
	var second := world.ctx.enemies[1]
	numbers.position = Vector2(20, 30)
	_hurt(first, 0.25)
	_hurt(second, 0.1)
	numbers.tick(0.05)
	_hurt(first, 0.5)
	assert_eq(numbers.live_count(), 2)
	var row := numbers.records[0]
	assert_eq(row.amount, 0.75)
	assert_eq(row.text, "0.75")
	assert_eq(numbers.to_global(row.origin), first.global_position)
	var before := row.position
	var reduced := Settings.reduced_motion()
	Settings.instance().reduced_motion_enabled = true
	numbers.tick(0.11)
	Settings.instance().reduced_motion_enabled = reduced
	assert_eq(row.position, before)
	_hurt(first, 0.25)
	assert_eq(numbers.live_count(), 3)
	assert_ne(numbers.records[2].position, before)


func test_pool_reuses_slots_and_toggle_clear_detach_release_readout() -> void:
	numbers.detach()
	spawner.spawn(&"weaver", 5, true)
	spawner.spawn(&"weaver", 5, true)
	var enemy := world.ctx.enemies[0]
	_hurt(enemy, 0.1)
	assert_eq(numbers.live_count(), 0)
	var initial := numbers.records.duplicate()
	numbers.watch_world(world)
	numbers.watch_world(world)
	for _i in 4:
		for target in world.ctx.enemies:
			_hurt(target, 0.1)
		numbers.tick(0.11)
	assert_eq(numbers.live_count(), WeaponLabDamageNumbers.MAX_RECORDS)
	assert_eq(numbers.records, initial)
	assert_eq(numbers.get_child_count(), 0)
	numbers.set_enabled(false)
	_hurt(enemy, 0.25)
	assert_eq(numbers.live_count(), 0)
	numbers.set_enabled(true)
	_hurt(enemy, 0.25)
	assert_eq(numbers.live_count(), 1)
	assert_eq(numbers.records[0].amount, 0.25)
	numbers.clear()
	assert_eq(numbers.live_count(), 0)
	_hurt(enemy, 0.25)
	assert_eq(numbers.live_count(), 1)
	numbers.detach()
	_hurt(enemy, 0.25)
	assert_eq(numbers.live_count(), 0)
	assert_true(enemy.health().damaged.get_connections().is_empty())
