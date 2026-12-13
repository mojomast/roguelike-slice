extends GutTest
## DifficultyDirector rides GameWorld. Dynamic difficulty is the default
## accessibility setting; steady difficulty forces the identity multipliers.


const STAGE := preload("res://data/stages/stage_1.tres")
const LAYOUT := preload("res://data/power_bar/classic.tres")
const TEMP := "user://test_difficulty_runtime.cfg"


func _world() -> GameWorld:
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	return world


func test_defaults_match_the_accessibility_hook() -> void:
	var world := _world()
	var enabled := AccessibilityOptions.DEFAULT_DYNAMIC_DIFFICULTY \
		and not AccessibilityOptions.DEFAULT_STEADY_DIFFICULTY
	assert_eq(world.difficulty.director.enabled, enabled)
	assert_false(AccessibilityOptions.DEFAULT_DYNAMIC_DIFFICULTY,
		"the authored timeline is the default; dynamic is the override")
	assert_false(AccessibilityOptions.DEFAULT_STEADY_DIFFICULTY, "steady is the accessibility lock")


func test_kills_raise_bullet_speed_and_spawn_rate() -> void:
	var world := _world()
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, null)
	world.difficulty.configure(true, false)
	world.begin_sector(STAGE, rules, SeededRng.new(1), 0)
	for i in 30:
		world.difficulty.note_kill()
		world.difficulty.note_grazes(2)
		world.step(GameWorld.DT)
	assert_gt(world.ctx.bullet_speed_scale, 1.0, "pressure speeds enemy bullets")
	assert_gt(world.director.spawn_rate, 1.0, "pressure pulls the next wave forward")
	assert_gte(world.ctx.drop_bonus_scale, 0.0)


func test_steady_lock_keeps_identity_multipliers() -> void:
	var world := _world()
	var rules := RuleSet.new()
	world.setup_run(LAYOUT, rules, 3, null)
	world.difficulty.configure(true, true)
	world.begin_sector(STAGE, rules, SeededRng.new(1), 0)
	for i in 30:
		world.difficulty.note_kill()
		world.step(GameWorld.DT)
	assert_almost_eq(world.ctx.bullet_speed_scale, 1.0, 0.0001)
	assert_almost_eq(world.ctx.drop_bonus_scale, 0.0, 0.0001)
	assert_almost_eq(world.director.spawn_rate, 1.0, 0.0001)
	assert_false(world.difficulty.director.enabled)


func test_accessibility_file_round_trips_the_lock() -> void:
	var opts := AccessibilityOptions.new()
	opts.dynamic_difficulty = false
	opts.steady_difficulty = true
	assert_eq(opts.save(TEMP), OK)
	var loaded := AccessibilityOptions.new()
	assert_eq(loaded.load(TEMP), OK)
	assert_false(loaded.dynamic_difficulty)
	assert_true(loaded.steady_difficulty)
	var world := _world()
	world.difficulty.configure(loaded.dynamic_difficulty, loaded.steady_difficulty)
	assert_false(world.difficulty.director.enabled)
