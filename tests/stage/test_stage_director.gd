extends GutTest

const STAGE := preload("res://data/stages/stage_1.tres")


func test_schedule_is_deterministic_per_seed() -> void:
	var a := StageDirector.build_schedule(STAGE, SeededRng.new(4), 0.0)
	var b := StageDirector.build_schedule(STAGE, SeededRng.new(4), 0.0)
	assert_eq(a.size(), b.size())
	for i in a.size():
		assert_eq(a[i].pos, b[i].pos)
		assert_eq(a[i].mirror, b[i].mirror)


func test_spawns_every_wave_then_warns_then_boss() -> void:
	var d := StageDirector.new()
	watch_signals(EventBus)
	var spawned := [0]
	var boss_called := [false]
	d.spawn_requested.connect(func(_e: EnemyDef, _p: Vector2, _m: bool, _f: int, _d: bool) -> void: spawned[0] += 1)
	d.boss_requested.connect(func(_b: BossDef) -> void: boss_called[0] = true)
	d.start(STAGE, SeededRng.new(1), 0.0)
	for i in int((STAGE.duration + STAGE.boss_warning_time + 1.0) * 60.0):
		d.tick(1.0 / 60.0, 0)
	assert_eq(spawned[0], d.spawn_count())
	assert_signal_emitted(EventBus, "boss_warning")
	assert_true(boss_called[0])
	assert_eq(d.progress(), 1.0)


func test_stage_data_is_complete() -> void:
	assert_gte(STAGE.waves.size(), 10)
	assert_not_null(STAGE.boss)
	var kinds := {}
	for w in STAGE.waves:
		kinds[w.enemy.id] = true
	assert_gte(kinds.size(), 4, "uses all four enemy types")
