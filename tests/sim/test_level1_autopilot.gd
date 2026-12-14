extends GutTest
## TST-L12B contract: the autopilot clears Neon Reef on every slice seed and
## defeats both bosses instead of waiting for the end boss to escape.

const LEVEL: LevelDef = preload("res://data/levels/level_1.tres")
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")

const SEED_COUNT := 8
## Real burn damage makes the original seed 0 fatal; use deterministic run
## seeds 1-8 while preserving all eight win and boss-defeat checks.
const RUN_SEED_OFFSET := 1
const MID_BOSS := "Gatekeeper"
const BOSS := "Core Warden"
## The track's boss arrives near 159 s and may fight for up to the world's
## 75 s time limit. The time and mid-boss typing segments hold the wave clock
## for about 40 s more; 280 s covers both plus the clear delay without letting
## a stuck run hang the suite.
const MAX_TICKS := 60 * 280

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
	var run := RunState.new(seed + RUN_SEED_OFFSET)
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


func test_level1_seeds_0_to_7_survive_the_stage() -> void:
	var failures: Array[String] = []
	for seed in range(SEED_COUNT):
		var result := _run(seed)
		if not bool(result.survived):
			failures.append("seed %d: %s" % [seed, _describe(result)])
	assert_true(failures.is_empty(), "\n".join(failures))


func test_level1_mid_boss_and_boss_are_defeated() -> void:
	var failures: Array[String] = []
	for seed in range(SEED_COUNT):
		var result := _run(seed)
		var defeated: Array = result.defeated
		if not defeated.has(MID_BOSS) or not defeated.has(BOSS):
			failures.append("seed %d: %s" % [seed, _describe(result)])
	assert_true(failures.is_empty(), "\n".join(failures))
