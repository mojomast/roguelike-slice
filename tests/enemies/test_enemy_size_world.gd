extends GutTest
## LIVE-ENEMIES: sized enemies inside a real GameWorld.

const STAGE := preload("res://data/stages/stage_1.tres")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const HORNET := preload("res://data/enemies/hornet.tres")

var world: GameWorld
var scrap_log: Array = []


func before_each() -> void:
	scrap_log.clear()
	world = GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(1)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), null)
	world.begin_sector(STAGE, run.rules(), run.sector_rng(), 0)
	world.scrap_handler = func(n: int, reason: String) -> void: scrap_log.append([n, reason])


func after_each() -> void:
	world.free()
	world = null


func _spawn_sized(tier_id: StringName, scale: float, at: Vector2) -> Entity:
	var t := EnemySizeTable.default().tier(tier_id)
	var e := EnemyFactory.build(HORNET, at, false, false, EnemySizePick.new(t, scale, at.y))
	world._add_entity(e)
	return e


func test_opening_spawns_are_plain() -> void:
	for i in 40:
		world._spawn_enemy(HORNET, Vector2(1300, 100.0 + float(i) * 12.0), false, -1, false)
	for e in world.ctx.enemies:
		assert_null(EnemyFactory.size_tier(e), "no sizes in the opening seconds")


func test_after_warmup_a_brute_reaches_the_field() -> void:
	world.ctx.time = 40.0
	var sized := 0
	for i in 60:
		world.ctx.time += 6.0
		world._spawn_enemy(HORNET, Vector2(1300, 120.0 + float(i % 10) * 50.0), false, -1, false)
		world.ctx.enemies.back().position.x = -500.0
	for e in world.ctx.enemies:
		if EnemyFactory.size_tier(e) != null:
			sized += 1
	assert_gt(sized, 0, "rank zero still gets brutes after the warmup")


func test_killing_a_giant_pays_scrap_points_and_scaled_gore() -> void:
	var giant := _spawn_sized(&"giant", 2.2, Vector2(700, 300))
	var t := EnemySizeTable.default().tier(&"giant")
	var before_points := world.score.score
	watch_signals(EventBus)
	world._kill(giant, giant.global_position)
	assert_eq(scrap_log.size(), 1)
	assert_eq(scrap_log[0], [t.scrap, "size"])
	assert_gt(world.score.score, before_points)
	assert_signal_emitted(EventBus, "enemy_destroyed")
	assert_eq(EnemySizeFx.death_scale, 1.0, "the gore mailbox is cleared after the death")


func test_death_scale_is_visible_to_listeners_during_the_signal() -> void:
	var seen: Array[float] = []
	var cb := func(_id: StringName, _p: Vector2, _pts: int) -> void: seen.append(EnemySizeFx.death_scale)
	EventBus.enemy_destroyed.connect(cb)
	var giant := _spawn_sized(&"giant", 2.2, Vector2(700, 300))
	world._kill(giant, giant.global_position)
	var plain := EnemyFactory.build(HORNET, Vector2(700, 200))
	world._add_entity(plain)
	world._kill(plain, plain.global_position)
	EventBus.enemy_destroyed.disconnect(cb)
	assert_eq(seen.size(), 2)
	assert_gt(seen[0], 2.0, "a giant's gore scales up")
	assert_eq(seen[1], 1.0, "plain enemies are unchanged")


func test_plain_kill_pays_no_size_scrap() -> void:
	var plain := EnemyFactory.build(HORNET, Vector2(700, 200))
	world._add_entity(plain)
	world._kill(plain, plain.global_position)
	assert_eq(scrap_log.size(), 0)


func test_devour_removes_prey_without_a_kill() -> void:
	var giant := _spawn_sized(&"giant", 2.2, Vector2(600, 300))
	var prey := EnemyFactory.build(HORNET, Vector2(620, 300))
	world._add_entity(prey)
	var kills := int(world.stats.kills)
	var score := world.score.score
	for i in 120:
		world.step(GameWorld.DT)
	assert_true(prey.dead or not is_instance_valid(prey) or not world.ctx.enemies.has(prey))
	assert_eq(int(world.stats.kills), kills, "eating is not a kill")
	assert_eq(world.score.score, score, "and pays nothing")
	assert_eq((giant.get_component(EnemySize) as EnemySize).meals, 1)


func test_a_big_sprite_is_not_culled_while_still_visible() -> void:
	var giant := _spawn_sized(&"giant", 2.5, Vector2(-150, 300))
	giant.set_meta(EnemyFactory.CULL_PAD_META, 70.0)
	world._cull()
	assert_true(world.ctx.enemies.has(giant), "the padded cull keeps its trailing edge on screen")
	giant.position.x = -300.0
	world._cull()
	assert_false(world.ctx.enemies.has(giant))


func test_two_worlds_with_the_same_seed_pick_the_same_sizes() -> void:
	var a := _roll_log(7)
	var b := _roll_log(7)
	assert_eq(a, b)


func _roll_log(seed_value: int) -> Array:
	var w := GameWorld.new()
	add_child(w)
	w.set_physics_process(false)
	var run := RunState.new(seed_value)
	w.setup_run(LAYOUT, run.rules(), run.start_lives(), null)
	w.begin_sector(STAGE, run.rules(), run.sector_rng(), 0)
	var out: Array = []
	for i in 80:
		w.ctx.time = 12.0 + float(i) * 4.0
		var p := w.size_roller.pick(HORNET, Vector2(1300, 100.0 + float(i % 9) * 60.0), false, w.ctx)
		out.append("%s:%.3f" % [p.tier.id, p.scale] if p != null else "-")
	w.free()
	return out
