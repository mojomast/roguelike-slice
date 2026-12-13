extends GutTest

const LEVELS: Array[LevelDef] = [
	preload("res://data/levels/level_1.tres"),
	preload("res://data/levels/level_2.tres"),
	preload("res://data/levels/level_3.tres"),
	preload("res://data/levels/level_4.tres"),
	preload("res://data/levels/level_5.tres"),
]
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const FUZZ_SEED_BASE := 11
const RUN_TICKS := 1800
const CHECKPOINT_INTERVAL := 300
const MAX_LIVE_ENEMIES := 400
const MAX_LIVE_BULLETS := BulletField.PLAYER_CAPACITY + BulletField.ENEMY_CAPACITY
const DELETION_FLUSH_FRAMES := 2


class FuzzBot extends RefCounted:
	const DIRECTIONS: Array[Vector2] = [
		Vector2.ZERO,
		Vector2.UP,
		Vector2.DOWN,
		Vector2.LEFT,
		Vector2.RIGHT,
		Vector2(-1, -1),
		Vector2(-1, 1),
		Vector2(1, -1),
		Vector2(1, 1),
	]
	const FIRE_CHANCE := 0.8
	const POWER_CHANCE := 0.05

	var _rng: SeededRng


	func _init(seed_value: int) -> void:
		_rng = SeededRng.new(seed_value)


	func read(_world: WorldContext, can_activate: bool) -> PlayerIntent:
		var direction: Vector2 = DIRECTIONS[_rng.randi_range(0, DIRECTIONS.size() - 1)]
		var fire := _rng.chance(FIRE_CHANCE)
		var power := _rng.chance(POWER_CHANCE)
		return PlayerIntent.make(direction, fire, can_activate and power)


func _collect_queued_nodes(node: Node, queued: Array[String]) -> void:
	if node.is_queued_for_deletion():
		queued.append(String(node.get_path()))
	for child: Node in node.get_children():
		_collect_queued_nodes(child, queued)


func _assert_invariants(world: GameWorld, level_index: int) -> void:
	var label := "level_%d tick %d" % [level_index + 1, world.tick_count]
	var player_position := world.player.position
	assert_true(player_position.is_finite(), "%s player position is not finite: %s" % [label, player_position])
	assert_true(world.ctx.bounds.has_point(player_position),
		"%s player position %s is outside %s" % [label, player_position, world.ctx.bounds])
	assert_lt(world.ctx.enemies.size(), MAX_LIVE_ENEMIES,
		"%s live enemy count %d exceeds cap %d" % [label, world.ctx.enemies.size(), MAX_LIVE_ENEMIES])
	assert_lte(world.bullets.count(), MAX_LIVE_BULLETS,
		"%s live bullet count %d exceeds cap %d" % [label, world.bullets.count(), MAX_LIVE_BULLETS])
	var queued: Array[String] = []
	_collect_queued_nodes(world, queued)
	assert_true(queued.is_empty(), "%s world tree retains queued nodes: %s" % [label, str(queued)])


func _play(level_index: int) -> Dictionary:
	var seed_value := FUZZ_SEED_BASE + level_index
	var level: LevelDef = LEVELS[level_index]
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(seed_value)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), FuzzBot.new(seed_value))
	var outcome: Array = [null]
	world.sector_finished.connect(func(won: bool) -> void: outcome[0] = won)
	world.begin_sector(level.stage, run.rules(), run.sector_rng(), run.sector, level.track)
	for step_index in RUN_TICKS:
		world.step(GameWorld.DT)
		if outcome[0] != null:
			break
		if (step_index + 1) % CHECKPOINT_INTERVAL == 0 and step_index + 1 < RUN_TICKS:
			await wait_process_frames(DELETION_FLUSH_FRAMES)
			_assert_invariants(world, level_index)
	await wait_process_frames(DELETION_FLUSH_FRAMES)
	_assert_invariants(world, level_index)
	var player_dead: bool = world.lives <= 0 and not world.controller.alive and outcome[0] != true
	var still_running: bool = outcome[0] == null and world.running
	assert_true(player_dead or still_running,
		"level_%d ended in an invalid state: outcome=%s running=%s lives=%d alive=%s" % [
			level_index + 1, str(outcome[0]), str(world.running), world.lives, str(world.controller.alive)])
	var result := {
		"outcome": outcome[0],
		"ticks": world.tick_count,
		"kills": int(world.stats.kills),
	}
	world.free()
	return result


func test_level1_survives_random_input() -> void:
	await _play(0)


func test_level2_survives_random_input() -> void:
	await _play(1)


func test_level3_survives_random_input() -> void:
	await _play(2)


func test_level4_survives_random_input() -> void:
	await _play(3)


func test_level5_survives_random_input() -> void:
	await _play(4)


func test_fuzz_run_is_reproducible() -> void:
	var first: Dictionary = await _play(0)
	var second: Dictionary = await _play(0)
	assert_eq(first.ticks, second.ticks)
	assert_eq(first.kills, second.kills)
