extends GutTest
## STG-AUDIT: the raw wave arrays may be authored out of order, but the
## director's runtime schedule must be sorted. Level 3's track extends the
## stage far enough for waves written after the source stage's duration.

const STAGE_2: StageDef = preload("res://data/stages/stage_2.tres")
const STAGE_3: StageDef = preload("res://data/stages/stage_3.tres")
const STAGE_4: StageDef = preload("res://data/stages/stage_4.tres")
const STAGE_5: StageDef = preload("res://data/stages/stage_5.tres")
const LEVEL_3: LevelDef = preload("res://data/levels/level_3.tres")
const POWER_LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const SCHEDULE_SEED := 0
const SCHEDULE_RANK := 0.0
const LEVEL_3_SEED := 0
## The first late wave is near 55 director-seconds. Level 3's opening typing
## segment freezes the director clock, so the wall-clock simulation needs a
## wider window than the nominal wave time.
const MAX_LATE_WAVE_TICKS := 60 * 90


func _stages() -> Array[StageDef]:
	var stages: Array[StageDef] = []
	stages.append(STAGE_2)
	stages.append(STAGE_3)
	stages.append(STAGE_4)
	stages.append(STAGE_5)
	return stages


func _late_only_enemy_ids(stage: StageDef) -> PackedStringArray:
	var early: Dictionary = {}
	var late: Dictionary = {}
	for wave in stage.waves:
		if wave.enemy == null:
			continue
		if wave.time > stage.duration:
			late[String(wave.enemy.id)] = true
		else:
			early[String(wave.enemy.id)] = true
	var out := PackedStringArray()
	for id in late.keys():
		if not early.has(id):
			out.append(String(id))
	return out


func test_stages_2_to_5_build_schedule_is_time_ordered() -> void:
	for stage in _stages():
		var schedule := StageDirector.build_schedule(stage, SeededRng.new(SCHEDULE_SEED), SCHEDULE_RANK)
		var expected_count := 0
		for wave in stage.waves:
			expected_count += wave.count
		assert_eq(schedule.size(), expected_count,
			"%s schedules one entry per authored wave member" % stage.id)
		var previous := -1.0
		for entry in schedule:
			var spawn_time := float(entry.time)
			assert_gte(spawn_time, previous,
				"%s schedule time %.3f follows %.3f" % [stage.id, spawn_time, previous])
			previous = spawn_time


func test_stage3_late_waves_are_reachable() -> void:
	var late_only := _late_only_enemy_ids(LEVEL_3.stage)
	assert_false(late_only.is_empty(), "level 3 has enemy types unique to waves after %.1f s" % LEVEL_3.stage.duration)

	var world := GameWorld.new()
	add_child(world)
	world.set_physics_process(false)
	var run := RunState.new(LEVEL_3_SEED)
	world.setup_run(POWER_LAYOUT, run.rules(), run.start_lives(), Autopilot.new())

	var late_spawns: Array[Dictionary] = []
	var outcome: Array = [null]
	var on_spawn := func(enemy: EnemyDef, _at: Vector2, _mirror: bool, _formation_id: int, _formation_drop: bool) -> void:
		if late_only.has(String(enemy.id)):
			late_spawns.append({"id": String(enemy.id), "time": world.director.time})
	world.director.spawn_requested.connect(on_spawn)
	world.director.elite_spawn_requested.connect(on_spawn)
	world.sector_finished.connect(func(won: bool) -> void: outcome[0] = won)

	world.begin_sector(LEVEL_3.stage, run.rules(), run.sector_rng(), run.sector, LEVEL_3.track)
	for i in MAX_LATE_WAVE_TICKS:
		world.step(GameWorld.DT)
		if not late_spawns.is_empty() or outcome[0] != null:
			break

	world.director.spawn_requested.disconnect(on_spawn)
	world.director.elite_spawn_requested.disconnect(on_spawn)
	var stage_duration := world.stage.duration
	var sim_time := world.ctx.time
	world.free()

	assert_false(late_spawns.is_empty(),
		"no late-only wave enemy spawned before the sector ended (outcome=%s, sim_time=%.2f, composed duration=%.2f)" % [
			str(outcome[0]), sim_time, stage_duration])
	if late_spawns.is_empty():
		return
	assert_gt(float(late_spawns[0].time), LEVEL_3.stage.duration,
		"the first late-only spawn (%s) happens after the source stage duration" % late_spawns[0])
