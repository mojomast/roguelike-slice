extends GutTest
## HOOK-2B: the optional mid-boss. StageDirector requests it once mid-WAVES
## when a stage sets one; GameWorld spawns it like a boss, but its death must
## leave the wave phase and the real boss warning intact.

const GATEKEEPER := preload("res://data/bosses/gatekeeper.tres")
const WARDEN := preload("res://data/bosses/core_warden.tres")
const DART := preload("res://data/enemies/dart.tres")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const DT := 1.0 / 60.0


func _stage(mid: BossDef, mid_time: float, duration: float = 6.0) -> StageDef:
	var s := StageDef.new()
	s.id = &"test_mid_boss"
	s.duration = duration
	s.boss = WARDEN
	s.boss_warning_time = 0.5
	s.mid_boss = mid
	s.mid_boss_time = mid_time
	return s


func _add_wave(stage: StageDef, at: float) -> void:
	var wave := WaveDef.new()
	wave.enemy = DART
	wave.time = at
	wave.count = 2
	wave.interval = 0.3
	stage.waves.append(wave)


func test_mid_boss_requested_once_at_time() -> void:
	var stage := _stage(GATEKEEPER, 3.0)
	var d := StageDirector.new()
	var requests: Array[BossDef] = []
	var fired_at := [-1.0]
	d.mid_boss_requested.connect(func(b: BossDef) -> void:
		requests.append(b)
		fired_at[0] = d.time)
	var boss_requests: Array[BossDef] = []
	d.boss_requested.connect(func(b: BossDef) -> void: boss_requests.append(b))

	d.start(stage, SeededRng.new(1), 0.0)
	for i in int(2.9 * 60.0):
		d.tick(DT, 0)
	assert_eq(requests.size(), 0, "no mid-boss before its time")
	assert_almost_eq(fired_at[0], -1.0, 0.001)

	for i in int(0.4 * 60.0):
		d.tick(DT, 0)
	assert_eq(requests.size(), 1, "the mid-boss is requested exactly once")
	assert_eq(requests[0], GATEKEEPER)
	assert_almost_eq(fired_at[0], 3.0, 0.05, "it arrives at mid_boss_time")

	for i in int((stage.duration + stage.boss_warning_time + 1.0) * 60.0):
		d.tick(DT, 0)
	assert_eq(requests.size(), 1, "the request never repeats")
	assert_eq(boss_requests.size(), 1, "the real boss is still requested at the end")


func test_stage_without_mid_boss_unchanged() -> void:
	var stage := _stage(null, 1.0)
	_add_wave(stage, 0.5)
	_add_wave(stage, 3.0)
	assert_null(stage.mid_boss, "a synthetic stage can leave the mid-boss off")
	var copy := stage.duplicate() as StageDef
	assert_null(copy.mid_boss, "duplicating keeps it off")
	copy.mid_boss_time = 2.0

	var before := StageDirector.build_schedule(stage, SeededRng.new(3), 0.0)
	var after := StageDirector.build_schedule(copy, SeededRng.new(3), 0.0)
	assert_eq(after.size(), before.size(), "the schedule is unchanged")
	for i in before.size():
		assert_eq(after[i].pos, before[i].pos)
		assert_eq(after[i].mirror, before[i].mirror)
		assert_eq(after[i].time, before[i].time)

	var d := StageDirector.new()
	var mid_requests := [0]
	d.mid_boss_requested.connect(func(_b: BossDef) -> void: mid_requests[0] += 1)
	var boss_requests := [0]
	d.boss_requested.connect(func(_b: BossDef) -> void: boss_requests[0] += 1)
	var spawned := [0]
	d.spawn_requested.connect(func(_e: EnemyDef, _p: Vector2, _m: bool, _f: int, _d: bool) -> void:
		spawned[0] += 1)

	watch_signals(EventBus)
	d.start(copy, SeededRng.new(1), 0.0)
	for i in int((copy.duration + copy.boss_warning_time + 1.0) * 60.0):
		d.tick(DT, 0)
	assert_eq(mid_requests[0], 0, "a null mid-boss is never requested")
	assert_eq(spawned[0], d.spawn_count(), "every wave still spawns")
	assert_eq(boss_requests[0], 1, "the boss still arrives")
	assert_signal_emitted(EventBus, "boss_warning")
	assert_eq(d.progress(), 1.0)


func test_mid_boss_death_does_not_clear_stage() -> void:
	var stage := _stage(GATEKEEPER, 0.5, 2.0)
	var rules := RuleSet.new()
	var world: GameWorld = add_child_autofree(GameWorld.new())
	world.set_physics_process(false)
	world.setup_run(LAYOUT, rules, 3, Autopilot.new())
	world.begin_sector(stage, rules, SeededRng.new(1), 0)

	for i in int(2.0 * 60.0):
		world.step(DT)
		if world.mid_boss != null:
			break
	assert_not_null(world.mid_boss, "the mid-boss spawns mid-wave")
	assert_eq(world.mid_boss.entity_id, GATEKEEPER.id)
	assert_eq(world.director.phase, StageDirector.Phase.WAVES)

	var mid := world.mid_boss
	var brain := mid.get_component(BossBrain) as BossBrain
	for i in int(ceil(GATEKEEPER.phases[0].entrance_time / DT)) + 2:
		brain.tick(DT, world.ctx)
	var core := mid.get_node("CoreHitbox") as Hitbox
	for child in mid.get_children():
		if child is BossPart:
			var part := child as BossPart
			world.ctx.damage(part.hitbox, part.health().max_hp + 1.0, part.global_position)
	assert_false(core.armored, "shooting both gates opens the core")

	watch_signals(EventBus)
	watch_signals(world)
	world.ctx.damage(core, GATEKEEPER.hp * 2.0, core.global_position)
	assert_true(mid.dead, "the mid-boss dies")
	assert_signal_emitted(EventBus, "boss_defeated")
	assert_null(world.mid_boss, "the dead mid-boss is cleared")
	assert_false(world.finished, "a mid-boss death does not clear the stage")
	assert_signal_not_emitted(world, "sector_finished")
	assert_eq(world.director.phase, StageDirector.Phase.WAVES, "waves keep running")

	var boss_requests := [0]
	var on_boss := func(_b: BossDef) -> void: boss_requests[0] += 1
	world.director.boss_requested.connect(on_boss)
	for i in int((stage.duration + stage.boss_warning_time + 8.0) * 60.0):
		world.step(DT)
		if world.boss != null:
			break
	world.director.boss_requested.disconnect(on_boss)
	assert_not_null(world.boss, "the real boss still arrives after the mid-boss")
	assert_eq(boss_requests[0], 1)
	assert_false(world.finished, "the real boss is still being fought")
