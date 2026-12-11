extends GutTest


func _blocked_by(cells: Array) -> Callable:
	return func(c: Vector2i) -> bool:
		return cells.has(c) or c.x < 0 or c.y < 0 or c.x > 20 or c.y > 20


func test_chaser_steps_toward_head() -> void:
	var e := Enemy.new(Enemy.Kind.CHASER, Vector2i(5, 5), Vector2i.UP)
	assert_eq(EnemyAI.choose_dir(e, Vector2i(10, 5), _blocked_by([])), Vector2i.RIGHT)
	assert_eq(EnemyAI.choose_dir(e, Vector2i(5, 1), _blocked_by([])), Vector2i.UP)


func test_chaser_routes_around_block() -> void:
	var e := Enemy.new(Enemy.Kind.CHASER, Vector2i(5, 5), Vector2i.RIGHT)
	var d := EnemyAI.choose_dir(e, Vector2i(10, 5), _blocked_by([Vector2i(6, 5)]))
	assert_true(d == Vector2i.UP or d == Vector2i.DOWN)


func test_chaser_waits_when_boxed_in() -> void:
	var e := Enemy.new(Enemy.Kind.CHASER, Vector2i(5, 5))
	var walls := [Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6)]
	assert_eq(EnemyAI.choose_dir(e, Vector2i(10, 5), _blocked_by(walls)), Vector2i.ZERO)


func test_patroller_goes_straight_then_reverses() -> void:
	var e := Enemy.new(Enemy.Kind.PATROLLER, Vector2i(5, 5), Vector2i.RIGHT)
	assert_eq(EnemyAI.choose_dir(e, Vector2i.ZERO, _blocked_by([])), Vector2i.RIGHT)
	assert_eq(EnemyAI.choose_dir(e, Vector2i.ZERO, _blocked_by([Vector2i(6, 5)])), Vector2i.LEFT)


func test_move_interval_gates_actions() -> void:
	var e := Enemy.new(Enemy.Kind.CHASER, Vector2i.ZERO, Vector2i.RIGHT, 3)
	var moves := 0
	for i in 9:
		if e.ready_to_move():
			moves += 1
	assert_eq(moves, 3)


func test_spawn_wave_alternates_kinds() -> void:
	var spawns: Array[Vector2i] = [Vector2i(1, 1), Vector2i(5, 5), Vector2i(9, 9)]
	var wave := EnemyAI.spawn_wave(spawns, 2, SeededRng.new(1))
	assert_eq(wave.size(), 3)
	assert_eq(wave[0].kind, Enemy.Kind.CHASER)
	assert_eq(wave[1].kind, Enemy.Kind.PATROLLER)
	assert_eq(wave[2].cell, Vector2i(9, 9))
