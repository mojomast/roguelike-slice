extends GutTest

const GATEKEEPER := preload("res://data/bosses/gatekeeper.tres")
const WARDEN := preload("res://data/bosses/core_warden.tres")
const DART := preload("res://data/enemies/dart.tres")
const DT := 1.0 / 60.0


func _stage(duration: float = 6.0) -> StageDef:
	var stage := StageDef.new()
	stage.id = &"test_extra_mid_bosses"
	stage.duration = duration
	stage.boss = WARDEN
	stage.boss_warning_time = 0.5
	return stage


func _tick_seconds(director: StageDirector, seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		director.tick(DT, 0)


func _add_wave(stage: StageDef, at: float) -> void:
	var wave := WaveDef.new()
	wave.enemy = DART
	wave.time = at
	wave.count = 2
	wave.interval = 0.3
	stage.waves.append(wave)


func test_extra_mid_boss_fires_at_its_time() -> void:
	var stage := _stage()
	stage.extra_mid_bosses.append(GATEKEEPER)
	stage.extra_mid_boss_times = PackedFloat32Array([3.0])
	var director := StageDirector.new()
	var requests: Array[BossDef] = []
	var fired_at := [-1.0]
	director.mid_boss_requested.connect(func(boss: BossDef) -> void:
		requests.append(boss)
		fired_at[0] = director.time)

	director.start(stage, SeededRng.new(1), 0.0)
	_tick_seconds(director, 2.9)
	assert_eq(requests.size(), 0, "no extra mid-boss before its time")
	assert_almost_eq(fired_at[0], -1.0, 0.001)

	_tick_seconds(director, 0.4)
	assert_eq(requests.size(), 1, "the extra mid-boss uses mid_boss_requested")
	assert_eq(requests[0], GATEKEEPER)
	assert_almost_eq(fired_at[0], 3.0, 0.05, "it arrives at its paired time")
	assert_eq(director.phase, StageDirector.Phase.WAVES)


func test_extra_mid_bosses_fire_once_and_in_order() -> void:
	var stage := _stage()
	stage.extra_mid_bosses.append(GATEKEEPER)
	stage.extra_mid_bosses.append(WARDEN)
	stage.extra_mid_boss_times = PackedFloat32Array([2.0, 1.0])
	var director := StageDirector.new()
	var requests: Array[BossDef] = []
	director.mid_boss_requested.connect(func(boss: BossDef) -> void: requests.append(boss))

	director.start(stage, SeededRng.new(1), 0.0)
	_tick_seconds(director, 3.0)
	assert_eq(requests.size(), 2)
	assert_eq(requests[0], WARDEN, "the earlier extra fires first despite data order")
	assert_eq(requests[1], GATEKEEPER)

	_tick_seconds(director, 4.0)
	assert_eq(requests.size(), 2, "neither extra repeats")

	director.start(stage, SeededRng.new(1), 0.0)
	_tick_seconds(director, 3.0)
	assert_eq(requests.size(), 4, "restarting resets every fired cursor")
	assert_eq(requests[2], WARDEN)
	assert_eq(requests[3], GATEKEEPER)
	_tick_seconds(director, 4.0)
	assert_eq(requests.size(), 4, "restarted extras still fire only once")


func test_stage_without_extras_behaves_exactly_as_before() -> void:
	var stage := _stage(3.0)
	stage.mid_boss = GATEKEEPER
	stage.mid_boss_time = 1.0
	_add_wave(stage, 0.5)
	assert_true(stage.extra_mid_bosses.is_empty(), "extra bosses default to empty")
	assert_true(stage.extra_mid_boss_times.is_empty(), "extra times default to empty")
	var copy := stage.duplicate() as StageDef
	assert_true(copy.extra_mid_bosses.is_empty())
	assert_true(copy.extra_mid_boss_times.is_empty())

	var director := StageDirector.new()
	var mid_requests: Array[BossDef] = []
	var boss_requests: Array[BossDef] = []
	var spawned := [0]
	director.mid_boss_requested.connect(func(boss: BossDef) -> void: mid_requests.append(boss))
	director.boss_requested.connect(func(boss: BossDef) -> void: boss_requests.append(boss))
	director.spawn_requested.connect(func(_enemy: EnemyDef, _pos: Vector2, _mirror: bool,
			_formation: int, _drop: bool) -> void: spawned[0] += 1)
	watch_signals(EventBus)

	director.start(copy, SeededRng.new(1), 0.0)
	_tick_seconds(director, copy.duration + copy.boss_warning_time + 1.0)
	assert_eq(mid_requests.size(), 1, "the original mid-boss still fires alone")
	assert_eq(mid_requests[0], GATEKEEPER)
	assert_eq(spawned[0], director.spawn_count(), "every wave still spawns")
	assert_eq(boss_requests.size(), 1, "the real boss still arrives")
	assert_eq(boss_requests[0], WARDEN)
	assert_signal_emitted(EventBus, "boss_warning")
	assert_eq(director.phase, StageDirector.Phase.BOSS)
	assert_eq(director.progress(), 1.0)
