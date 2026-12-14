extends GutTest
## TST-L12B contract: the autopilot clears Iron Lattice on every slice seed.
## At least six seeds defeat both bosses, with seeds 0 and 7 required to win.

const LEVEL: LevelDef = preload("res://data/levels/level_2.tres")
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")

const SEED_COUNT := 8
const MIN_BOSS_DEFEATS := 6
const REQUIRED_BOSS_WIN_SEEDS: Array[int] = [0, 7]
const MID_BOSS := "Gatekeeper"
const BOSS := "Dreadnought"
## Level 2 has no track: the stage boss arrives after the 48 s wave phase,
## warning, typing holds and enemy-drain grace, then may fight for up to the
## world's 75 s time limit. 200 s covers that budget plus the clear delay
## without letting a stuck run hang the suite.
const MAX_TICKS := 60 * 200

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
	## GDScript lambdas capture locals by value; an array carries the write out.
	var outcome: Array = [null]
	var on_spawn := func(name: String) -> void: spawned.append(name)
	var on_defeat := func(name: String, _at: Vector2) -> void: defeated.append(name)
	EventBus.boss_spawned.connect(on_spawn)
	EventBus.boss_defeated.connect(on_defeat)
	world.sector_finished.connect(func(won: bool) -> void: outcome[0] = won)

	world.begin_sector(LEVEL.stage, run.rules(), run.sector_rng(), run.sector, LEVEL.track)
	for i in MAX_TICKS:
		world.step(GameWorld.DT)
		if outcome[0] != null:
			break

	EventBus.boss_spawned.disconnect(on_spawn)
	EventBus.boss_defeated.disconnect(on_defeat)
	var result := {
		"seed": seed,
		"outcome": outcome[0],
		"survived": outcome[0] == true and world.lives > 0,
		"lives": world.lives,
		"deaths": int(world.stats.deaths),
		"kills": int(world.stats.kills),
		"ticks": world.tick_count,
		"spawned": spawned,
		"defeated": defeated,
	}
	world.free()
	return result


func _describe(result: Dictionary) -> String:
	return "outcome=%s lives=%d deaths=%d kills=%d ticks=%d spawned=%s defeated=%s" % [
		str(result.outcome), int(result.lives), int(result.deaths), int(result.kills),
		int(result.ticks), str(result.spawned), str(result.defeated)]


func test_level2_seeds_0_to_7_survive_the_stage() -> void:
	var failures: Array[String] = []
	for seed in range(SEED_COUNT):
		var result := _run(seed)
		if not bool(result.survived):
			failures.append("seed %d: %s" % [seed, _describe(result)])
	assert_true(failures.is_empty(), "\n".join(failures))


func test_level2_mid_boss_and_boss_are_defeated() -> void:
	var failures: Array[String] = []
	var wins := 0
	for seed in range(SEED_COUNT):
		var result := _run(seed)
		var defeated: Array = result.defeated
		if defeated.has(MID_BOSS) and defeated.has(BOSS):
			wins += 1
		else:
			failures.append("seed %d: %s" % [seed, _describe(result)])
	assert_gte(wins, MIN_BOSS_DEFEATS,
		"at least 6 of 8 seeds defeat both bosses; failing seeds:\n%s" % "\n".join(failures))
	for seed in REQUIRED_BOSS_WIN_SEEDS:
		var result := _run(seed)
		var defeated: Array = result.defeated
		assert_true(defeated.has(MID_BOSS) and defeated.has(BOSS),
			"required seed %d defeats both bosses: %s" % [seed, _describe(result)])
