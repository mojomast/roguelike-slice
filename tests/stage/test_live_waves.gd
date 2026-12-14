extends GutTest
## LIVE-WAVES: shipped composed directors stay populated after their
## mid-bosses through the actual boss request, and real gameplay pulls the
## next ordinary encounter close when a mid-boss dies.

const LEVELS: Array[LevelDef] = [
	preload("res://data/levels/level_1.tres"),
	preload("res://data/levels/level_2.tres"),
	preload("res://data/levels/level_3.tres"),
	preload("res://data/levels/level_4.tres"),
	preload("res://data/levels/level_5.tres"),
]
const GATEKEEPER: BossDef = preload("res://data/bosses/gatekeeper.tres")
const WARDEN: BossDef = preload("res://data/bosses/core_warden.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const CARRIER: EnemyDef = preload("res://data/enemies/carrier.tres")
const SPLITTER: EnemyDef = preload("res://data/enemies/splitter.tres")
const MINE: EnemyDef = preload("res://data/enemies/mine.tres")
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const MAX_LIVE_GAP := 4.0
const MAX_RESUME_GAP := 3.0
const MAX_PRE_WARNING_DRAIN := 0.5
const DT := 1.0 / 60.0
const SEED_COUNT := 8


func _composed_stage(level: LevelDef) -> StageDef:
	if level.track != null and not level.track.segments.is_empty():
		return level.track.compose_stage(level.stage)
	return level.stage


func _wave(at: float, enemy: EnemyDef = DART) -> WaveDef:
	var wave := WaveDef.new()
	wave.time = at
	wave.enemy = enemy
	wave.count = 1
	wave.mirrorable = false
	return wave


func _markers(stage: StageDef) -> Array[float]:
	var out: Array[float] = []
	if stage.mid_boss != null:
		out.append(stage.mid_boss_time)
	var extra_count := mini(stage.extra_mid_bosses.size(), stage.extra_mid_boss_times.size())
	for i in extra_count:
		if stage.extra_mid_bosses[i] != null:
			out.append(stage.extra_mid_boss_times[i])
	out.sort()
	return out


func _capture_director(stage: StageDef, seed: int, dynamic_rate: bool) -> Dictionary:
	var director := StageDirector.new()
	var ordinary: Array[float] = []
	var elite: Array[float] = []
	var mids: Array[float] = []
	var boss_at := [-1.0]
	director.spawn_requested.connect(
		func(_enemy: EnemyDef, _at: Vector2, _mirror: bool, _formation: int, _drop: bool) -> void:
			ordinary.append(director.time))
	director.elite_spawn_requested.connect(
		func(_enemy: EnemyDef, _at: Vector2, _mirror: bool, _formation: int, _drop: bool) -> void:
			elite.append(director.time))
	director.mid_boss_requested.connect(func(_boss: BossDef) -> void: mids.append(director.time))
	director.boss_requested.connect(func(_boss: BossDef) -> void: boss_at[0] = director.time)
	director.start(stage, SeededRng.new(seed), 1.0)
	var limit := int(ceil((stage.duration + stage.boss_warning_time + 1.0) / DT))
	for _i in limit:
		if dynamic_rate:
			var rates: Array[float] = [
				DifficultyLevel.fire_rate(DifficultyLevel.Id.STORY),
				DifficultyDirector.SPAWN_RATE_MAX * DifficultyLevel.fire_rate(DifficultyLevel.Id.HARD),
				DifficultyLevel.fire_rate(DifficultyLevel.Id.EASY),
				DifficultyDirector.SPAWN_RATE_MAX,
			]
			director.spawn_rate = rates[int(floor(director.time / 7.0)) % rates.size()]
		## Keep one enemy alive through the boundary. A live tail must begin the
		## warning on schedule instead of taking the legacy +6 s drain.
		director.tick(DT, 1)
		if boss_at[0] >= 0.0:
			break
	return {
		"ordinary": ordinary,
		"elite": elite,
		"mids": mids,
		"boss_at": boss_at[0],
	}


func _assert_live_intervals(stage: StageDef, label: String, seed: int, dynamic_rate: bool) -> void:
	var markers := _markers(stage)
	assert_false(markers.is_empty(), "%s has a mid-boss marker" % label)
	if markers.is_empty():
		return
	var capture := _capture_director(stage, seed, dynamic_rate)
	var mode := "dynamic DDA/difficulty" if dynamic_rate else "normal"
	var boss_at := float(capture.boss_at)
	assert_gte(boss_at, 0.0, "%s seed %d %s requests the actual boss" % [label, seed, mode])
	assert_lte(boss_at, stage.duration + stage.boss_warning_time + MAX_PRE_WARNING_DRAIN,
		"%s seed %d %s reaches the boss without the +6s forced drain" % [label, seed, mode])
	var mid_requests: Array = capture.mids
	assert_eq(mid_requests.size(), markers.size(),
		"%s seed %d %s requests the primary and every extra mid-boss" % [label, seed, mode])
	var starts: Array[float] = []
	for at in capture.ordinary:
		if float(at) >= markers[0]:
			starts.append(float(at))
	for at in capture.elite:
		if float(at) >= markers[0]:
			starts.append(float(at))
	starts.sort()
	assert_false(starts.is_empty(), "%s seed %d %s spawns encounters after its mid-boss" % [
		label, seed, mode])
	if starts.is_empty():
		return
	var previous := markers[0]
	for at in starts:
		assert_lte(at - previous, MAX_LIVE_GAP + DT,
			"%s seed %d %s leaves %.2fs without a spawn after %.2fs" % [
				label, seed, mode, at - previous, previous])
		previous = at
	assert_lte(boss_at - previous, MAX_LIVE_GAP + DT,
		"%s seed %d %s leaves %.2fs from last spawn %.2f to actual boss %.2f" % [
			label, seed, mode, boss_at - previous, previous, boss_at])


func test_each_level_has_live_encounters_from_mid_boss_to_end_boss() -> void:
	for level in LEVELS:
		var stage := _composed_stage(level)
		for seed in SEED_COUNT:
			_assert_live_intervals(stage, String(level.id), seed, false)
			_assert_live_intervals(stage, String(level.id), seed, true)

	var extras := StageDef.new()
	extras.id = &"live_waves_extras"
	extras.duration = 20.0
	extras.boss_warning_time = 2.5
	extras.boss = WARDEN
	extras.mid_boss = GATEKEEPER
	extras.mid_boss_time = 2.0
	extras.extra_mid_bosses = [GATEKEEPER, GATEKEEPER] as Array[BossDef]
	extras.extra_mid_boss_times = PackedFloat32Array([8.0, 14.0])
	extras.max_live_wave_gap = 3.0
	extras.waves = [_wave(3.0)] as Array[WaveDef]
	for seed in SEED_COUNT:
		_assert_live_intervals(extras, "extra mid-boss synthetic", seed, false)
		_assert_live_intervals(extras, "extra mid-boss synthetic", seed, true)


func test_dense_windows_do_not_add_fallbacks_or_formation_credit() -> void:
	var stage := StageDef.new()
	stage.id = &"dense_live_waves"
	stage.duration = 10.0
	stage.boss_warning_time = 2.5
	stage.boss = WARDEN
	stage.mid_boss = GATEKEEPER
	stage.mid_boss_time = 1.0
	stage.max_live_wave_gap = 3.0
	var waves: Array[WaveDef] = []
	for i in 17:
		waves.append(_wave(1.5 + float(i) * 0.5))
	stage.waves = waves

	var pool := StageDirector.build_live_pool(stage, SeededRng.new(4), 0.0)
	assert_false(pool.is_empty(), "the dense stage still prebuilds deterministic fallbacks")
	for entry in pool:
		assert_eq(int(entry.formation), -1, "a fallback never owns a formation id")
		assert_false(bool(entry.formation_drop), "a fallback never grants formation credit")
		assert_eq(int(entry.squad), -1, "a fallback cannot collide with authored squad ids")

	var director := StageDirector.new()
	var spawns := [0]
	var boss_requested := [false]
	director.spawn_requested.connect(
		func(_enemy: EnemyDef, _at: Vector2, _mirror: bool, _formation: int, _drop: bool) -> void:
			spawns[0] += 1)
	director.boss_requested.connect(func(_boss: BossDef) -> void: boss_requested[0] = true)
	director.start(stage, SeededRng.new(4), 0.0)
	for _i in int(ceil((stage.duration + stage.boss_warning_time + 0.5) / DT)):
		director.tick(DT, 1)
		if boss_requested[0]:
			break
	assert_true(boss_requested[0], "the dense stage reaches its boss")
	assert_eq(spawns[0], waves.size(), "fallbacks do not double-populate dense authored windows")
	assert_eq(director._live_cursor, 0, "no fallback pool entry was consumed")


func test_fallback_pool_uses_safe_diverse_candidates() -> void:
	for level in LEVELS:
		var stage := _composed_stage(level)
		var pool := StageDirector.build_live_pool(stage, SeededRng.new(12), 1.0)
		assert_false(pool.is_empty(), "%s has at least one eligible fallback" % level.id)
		var ids: Dictionary = {}
		for entry in pool:
			var enemy := entry.enemy as EnemyDef
			assert_true(StageDirector.is_live_enemy_candidate(enemy),
				"%s fallback %s is bounded and non-compound" % [level.id, enemy.id])
			assert_eq(int(entry.formation), -1, "%s fallback has no formation id" % level.id)
			assert_false(bool(entry.formation_drop), "%s fallback grants no formation credit" % level.id)
			ids[String(enemy.id)] = true
		assert_gte(ids.size(), 2, "%s rotates more than one safe enemy type" % level.id)

	var pre_mid_fallback := StageDef.new()
	pre_mid_fallback.duration = 20.0
	pre_mid_fallback.mid_boss = GATEKEEPER
	pre_mid_fallback.mid_boss_time = 10.0
	pre_mid_fallback.max_live_wave_gap = 3.0
	pre_mid_fallback.waves = [_wave(3.0), _wave(12.0, CARRIER)] as Array[WaveDef]
	var rescued_pool := StageDirector.build_live_pool(pre_mid_fallback, SeededRng.new(2), 0.0)
	assert_false(rescued_pool.is_empty(), "an eligible pre-mid squad protects a compound post-mid stage")
	for entry in rescued_pool:
		assert_eq((entry.enemy as EnemyDef).id, DART.id,
			"the safe pre-mid enemy is used instead of the carrier")

	var compound_only := StageDef.new()
	compound_only.duration = 12.0
	compound_only.boss = WARDEN
	compound_only.boss_warning_time = 0.5
	compound_only.mid_boss = GATEKEEPER
	compound_only.mid_boss_time = 2.0
	compound_only.max_live_wave_gap = 3.0
	var carrier_wave := _wave(3.0, CARRIER)
	var splitter_wave := _wave(5.0, SPLITTER)
	splitter_wave.formation = WaveDef.Formation.SNAKE
	var mine_wave := _wave(7.0, MINE)
	mine_wave.formation = WaveDef.Formation.PINCER
	compound_only.waves = [carrier_wave, splitter_wave, mine_wave] as Array[WaveDef]
	assert_true(StageDirector.build_live_pool(compound_only, SeededRng.new(3), 0.0).is_empty(),
		"an unshipped compound-only stage stays authored instead of crashing")
	var director := StageDirector.new()
	var boss_requested := [false]
	director.boss_requested.connect(func(_boss: BossDef) -> void: boss_requested[0] = true)
	director.start(compound_only, SeededRng.new(3), 0.0)
	for _i in int(ceil((compound_only.duration + compound_only.boss_warning_time + 0.5) / DT)):
		director.tick(DT, 0)
		if boss_requested[0]:
			break
	assert_true(boss_requested[0], "an empty fallback pool cannot softlock a synthetic stage")


func test_real_world_resumes_within_three_seconds_after_mid_boss() -> void:
	var stage := StageDef.new()
	stage.id = &"live_waves_world"
	stage.duration = 12.0
	stage.boss_warning_time = 0.5
	stage.boss = WARDEN
	stage.mid_boss = GATEKEEPER
	stage.mid_boss_time = 1.0
	stage.max_live_wave_gap = 3.0
	stage.waves = [_wave(2.0)] as Array[WaveDef]

	InputSetup.ensure_actions()
	var human := HumanIntent.new()
	human.auto_fire = false
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, human)
	var ordinary_spawns: Array[float] = []
	world.director.spawn_requested.connect(
		func(_enemy: EnemyDef, _at: Vector2, _mirror: bool, _formation: int, _drop: bool) -> void:
			ordinary_spawns.append(world.ctx.time))
	world.begin_sector(stage, RuleSet.new(), SeededRng.new(9), 0)

	for _i in int(2.0 / DT):
		world.step(DT)
		if world.mid_boss != null:
			break
	assert_not_null(world.mid_boss, "the real world spawns the mid-boss")
	for _i in int(5.0 / DT):
		world.step(DT)

	var defeated_at := world.ctx.time
	var spawns_before_defeat := ordinary_spawns.size()
	world._kill(world.mid_boss, world.mid_boss.global_position)
	for _i in int(MAX_RESUME_GAP / DT) + 1:
		world.step(DT)
		if ordinary_spawns.size() > spawns_before_defeat:
			break
	assert_gt(ordinary_spawns.size(), spawns_before_defeat, "ordinary waves resume after the mid-boss")
	if ordinary_spawns.size() > spawns_before_defeat:
		assert_lte(ordinary_spawns[spawns_before_defeat] - defeated_at, MAX_RESUME_GAP + DT,
			"the first ordinary wave resumes within three seconds")
