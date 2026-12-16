extends GutTest

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const TEST_DAMAGE_MULT := 5.0
const DRIVE_TICKS := 30

var _previous_options: AccessibilityOptions


func before_each() -> void:
	_previous_options = AccessibilityOptions.live
	AccessibilityOptions.live = AccessibilityOptions.new()


func after_each() -> void:
	AccessibilityOptions.live = _previous_options
	EventBus.run_options_changed.emit(0, false)


func _world(level: int, dynamic: bool, steady: bool, daily: bool) -> GameWorld:
	AccessibilityOptions.live.dynamic_difficulty = dynamic
	AccessibilityOptions.live.steady_difficulty = steady
	var rules := RuleSet.new()
	rules.values["damage_mult"] = TEST_DAMAGE_MULT
	var world := GameWorld.new()
	add_child_autofree(world)
	world.set_physics_process(false)
	world.setup_run(LAYOUT, rules, 3, null)
	world.difficulty.set_level(level)
	world.difficulty.configure(dynamic, steady)
	EventBus.run_options_changed.emit(0, daily)
	world.begin_sector(StageDef.new(), rules, SeededRng.new(7), 0)
	return world


func _drive(world: GameWorld) -> void:
	for i in DRIVE_TICKS:
		world.difficulty.note_kill()
		world.difficulty.note_grazes(2)
		world.step(GameWorld.DT)


func _applied_values(world: GameWorld) -> Dictionary:
	return {
		"spawn_rate": world.director.spawn_rate,
		"enemy_hp": world.ctx.enemy_hp_scale,
		"bullet_speed": world.ctx.bullet_speed_scale,
		"fire_rate": world.ctx.enemy_fire_scale,
		"damage_taken": world.ctx.damage_taken_scale,
		"invulnerability": world.ctx.invuln_scale,
		"telegraph_scale": world.ctx.telegraph_scale,
		"telegraph_bias": world.ctx.telegraph_bias,
		"drops": world.ctx.drop_bonus_scale,
	}


func _assert_legacy_identity(world: GameWorld, label: String) -> void:
	var expected: Dictionary = {
		"spawn_rate": world.difficulty.spawn_rate() * world.ctx.spawn_heat,
		"enemy_hp": OverkillHeat.hp_scale(TEST_DAMAGE_MULT),
		"bullet_speed": world.difficulty.bullet_speed(),
		"fire_rate": world.difficulty.fire_rate(),
		"damage_taken": world.difficulty.damage_taken(),
		"invulnerability": world.difficulty.invuln_scale(),
		"telegraph_scale": world.difficulty.telegraph_scale(),
		"telegraph_bias": world.difficulty.telegraph_bias(),
		"drops": world.difficulty.drop_bonus(),
	}
	var actual := _applied_values(world)
	for channel: String in expected:
		assert_almost_eq(float(actual[channel]), float(expected[channel]), 0.000001,
			"%s %s" % [label, channel])


func test_wired_profile_matches_previous_values_for_default_runs() -> void:
	for level: int in range(DifficultyLevel.COUNT):
		var world := _world(level, true, false, false)
		_drive(world)
		_assert_legacy_identity(world, DifficultyLevel.id_name(level))

	var daily := _world(DifficultyLevel.Id.NORMAL, false, false, true)
	_drive(daily)
	_assert_legacy_identity(daily, "default daily")


func test_breakdown_is_observable_on_the_world_context() -> void:
	var world := _world(DifficultyLevel.Id.NORMAL, true, false, false)
	_drive(world)
	var profile: Dictionary = world.ctx.resolved_difficulty
	assert_false(profile.is_empty())
	assert_true(profile.has("breakdown"))
	assert_eq(int(profile["selected_level"]), DifficultyLevel.Id.NORMAL)
	assert_almost_eq(float(profile["performance_intensity"]),
		world.difficulty.director.intensity(), 0.000001)
	var applied := _applied_values(world)
	for channel: String in ResolvedDifficulty.CHANNELS:
		assert_true(profile.has(channel), channel)
		assert_true(profile["breakdown"].has(channel), channel)
		var record: Dictionary = profile["breakdown"][channel]
		for key: String in ["authored_sector", "selected_level", "pressure", "build_power",
				"recent_performance", "subtotal", "minimum", "cap", "final"]:
			assert_true(record.has(key), "%s %s" % [channel, key])
		if applied.has(channel):
			assert_almost_eq(float(profile[channel]), float(applied[channel]), 0.000001, channel)
			assert_almost_eq(float(record["final"]), float(applied[channel]), 0.000001, channel)

	var inputs := DifficultyProfileProbe.build_inputs(DifficultyLevel.Id.HARD,
		true, false, 1.0, 100.0, false)
	inputs["authored_sector"] = {"spawn_rate": 2.0}
	var capped := ResolvedDifficulty.resolve(inputs)
	var uncapped := float(capped["breakdown"]["spawn_rate"]["subtotal"])
	DifficultyProfileProbe.preserve_legacy_caps(capped, {"spawn_rate": uncapped})
	assert_almost_eq(float(capped["spawn_rate"]), uncapped, 0.000001)
	assert_almost_eq(float(capped["breakdown"]["spawn_rate"]["capped_preview"]),
		ResolvedDifficulty.MAX_SPAWN_RATE, 0.000001)
	assert_almost_eq(float(capped["breakdown"]["spawn_rate"]["final"]), uncapped, 0.000001)


func test_daily_and_fixed_modes_ignore_performance_adaptation_when_wired() -> void:
	var adapted := _world(DifficultyLevel.Id.HARD, true, false, false)
	_drive(adapted)
	assert_true(bool(adapted.ctx.resolved_difficulty["performance_adapted"]))
	assert_gt(float(adapted.ctx.resolved_difficulty["performance_intensity"]), 0.0)
	assert_gt(adapted.ctx.bullet_speed_scale, DifficultyLevel.bullet_speed(DifficultyLevel.Id.HARD))

	for mode: String in ["fixed", "daily"]:
		var world := _world(DifficultyLevel.Id.HARD, true, mode == "fixed", mode == "daily")
		_drive(world)
		var profile: Dictionary = world.ctx.resolved_difficulty
		assert_false(bool(profile["performance_adapted"]), mode)
		assert_eq(float(profile["performance_intensity"]), 0.0, mode)
		assert_almost_eq(world.ctx.bullet_speed_scale,
			DifficultyLevel.bullet_speed(DifficultyLevel.Id.HARD), 0.000001, mode)
		assert_eq(world.ctx.drop_bonus_scale, 0.0, mode)
		assert_almost_eq(world.director.spawn_rate,
			DifficultyLevel.fire_rate(DifficultyLevel.Id.HARD) * world.ctx.spawn_heat,
			0.000001, mode)
		assert_almost_eq(world.ctx.enemy_hp_scale, OverkillHeat.hp_scale(TEST_DAMAGE_MULT),
			0.000001, "%s keeps build heat" % mode)
		for channel: String in ["spawn_rate", "bullet_speed", "drops"]:
			var record: Dictionary = profile["breakdown"][channel]
			assert_eq(float(record["encounter_intensity"]), 0.0, "%s %s" % [mode, channel])
			assert_eq(float(record["performance_delta"]), 0.0, "%s %s" % [mode, channel])
