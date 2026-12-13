extends GutTest
## SIM-2 contract: each real level produces the same compact simulation
## fingerprint when a fresh world and run state replay the same seed.

const LEVELS: Array[LevelDef] = [
	preload("res://data/levels/level_1.tres"),
	preload("res://data/levels/level_2.tres"),
	preload("res://data/levels/level_3.tres"),
	preload("res://data/levels/level_4.tres"),
	preload("res://data/levels/level_5.tres"),
]
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
## Match the per-level autopilot safety budgets: 280, 200, 180, 300 and 280 s.
const MAX_TICKS: Array[int] = [60 * 280, 60 * 200, 60 * 180, 60 * 300, 60 * 280]
const BASE_SEED := 3
const OTHER_SEED := 4
const INITIAL_SPAWN_HASH := 5381
## For suite speed, every run stops at the first boss defeat or 120 s of game
## time, whichever comes first; the per-level cap above remains a final guard.
const TIME_LIMIT_TICKS := 60 * 120


func _play(level: LevelDef, max_ticks: int, run_seed: int) -> Dictionary:
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(run_seed)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())

	var bosses: Array[String] = []
	var spawn_hash: Array[int] = [INITIAL_SPAWN_HASH]
	var boss_defeated: Array[bool] = [false]
	var sector_done: Array[bool] = [false]
	var on_boss_spawn := func(name: String) -> void: bosses.append(name)
	var on_boss_defeat := func(_name: String, _at: Vector2) -> void: boss_defeated[0] = true
	var on_enemy_spawn := func(enemy: EnemyDef, _at: Vector2, _mirror: bool,
			_formation_id: int, _formation_drop: bool) -> void:
		spawn_hash[0] = ("%d:%d:%s" % [spawn_hash[0], world.tick_count, String(enemy.id)]).hash()
	EventBus.boss_spawned.connect(on_boss_spawn)
	EventBus.boss_defeated.connect(on_boss_defeat)
	world.director.spawn_requested.connect(on_enemy_spawn)
	world.director.elite_spawn_requested.connect(on_enemy_spawn)
	world.sector_finished.connect(func(_won: bool) -> void: sector_done[0] = true)

	world.begin_sector(level.stage, run.rules(), run.sector_rng(), run.sector, level.track)
	for i in mini(max_ticks, TIME_LIMIT_TICKS):
		world.step(GameWorld.DT)
		if boss_defeated[0] or sector_done[0]:
			break

	EventBus.boss_spawned.disconnect(on_boss_spawn)
	EventBus.boss_defeated.disconnect(on_boss_defeat)
	world.director.spawn_requested.disconnect(on_enemy_spawn)
	world.director.elite_spawn_requested.disconnect(on_enemy_spawn)
	var fingerprint := {
		"ticks": world.tick_count,
		"kills": int(world.stats.kills),
		"score": world.score.score,
		"lives": world.lives,
		"bosses": bosses,
		"spawn_hash": spawn_hash[0],
	}
	world.free()
	return fingerprint


func _assert_deterministic(level_index: int) -> void:
	var first := _play(LEVELS[level_index], MAX_TICKS[level_index], BASE_SEED)
	var second := _play(LEVELS[level_index], MAX_TICKS[level_index], BASE_SEED)
	assert_eq(first, second, "level_%d fingerprints differ:\n%s\n%s" % [
		level_index + 1, str(first), str(second)])


func test_level1_is_deterministic() -> void:
	_assert_deterministic(0)


func test_level2_is_deterministic() -> void:
	_assert_deterministic(1)


func test_level3_is_deterministic() -> void:
	_assert_deterministic(2)


func test_level4_is_deterministic() -> void:
	_assert_deterministic(3)


func test_level5_is_deterministic() -> void:
	_assert_deterministic(4)


func test_different_seeds_diverge() -> void:
	var first := _play(LEVELS[0], MAX_TICKS[0], BASE_SEED)
	var second := _play(LEVELS[0], MAX_TICKS[0], OTHER_SEED)
	assert_ne(first, second, "seeds 3 and 4 produced the same level_1 fingerprint")
