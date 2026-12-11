extends GutTest


func _enemy() -> EnemyDef:
	var move := MoveDef.new()
	move.kind = MoveDef.Kind.SINE
	move.velocity = Vector2(-220.0, 0.0)
	move.amplitude = 20.0
	move.frequency = 1.0
	var enemy := EnemyDef.new()
	enemy.id = &"formation_test"
	enemy.display_name = "Formation Test"
	enemy.move = move
	return enemy


func _wave(formation: int, count: int) -> WaveDef:
	var wave := WaveDef.new()
	wave.time = 2.0
	wave.enemy = _enemy()
	wave.count = count
	wave.interval = 0.5
	wave.formation = formation
	wave.y = 0.5
	wave.spacing = 40.0
	wave.mirrorable = false
	return wave


func _stage(wave: WaveDef) -> StageDef:
	var stage := StageDef.new()
	stage.id = &"formation_test_stage"
	stage.display_name = "Formation Test Stage"
	stage.duration = 10.0
	var waves: Array[WaveDef] = []
	waves.append(wave)
	stage.waves = waves
	return stage


func _schedule_for(wave: WaveDef) -> Array[Dictionary]:
	return StageDirector.build_schedule(_stage(wave), SeededRng.new(3), 0.0)


func _has_near(values: Array, expected: float, tolerance: float = 0.01) -> bool:
	for value in values:
		if absf(float(value) - expected) <= tolerance:
			return true
	return false


func test_snake_members_trail_the_leader() -> void:
	var wave := _wave(WaveDef.Formation.SNAKE, 4)
	wave.interval = 0.5
	wave.snake_amplitude = 90.0
	wave.snake_period = 3.0
	var schedule := _schedule_for(wave)
	assert_eq(schedule.size(), 4)
	var leader_pos: Vector2 = schedule[0]["pos"]
	var leader_time := float(schedule[0]["time"])
	var shared_enemy: EnemyDef = schedule[0]["enemy"]
	assert_not_null(shared_enemy)
	for i in range(1, schedule.size()):
		var pos: Vector2 = schedule[i]["pos"]
		assert_eq(pos, leader_pos, "every snake member enters at the leader's spawn point")
		assert_almost_eq(float(schedule[i]["time"]) - leader_time, float(i) * wave.interval, 0.001)
		assert_true(schedule[i]["enemy"] == shared_enemy, "members share one sinusoidal movement recipe")
	assert_eq(shared_enemy.move.kind, MoveDef.Kind.SINE)
	assert_almost_eq(shared_enemy.move.amplitude, wave.snake_amplitude, 0.001)
	assert_almost_eq(shared_enemy.move.frequency, 1.0 / wave.snake_period, 0.001)
	assert_almost_eq(wave.enemy.move.amplitude, 20.0, 0.001, "the source enemy definition is not mutated")


func test_v_formation_is_symmetric() -> void:
	var wave := _wave(WaveDef.Formation.V, 5)
	wave.spacing = 40.0
	var schedule := _schedule_for(wave)
	assert_eq(schedule.size(), 5)
	var center_y := 360.0
	var positions: Array[Vector2] = []
	var sum_y := 0.0
	for s in schedule:
		var pos: Vector2 = s["pos"]
		positions.append(pos)
		sum_y += pos.y
		assert_almost_eq(pos.x - StageDirector.RIGHT_SPAWN_X, absf(pos.y - center_y) * 0.8, 0.01)
	assert_almost_eq(sum_y / float(positions.size()), center_y, 0.001)
	for wing in positions:
		var mirrored := Vector2(wing.x, center_y * 2.0 - wing.y)
		var found := false
		for other in positions:
			if other.distance_to(mirrored) <= 0.01:
				found = true
		assert_true(found, "every wing member has a mirrored partner")


func test_pincer_spawns_half_from_left() -> void:
	var wave := _wave(WaveDef.Formation.PINCER, 5)
	wave.time = 1.5
	wave.interval = 0.3
	var schedule := _schedule_for(wave)
	assert_eq(schedule.size(), 5)
	var left: Array[Dictionary] = []
	var right: Array[Dictionary] = []
	var telegraph_entries := 0
	for s in schedule:
		var pos: Vector2 = s["pos"]
		var enemy: EnemyDef = s["enemy"]
		if bool(s.get("telegraph", false)):
			telegraph_entries += 1
		if pos.x < 0.0:
			left.append(s)
			assert_gt(enemy.move.velocity.x, 0.0, "rear members move right into the playfield")
			assert_false(enemy.flip, "rear members face their direction of travel")
		else:
			right.append(s)
			assert_lt(enemy.move.velocity.x, 0.0, "front members keep the usual right-to-left movement")
	assert_eq(left.size(), 2, "floor(5 / 2) members come from behind")
	assert_eq(right.size(), 3)
	assert_eq(telegraph_entries, 1, "one warning arrow is scheduled per pincer wave")

	var director := StageDirector.new()
	watch_signals(EventBus)
	director.start(_stage(wave), SeededRng.new(3), 0.0)
	for i in 180:
		director.tick(1.0 / 60.0, 0)
	assert_signal_emit_count(EventBus, "vfx_requested", 1)


func test_existing_formations_unchanged() -> void:
	assert_eq(WaveDef.Formation.LINE, 0)
	assert_eq(WaveDef.Formation.COLUMN, 1)
	assert_eq(WaveDef.Formation.V, 2)
	assert_eq(WaveDef.Formation.STAGGER, 3)
	assert_eq(WaveDef.Formation.SNAKE, 4)
	assert_eq(WaveDef.Formation.PINCER, 5)

	var line_wave := _wave(WaveDef.Formation.LINE, 3)
	line_wave.interval = 0.4
	var line := _schedule_for(line_wave)
	assert_eq(line.size(), 3)
	var line_pos: Vector2 = line[0]["pos"]
	for i in range(1, line.size()):
		var line_member_pos: Vector2 = line[i]["pos"]
		assert_eq(line_member_pos, line_pos)
		assert_almost_eq(float(line[i]["time"]) - float(line[0]["time"]), float(i) * line_wave.interval, 0.001)

	var column_wave := _wave(WaveDef.Formation.COLUMN, 3)
	column_wave.spacing = 30.0
	var column := _schedule_for(column_wave)
	assert_eq(column.size(), 3)
	var offsets := []
	for s in column:
		var column_pos: Vector2 = s["pos"]
		offsets.append(column_pos.y - 360.0)
		assert_almost_eq(column_pos.x, StageDirector.RIGHT_SPAWN_X, 0.001)
		assert_almost_eq(float(s["time"]), float(column[0]["time"]), 0.001)
	assert_true(_has_near(offsets, -30.0))
	assert_true(_has_near(offsets, 0.0))
	assert_true(_has_near(offsets, 30.0))

	var stagger_wave := _wave(WaveDef.Formation.STAGGER, 3)
	stagger_wave.interval = 0.4
	stagger_wave.spacing = 30.0
	var stagger := _schedule_for(stagger_wave)
	assert_eq(stagger.size(), 3)
	var expected_offsets := [30.0, -30.0, 30.0]
	for i in stagger.size():
		var stagger_pos: Vector2 = stagger[i]["pos"]
		assert_almost_eq(stagger_pos.y - 360.0, float(expected_offsets[i]), 0.001)
		assert_almost_eq(float(stagger[i]["time"]) - float(stagger[0]["time"]), float(i) * stagger_wave.interval, 0.001)
