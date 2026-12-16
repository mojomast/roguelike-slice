extends GutTest

const DEFAULT_PACING: EncounterPacingDef = preload("res://data/encounter/default_pacing.tres")
const DT := 1.0 / 60.0


func _pacing() -> EncounterPacingDef:
	var pacing := DEFAULT_PACING.duplicate() as EncounterPacingDef
	pacing.performance_warmup_s = 0.25
	pacing.performance_window_s = 1.0
	return pacing


func _feed(metrics: EncounterMetrics, dt: float, hostile: int = 12, threatening: int = 2,
		since_damage: float = 60.0, enemies: int = 6, free_area: float = 0.8,
		kills: int = 0, hazards: int = 0) -> void:
	metrics.tick(dt, hostile, threatening, since_damage, enemies, free_area, kills, hazards)


func test_phases_cycle_intro_buildup_pressure_peak_recovery_reward() -> void:
	var pacing := _pacing()
	pacing.intro_duration_s = 0.4
	pacing.build_up_duration_s = 0.8
	pacing.pressure_duration_s = 1.0
	pacing.peak_duration_s = 0.5
	pacing.recovery_duration_s = 0.4
	pacing.reward_duration_s = 0.3
	var director := EncounterDirector.new(pacing)
	var metrics := EncounterMetrics.new(1.0)
	var observed: Array[int] = [director.phase]
	var maxima: Dictionary = {}
	var previous_intensity := -1.0
	var monotonic_combat := true
	for _i in 160:
		_feed(metrics, 0.05)
		var result := director.tick(0.05, metrics)
		assert_gte(float(result["intensity"]), 0.0)
		assert_lte(float(result["intensity"]), 1.0)
		var current_phase := int(result["phase"])
		if current_phase != observed[observed.size() - 1]:
			observed.append(current_phase)
		if current_phase <= EncounterDirector.Phase.PEAK:
			maxima[current_phase] = maxf(float(maxima.get(current_phase, 0.0)),
				float(result["intensity"]))
			if float(result["intensity"]) + 0.0001 < previous_intensity:
				monotonic_combat = false
			previous_intensity = float(result["intensity"])
			assert_true(bool(result["allow_spawn"]))
		else:
			previous_intensity = -1.0
			assert_false(bool(result["allow_spawn"]))
			var expected := pacing.recovery_intensity \
				if current_phase == EncounterDirector.Phase.RECOVERY else pacing.reward_intensity
			assert_almost_eq(float(result["intensity"]), expected, 0.0001)
		if observed.size() == 7:
			break
	assert_eq(observed, [
		EncounterDirector.Phase.INTRO,
		EncounterDirector.Phase.BUILD_UP,
		EncounterDirector.Phase.PRESSURE,
		EncounterDirector.Phase.PEAK,
		EncounterDirector.Phase.RECOVERY,
		EncounterDirector.Phase.REWARD,
		EncounterDirector.Phase.INTRO,
	])
	assert_true(monotonic_combat, "intensity rises from intro through the peak")
	assert_gt(float(maxima[EncounterDirector.Phase.BUILD_UP]),
		float(maxima[EncounterDirector.Phase.INTRO]))
	assert_gt(float(maxima[EncounterDirector.Phase.PRESSURE]),
		float(maxima[EncounterDirector.Phase.BUILD_UP]))
	assert_gt(float(maxima[EncounterDirector.Phase.PEAK]),
		float(maxima[EncounterDirector.Phase.PRESSURE]))
	assert_gt(DEFAULT_PACING.intro_duration_s, 0.0)
	assert_eq(DEFAULT_PACING.peak_intensity, 1.0)


func test_safety_valve_prevents_impossible_density() -> void:
	var pacing := _pacing()
	pacing.intro_duration_s = 20.0
	pacing.max_immediate_threats = 4
	pacing.min_free_movement_area = 0.30
	pacing.safety_spawn_scale = 0.10
	var modes: Array[Dictionary] = [
		{"fixed": false, "daily": false},
		{"fixed": true, "daily": false},
		{"fixed": false, "daily": true},
	]
	for mode in modes:
		var director := EncounterDirector.new(pacing, bool(mode["fixed"]), bool(mode["daily"]))
		var metrics := EncounterMetrics.new(1.0)
		_feed(metrics, DT, 500, 3, 60.0, 6, 0.8, 0, 1)
		var safe := director.tick(DT, metrics)
		assert_true(bool(safe["allow_spawn"]), "total bullets alone are not immediate threats")
		assert_false(director.safety_valve_active)
		_feed(metrics, DT, 500, 4, 60.0, 6, 0.8, 0, 1)
		var crowded := director.tick(DT, metrics)
		assert_false(bool(crowded["allow_spawn"]))
		assert_true(director.safety_valve_active)
		assert_lt(float(crowded["spawn_scale"]), float(safe["spawn_scale"]))
		assert_true(crowded["reasons"].has("safety_valve"))
		assert_true(crowded["reasons"].has("threat_limit"))
		_feed(metrics, DT, 0, 0, 60.0, 6, 0.20, 0, 0)
		var blocked_space := director.tick(DT, metrics)
		assert_false(bool(blocked_space["allow_spawn"]))
		assert_true(blocked_space["reasons"].has("free_space_limit"))
		assert_false(blocked_space["reasons"].has("threat_limit"))
		_feed(metrics, DT, 12, 2, 60.0, 6, 0.8, 0, 0)
		var recovered := director.tick(DT, metrics)
		assert_true(bool(recovered["allow_spawn"]))
		assert_false(director.safety_valve_active)


func test_dead_periods_are_detected() -> void:
	var pacing := _pacing()
	pacing.intro_duration_s = 20.0
	pacing.dead_period_s = 0.25
	var director := EncounterDirector.new(pacing)
	var metrics := EncounterMetrics.new(1.0)
	for i in 3:
		_feed(metrics, 0.1, 0, 0, 60.0, 0, 1.0)
		var result := director.tick(0.1, metrics)
		if i < 2:
			assert_false(director.dead_period)
			assert_false(result["reasons"].has("dead_period"))
	assert_true(director.dead_period)
	assert_true(director.tick(0.0, metrics)["reasons"].has("dead_period"))
	_feed(metrics, 0.1, 0, 0, 60.0, 1, 1.0)
	director.tick(0.1, metrics)
	assert_false(director.dead_period)
	for _i in 3:
		_feed(metrics, 0.1, 0, 0, 60.0, 0, 1.0)
		director.tick(0.1, metrics)
	assert_true(director.dead_period)
	for _i in EncounterMetrics.MAX_SAMPLES + 5:
		_feed(metrics, 0.01, 0, 0, 60.0, 0, 1.0, 1)
	assert_eq(metrics.sample_count(), EncounterMetrics.MAX_SAMPLES)
	assert_lte(metrics.window_coverage(1.0), 1.0001)
	assert_gte(metrics.kills_per_second(1.0), 0.0)

	var calm := _pacing()
	calm.intro_duration_s = 0.05
	calm.build_up_duration_s = 0.05
	calm.pressure_duration_s = 0.05
	calm.peak_duration_s = 0.05
	calm.recovery_duration_s = 2.0
	calm.reward_duration_s = 2.0
	calm.dead_period_s = 0.1
	var calm_director := EncounterDirector.new(calm)
	var calm_metrics := EncounterMetrics.new(1.0)
	for _i in 4:
		_feed(calm_metrics, 0.05, 0, 0, 60.0, 0, 1.0)
		calm_director.tick(0.05, calm_metrics)
	assert_eq(calm_director.phase, EncounterDirector.Phase.RECOVERY)
	_feed(calm_metrics, 0.5, 0, 0, 60.0, 0, 1.0)
	var recovery := calm_director.tick(0.5, calm_metrics)
	assert_false(recovery["reasons"].has("dead_period"))
	assert_false(bool(recovery["allow_spawn"]))
	_feed(calm_metrics, 2.0, 0, 0, 60.0, 0, 1.0)
	var reward := calm_director.tick(2.0, calm_metrics)
	assert_eq(int(reward["phase"]), EncounterDirector.Phase.REWARD)
	assert_false(reward["reasons"].has("dead_period"))
	assert_false(bool(reward["allow_spawn"]))


func test_director_is_deterministic_and_respects_fixed_locks() -> void:
	var pacing := _pacing()
	pacing.max_immediate_threats = 8
	pacing.dead_period_s = 0.5
	var first := EncounterDirector.new(pacing)
	var second := EncounterDirector.new(pacing)
	var first_metrics := EncounterMetrics.new(1.0)
	var second_metrics := EncounterMetrics.new(1.0)
	for i in 240:
		var hostile := (i * 7) % 30
		var threatening := (i * 3) % 12
		var enemies := i % 5
		var free_area := float(i % 8) / 10.0
		var kills := 1 if i % 3 == 0 else 0
		var hazards := i % 2
		_feed(first_metrics, DT, hostile, threatening, 60.0, enemies, free_area, kills, hazards)
		_feed(second_metrics, DT, hostile, threatening, 60.0, enemies, free_area, kills, hazards)
		assert_eq(first.tick(DT, first_metrics), second.tick(DT, second_metrics))

	var strong := _pacing()
	strong.intro_duration_s = 2.0
	strong.build_up_duration_s = 2.0
	strong.pressure_duration_s = 2.0
	strong.peak_duration_s = 2.0
	strong.recovery_duration_s = 1.0
	strong.reward_duration_s = 1.0
	strong.fast_clear_kills_per_second = 2.0
	strong.min_combat_phase_scale = 0.5
	var adaptive := EncounterDirector.new(strong)
	var fixed := EncounterDirector.new(strong, true, false)
	var daily := EncounterDirector.new(strong, false, true)
	var fixed_low := EncounterDirector.new(strong, true, false)
	var adaptive_metrics := EncounterMetrics.new(1.0)
	var fixed_metrics := EncounterMetrics.new(1.0)
	var daily_metrics := EncounterMetrics.new(1.0)
	var fixed_low_metrics := EncounterMetrics.new(1.0)
	var adaptive_recovery := -1.0
	var fixed_recovery := -1.0
	var daily_recovery := -1.0
	var locked_outputs_equal := true
	for i in 600:
		_feed(adaptive_metrics, DT, 12, 2, 60.0, 6, 0.8, 1)
		_feed(fixed_metrics, DT, 12, 2, 60.0, 6, 0.8, 1)
		_feed(daily_metrics, DT, 12, 2, 60.0, 6, 0.8, 1)
		_feed(fixed_low_metrics, DT, 12, 2, 60.0, 6, 0.8, 0)
		var adaptive_result := adaptive.tick(DT, adaptive_metrics)
		var fixed_result := fixed.tick(DT, fixed_metrics)
		var daily_result := daily.tick(DT, daily_metrics)
		var fixed_low_result := fixed_low.tick(DT, fixed_low_metrics)
		if fixed_result != daily_result or fixed_result != fixed_low_result:
			locked_outputs_equal = false
		var at := float(i + 1) * DT
		if adaptive_recovery < 0.0 and int(adaptive_result["phase"]) == EncounterDirector.Phase.RECOVERY:
			adaptive_recovery = at
		if fixed_recovery < 0.0 and int(fixed_result["phase"]) == EncounterDirector.Phase.RECOVERY:
			fixed_recovery = at
		if daily_recovery < 0.0 and int(daily_result["phase"]) == EncounterDirector.Phase.RECOVERY:
			daily_recovery = at
		if i == 0:
			assert_eq(adaptive_result.size(), 5)
			assert_false(adaptive_result.has("enemy_hp"))
	assert_true(locked_outputs_equal, "fixed and Daily outputs ignore rolling kill performance")
	assert_gte(adaptive_recovery, 0.0)
	assert_gte(fixed_recovery, 0.0)
	assert_lt(adaptive_recovery, fixed_recovery, "fast clears shorten combat phases")
	assert_almost_eq(fixed_recovery, 8.0, DT * 1.1)
	assert_almost_eq(daily_recovery, fixed_recovery, 0.0001)
