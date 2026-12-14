extends GutTest

const LEVEL: LevelDef = preload("res://data/levels/level_2.tres")
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const SEED_COUNT := 8
const MIN_BOSS_DEFEATS := 6
const REQUIRED_BOSS_WIN_SEEDS: Array[int] = [0, 7]
const BOSS := "Dreadnought"
const MAX_TICKS := 60 * 240

var _runs: Dictionary = {}


func _run(seed: int) -> Dictionary:
	if _runs.has(seed):
		return _runs[seed]
	var out := _play(seed)
	_runs[seed] = out
	return out


func _play(seed: int) -> Dictionary:
	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(seed)
	world.setup_run(LAYOUT, run.rules(), run.start_lives(), Autopilot.new())

	var spawned: Array[String] = []
	var defeated: Array[String] = []
	var outcome: Array = [null]
	var boss_spawn_tick: Array[int] = [0]
	var part_ticks: Dictionary = {}
	var on_spawn := func(name: String) -> void:
		spawned.append(name)
		if name == BOSS:
			boss_spawn_tick[0] = world.tick_count
	var on_defeat := func(name: String, _at: Vector2) -> void: defeated.append(name)
	EventBus.boss_spawned.connect(on_spawn)
	EventBus.boss_defeated.connect(on_defeat)
	world.sector_finished.connect(func(won: bool) -> void: outcome[0] = won)

	world.begin_sector(LEVEL.stage, run.rules(), run.sector_rng(), run.sector, LEVEL.track)
	for i in MAX_TICKS:
		world.step(GameWorld.DT)
		if is_instance_valid(world.boss):
			for child in world.boss.get_children():
				var part := child as BossPart
				if part != null and part.dead and not part_ticks.has(part.entity_id):
					part_ticks[String(part.entity_id)] = world.tick_count
		if outcome[0] != null:
			break

	EventBus.boss_spawned.disconnect(on_spawn)
	EventBus.boss_defeated.disconnect(on_defeat)
	var result := {
		"seed": seed,
		"outcome": outcome[0],
		"lives": world.lives,
		"deaths": int(world.stats.deaths),
		"kills": int(world.stats.kills),
		"ticks": world.tick_count,
		"spawned": spawned,
		"defeated": defeated,
		"boss_spawn_tick": boss_spawn_tick[0],
		"part_ticks": part_ticks,
		"boss": _boss_snapshot(world.boss),
	}
	world.free()
	return result


func _boss_snapshot(boss: Entity) -> Dictionary:
	if not is_instance_valid(boss) or boss.health() == null:
		return {}
	var parts: Dictionary = {}
	for child in boss.get_children():
		var part := child as BossPart
		if part != null and part.health() != null:
			parts[String(part.entity_id)] = part.health().hp
	return {"hp": boss.health().hp, "parts": parts}


func _describe(result: Dictionary) -> String:
	return "outcome=%s lives=%d deaths=%d kills=%d ticks=%d spawned=%s defeated=%s boss_tick=%d part_ticks=%s boss=%s" % [
		str(result.outcome), int(result.lives), int(result.deaths), int(result.kills),
		int(result.ticks), str(result.spawned), str(result.defeated), int(result.boss_spawn_tick),
		str(result.part_ticks), str(result.boss)]


func test_level2_dreadnought_defeated_on_seeds_0_to_7() -> void:
	var failures: Array[String] = []
	var wins := 0
	for seed in range(SEED_COUNT):
		var result := _run(seed)
		var defeated: Array = result.defeated
		if defeated.has(BOSS):
			wins += 1
		else:
			failures.append("seed %d: %s" % [seed, _describe(result)])
	assert_gte(wins, MIN_BOSS_DEFEATS,
		"at least 6 of 8 seeds defeat Dreadnought; failing seeds:\n%s" % "\n".join(failures))
	for seed in REQUIRED_BOSS_WIN_SEEDS:
		var result := _run(seed)
		var defeated: Array = result.defeated
		assert_true(defeated.has(BOSS),
			"required seed %d defeats Dreadnought: %s" % [seed, _describe(result)])
