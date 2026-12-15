extends GutTest


func test_identity_inputs_reproduce_current_game_world_values() -> void:
	var cases: Array[Dictionary] = [
		{
			"inputs": {"selected_level": DifficultyLevel.Id.STORY},
			"expected": {
				"spawn_rate": 0.60, "enemy_hp": 1.0, "bullet_speed": 0.60,
				"fire_rate": 0.60, "damage_taken": 0.25, "invulnerability": 1.80,
				"telegraph_scale": 1.40, "telegraph_bias": -0.55, "drops": 0.0,
				"game_speed": 1.0,
			},
		},
		{
			"inputs": {"selected_level": DifficultyLevel.Id.EASY, "build_power": 2.0},
			"expected": {
				"spawn_rate": 0.762, "enemy_hp": 1.08, "bullet_speed": 0.75,
				"fire_rate": 0.75, "damage_taken": 0.50, "invulnerability": 1.50,
				"telegraph_scale": 1.22, "telegraph_bias": -0.30, "drops": 0.0,
				"game_speed": 1.0,
			},
		},
		{
			"inputs": {
				"selected_level": DifficultyLevel.Id.NORMAL,
				"pressure": 1,
				"build_power": 5.0,
				"encounter_intensity": 0.5,
				"recent_performance": {"intensity_delta": 0.0},
				"accessibility": {"dynamic_difficulty": true},
			},
			"expected": {
				"spawn_rate": 1.4896, "enemy_hp": 1.32, "bullet_speed": 1.288,
				"fire_rate": 1.0, "damage_taken": 1.0, "invulnerability": 1.0,
				"telegraph_scale": 1.0, "telegraph_bias": 0.0, "drops": 0.125,
				"game_speed": 1.0,
			},
		},
		{
			"inputs": {
				"selected_level": DifficultyLevel.Id.HARD,
				"pressure": 3,
				"build_power": 100.0,
				"encounter_intensity": 0.75,
				"recent_performance": {"intensity_delta": 0.25},
				"accessibility": {"dynamic_difficulty": true},
			},
			"expected": {
				"spawn_rate": 2.2149, "enemy_hp": 1.35, "bullet_speed": 1.71808,
				"fire_rate": 1.15, "damage_taken": 1.15, "invulnerability": 0.85,
				"telegraph_scale": 0.88, "telegraph_bias": 0.20, "drops": 0.17,
				"game_speed": 1.0,
			},
		},
	]
	for row in cases:
		var inputs: Dictionary = row["inputs"]
		var expected: Dictionary = row["expected"]
		var profile := ResolvedDifficulty.resolve(inputs)
		for channel in expected:
			assert_almost_eq(float(profile[channel]), float(expected[channel]), 0.000001,
				"%s, level %d" % [channel, int(inputs.get("selected_level", DifficultyLevel.DEFAULT))])
			assert_almost_eq(float(profile["breakdown"][channel]["subtotal"]),
				float(expected[channel]), 0.000001, "%s pre-override formula" % channel)


func test_combined_multiplier_respects_global_caps() -> void:
	var authored: Dictionary = {}
	var pressure: Dictionary = {}
	var overrides: Dictionary = {}
	for channel in ResolvedDifficulty.CHANNELS:
		authored[channel] = 1000000.0
		pressure[channel] = 1000000.0
		overrides[channel] = 1000000.0
	var high := ResolvedDifficulty.resolve({
		"authored_sector": authored,
		"selected_level": DifficultyLevel.Id.HARD,
		"pressure": pressure,
		"build_power": 1000000000.0,
		"encounter_intensity": 1.0,
		"recent_performance": 1.0,
		"accessibility": {"dynamic_difficulty": true, "overrides": overrides},
	})
	for channel in ResolvedDifficulty.CHANNELS:
		var cap := float(ResolvedDifficulty.CHANNEL_CAPS[channel])
		assert_lte(float(high[channel]), cap, "%s upper bound" % channel)
		assert_almost_eq(float(high[channel]), cap, 0.000001, "%s engages its cap" % channel)
		assert_eq(float(high["breakdown"][channel]["cap"]), cap)
		assert_true(bool(high["breakdown"][channel]["accessibility_override"]))

	var negative_overrides: Dictionary = {}
	for channel in ResolvedDifficulty.CHANNELS:
		negative_overrides[channel] = -1000000.0
	var low := ResolvedDifficulty.resolve({
		"accessibility": {"overrides": negative_overrides},
	})
	for channel in ResolvedDifficulty.CHANNELS:
		var minimum := float(ResolvedDifficulty.CHANNEL_MINIMUMS[channel])
		assert_gte(float(low[channel]), minimum, "%s lower bound" % channel)
		assert_almost_eq(float(low[channel]), minimum, 0.000001, "%s engages its floor" % channel)


func test_fixed_and_daily_modes_ignore_performance_adaptation() -> void:
	var base: Dictionary = {
		"selected_level": DifficultyLevel.Id.HARD,
		"pressure": 3,
		"build_power": 5.0,
		"encounter_intensity": 0.8,
		"recent_performance": {"intensity_delta": 0.4},
		"accessibility": {"dynamic_difficulty": true},
	}
	var adapted := ResolvedDifficulty.resolve(base)
	assert_almost_eq(float(adapted["performance_intensity"]), 1.0, 0.000001)
	assert_gt(float(adapted["spawn_rate"]), 2.0)

	for flag in ["fixed_lock", "daily"]:
		var inputs := base.duplicate(true)
		inputs[flag] = true
		var locked := ResolvedDifficulty.resolve(inputs)
		assert_false(bool(locked["performance_adapted"]), flag)
		assert_eq(float(locked["performance_intensity"]), 0.0, flag)
		assert_almost_eq(float(locked["spawn_rate"]), 1.2236, 0.000001, flag)
		assert_almost_eq(float(locked["enemy_hp"]), 1.32, 0.000001, flag)
		assert_almost_eq(float(locked["bullet_speed"]), 1.3216 if flag == "fixed_lock" else 1.18,
			0.000001, flag)
		assert_almost_eq(float(locked["drops"]), -0.08 if flag == "fixed_lock" else 0.0,
			0.000001, flag)
		for channel in ["spawn_rate", "bullet_speed", "drops"]:
			assert_eq(float(locked["breakdown"][channel]["performance_delta"]), 0.0, flag)
			assert_eq(float(locked["breakdown"][channel]["encounter_intensity"]), 0.0, flag)


func test_accessibility_overrides_apply_last() -> void:
	var inputs: Dictionary = {
		"authored_sector": {
			"spawn_rate": 1.1, "enemy_hp": 1.02, "bullet_speed": 1.05, "drops": 0.1,
		},
		"selected_level": DifficultyLevel.Id.HARD,
		"pressure": {
			"spawn_rate": 1.05, "bullet_speed_mult": 1.12, "capsule_drop_bonus": -0.08,
		},
		"build_power": 100.0,
		"encounter_intensity": 1.0,
		"accessibility": {"dynamic_difficulty": true},
	}
	var before := ResolvedDifficulty.resolve(inputs)
	var overrides: Dictionary = {
		"spawn_rate": 0.80,
		"enemy_hp": 1.10,
		"bullet_speed": 0.50,
		"fire_rate": 0.90,
		"damage_taken": 0.40,
		"invulnerability": 1.25,
		"telegraph_scale": 1.30,
		"telegraph_bias": -0.20,
		"drops": 0.05,
		"game_speed": 0.75,
	}
	inputs["accessibility"]["overrides"] = overrides
	var after := ResolvedDifficulty.resolve(inputs)
	for channel in overrides:
		assert_almost_eq(float(after[channel]), float(overrides[channel]), 0.000001, channel)
		assert_true(bool(after["breakdown"][channel]["accessibility_override"]), channel)
		assert_almost_eq(float(after["breakdown"][channel]["subtotal"]),
			float(before["breakdown"][channel]["subtotal"]), 0.000001,
			"%s keeps every pre-accessibility source" % channel)
	assert_eq(float(after["breakdown"]["bullet_speed"]["pressure"]), 1.12)
	assert_eq(float(after["breakdown"]["drops"]["pressure"]), -0.08)
