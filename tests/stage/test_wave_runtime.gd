extends GutTest
## WIRE-ENEMY: formation slots, spawn safety and the intensity curve in the
## wave clock. Schedule geometry stays on the authored shapes; empty hot
## stretches move up, breathers do not.


const LAYOUT := preload("res://data/power_bar/classic.tres")
const DART: EnemyDef = preload("res://data/enemies/dart.tres")
const DT := 1.0 / 60.0


func test_column_offset_is_a_centered_slot_line() -> void:
	for n in [1, 3, 5]:
		for k in n:
			var got := FormationLayout.column_offset(k, n, 30.0)
			var legacy := (float(k) - float(n - 1) * 0.5) * 30.0
			assert_almost_eq(got, legacy, 0.001, "column %d/%d" % [k, n])


func test_odd_vee_uses_slot_wings() -> void:
	var spacing := 40.0
	var depth := StageDirector.V_DEPTH_RATIO
	for k in 5:
		var got := FormationLayout.vee_offset(k, 5, spacing, depth)
		var legacy := Vector2(
			absf(float(k) - 2.0) * spacing * depth,
			(float(k) - 2.0) * spacing)
		assert_almost_eq(got.x, legacy.x, 0.001, "vee x %d" % k)
		assert_almost_eq(got.y, legacy.y, 0.001, "vee y %d" % k)


func test_stream_slots_share_the_leader() -> void:
	var origin := FormationLayout.line_delta(0, 4, 0.0)
	for i in 4:
		assert_eq(FormationLayout.line_delta(i, 4, 0.0), origin)


func test_filler_wing_steps_off_the_leader() -> void:
	var points := FormationLayout.wing(Vector2(400, 300), 2, 56.0, 1.0)
	assert_eq(points.size(), 2)
	assert_eq(points[0], Vector2(400, 300))
	assert_gt(points[1].distance_to(points[0]), 50.0)


func test_offscreen_entrance_is_not_relocated() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var arena := Rect2(0, 0, 1280, 720)
	var at := Vector2(1340, 360)
	assert_eq(SpawnGuard.place(at, arena, Vector2(170, 360), Vector2.ZERO, rng), at)


func test_spawn_on_the_player_is_moved() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var arena := Rect2(0, 0, 1280, 720)
	var player := Vector2(170, 360)
	var moved := SpawnGuard.place(player, arena, player, Vector2.ZERO, rng)
	assert_gte(moved.distance_to(player), SpawnSafety.MIN_DIST)
	assert_true(arena.has_point(moved))


func test_hot_gaps_catch_up_and_breathers_do_not() -> void:
	var pacing := SectorPacing.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	pacing.begin(40.0, 0.2, rng)
	var hot := -1.0
	var cold := -1.0
	for step in 400:
		var t := float(step) * 0.1
		if pacing.is_hot(t) and hot < 0.0:
			hot = t
		elif not pacing.is_hot(t) and cold < 0.0:
			cold = t
	assert_gte(hot, 0.0, "a sector opens into a build or a peak")
	assert_gte(cold, 0.0, "a breather or the boss lead stays cold")
	assert_gt(pacing.catch_up(hot, hot, hot + 8.0, 0), 0.0)
	assert_almost_eq(pacing.catch_up(hot, hot, hot + 2.0, 0), 0.0, 0.0001,
		"a two second beat is not dead air")
	assert_almost_eq(pacing.catch_up(cold, cold, cold + 8.0, 0), 0.0, 0.0001)
	assert_almost_eq(pacing.catch_up(hot, hot, hot + 8.0, 2), 0.0, 0.0001,
		"a live field keeps the authored gap")
	assert_true(pacing.wants_filler(hot, hot, hot + 8.0, 0))
	assert_false(pacing.wants_filler(hot, hot, hot + 8.0, 0), "one filler wing per gap")


func test_empty_hot_clock_leads_the_wall_without_skipping_the_wave() -> void:
	var wave := WaveDef.new()
	wave.time = 10.0
	wave.enemy = DART
	wave.count = 3
	wave.interval = 0.4
	wave.mirrorable = false
	var stage := StageDef.new()
	stage.id = &"pace_test"
	stage.duration = 30.0
	var waves: Array[WaveDef] = [wave]
	stage.waves = waves
	var director := StageDirector.new()
	var spawned := [0]
	director.spawn_requested.connect(func(_e: EnemyDef, _at: Vector2, _m: bool, _f: int, _d: bool) -> void:
		spawned[0] += 1)
	director.start(stage, SeededRng.new(1), 0.0)
	for _i in 60:
		director.tick(DT, 0)
	assert_eq(spawned[0], 0, "a wave at 10s is not dumped on the first second")
	assert_gt(director.spawn_clock(), 1.0 + SectorPacing.HOLD_S,
		"an empty build runs the spawn clock ahead of the wall")


func test_a_pulled_squad_does_not_shift_the_next_wave() -> void:
	var early := WaveDef.new()
	early.time = 10.0
	early.enemy = DART
	early.count = 1
	early.interval = 0.4
	early.mirrorable = false
	var late := WaveDef.new()
	late.time = 11.5
	late.enemy = DART
	late.count = 1
	late.interval = 0.4
	late.mirrorable = false
	var stage := StageDef.new()
	stage.id = &"pace_repay"
	stage.duration = 30.0
	stage.waves = [early, late] as Array[WaveDef]
	var director := StageDirector.new()
	var spawned_at: Array[float] = []
	director.spawn_requested.connect(func(_e: EnemyDef, _at: Vector2, _m: bool, _f: int, _d: bool) -> void:
		spawned_at.append(director.time))
	director.start(stage, SeededRng.new(1), 0.0)
	var first_due := float(director._schedule[0].time)
	var second_due := float(director._schedule[1].time)
	for _i in 900:
		director.tick(DT, 0)
		if spawned_at.size() >= 2:
			break
	assert_eq(spawned_at.size(), 2, "both squads spawn")
	assert_lt(spawned_at[0], first_due, "the long empty stretch pulls the first squad")
	assert_gte(spawned_at[1], second_due - DT, "the following squad stays on its authored time")


func test_world_moves_a_spawn_off_the_player() -> void:
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	world.setup_run(LAYOUT, RuleSet.new(), 3, Autopilot.new())
	world._spawn_enemy(DART, world.player.position, false, -1, false, false)
	var on_top: Entity = world.ctx.enemies[world.ctx.enemies.size() - 1]
	assert_gte(on_top.position.distance_to(world.player.position), SpawnSafety.MIN_DIST)
	var entrance := Vector2(1340, 220)
	world._spawn_enemy(DART, entrance, false, -1, false, false)
	var edge: Entity = world.ctx.enemies[world.ctx.enemies.size() - 1]
	assert_eq(edge.position, entrance)
