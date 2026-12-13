extends GutTest
## The boss hull fires through BossAttackClock during a real GameWorld step.
## The same seed picks the same attacks.


const STAGE := preload("res://data/stages/stage_1.tres")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const WARDEN := preload("res://data/bosses/core_warden.tres")
const DT := GameWorld.DT


func _world(seed_value: int) -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 5, null)
	world.difficulty.configure(false, true)
	world.begin_sector(STAGE, rules, SeededRng.new(seed_value), 0)
	world._spawn_boss(WARDEN)
	return world


func _clock_after(world: GameWorld, seconds: float) -> BossAttackClock:
	for i in int(seconds / DT):
		world.step(DT)
	var brain := world.boss.get_component(BossBrain) as BossBrain
	return brain.attack_clock


func test_core_warden_clock_fires_from_the_run() -> void:
	var world := _world(11)
	var clock := _clock_after(world, 3.0)
	assert_not_null(clock, "the warden builds an attack clock")
	assert_gt(clock.shots_fired, 0, "the clock reaches FIRE")
	var brain := world.boss.get_component(BossBrain) as BossBrain
	var fired := false
	for emitter in brain.emitters():
		assert_true(emitter.scripted, "the hull interval is owned by the clock")
		if emitter.shots_fired > 0:
			fired = true
	assert_true(fired, "a hull emitter releases the chosen volley")


func test_clock_is_deterministic_for_a_seed() -> void:
	var a := _clock_after(_world(11), 4.0)
	var b := _clock_after(_world(11), 4.0)
	assert_eq(a.shots_fired, b.shots_fired)
	assert_eq(a.last_attack_id, b.last_attack_id)
	var other := _clock_after(_world(99), 4.0)
	assert_gt(other.shots_fired, 0)
