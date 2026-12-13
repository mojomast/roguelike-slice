extends GutTest
## PACING-1 contract tests: IntensityCurve is a pure, deterministic sector
## pacing planner. Beats trend upward, peaks are followed by real breathers,
## the same seed rebuilds the same plan, and the sector ends on a calm boss lead.

const SECTOR_S := 64.0
const LONG_SECTOR_S := 80.0
const DIFFICULTIES: Array[float] = [0.0, 0.5, 1.0]
const SEEDS: Array[int] = [1, 2, 3, 5, 8, 11, 17, 23, 42, 99]


func test_intensity_rises_through_sector() -> void:
	var plan := IntensityCurve.plan(SECTOR_S, 0.0, _rng(7))
	assert_gt(plan.size(), 0, "the planner emits beats")
	assert_eq(String(plan[0]["kind"]), IntensityCurve.KIND_BUILD,
		"the sector opens on a build")

	var peaks := _of_kind(plan, IntensityCurve.KIND_PEAK)
	assert_gt(peaks.size(), 1, "a full sector has more than one peak")
	var previous := -1.0
	for peak_any in peaks:
		var peak: Dictionary = peak_any
		var intensity := float(peak["intensity"])
		assert_gte(intensity, previous, "peak intensity never trends down")
		assert_between(intensity, 0.0, 1.0, "peak intensity stays in 0..1")
		previous = intensity

	var first_peak: Dictionary = peaks[0]
	var last_peak: Dictionary = peaks[peaks.size() - 1]
	var first_intensity := IntensityCurve.sample(plan, float(first_peak["t"]))
	var last_intensity := IntensityCurve.sample(plan, float(last_peak["t"]))
	assert_gt(last_intensity, first_intensity,
		"sampled intensity is higher later in the sector")

	for beat_any in plan:
		var beat: Dictionary = beat_any
		assert_between(float(beat["intensity"]), 0.0, 1.0,
			"every beat intensity is a fraction")

	var easy := IntensityCurve.plan(SECTOR_S, 0.0, _rng(7))
	var hard := IntensityCurve.plan(SECTOR_S, 1.0, _rng(7))
	var easy_floor := float(_first_of_kind(easy, IntensityCurve.KIND_BUILD)["intensity"])
	var hard_floor := float(_first_of_kind(hard, IntensityCurve.KIND_BUILD)["intensity"])
	assert_gt(hard_floor, easy_floor, "higher difficulty raises the build floor")
	var easy_peak := float(_first_of_kind(easy, IntensityCurve.KIND_PEAK)["intensity"])
	var hard_peak := float(_first_of_kind(hard, IntensityCurve.KIND_PEAK)["intensity"])
	assert_gt(hard_peak, easy_peak, "higher difficulty raises the peak floor")


func test_breathers_follow_peaks() -> void:
	for seed in SEEDS:
		for diff in DIFFICULTIES:
			var plan := IntensityCurve.plan(LONG_SECTOR_S, diff, _rng(seed))
			for i in range(plan.size()):
				var beat: Dictionary = plan[i]
				if String(beat["kind"]) != IntensityCurve.KIND_PEAK:
					continue
				assert_lt(i + 1, plan.size(), "seed %d peak %d has a next beat" % [seed, i])
				var next: Dictionary = plan[i + 1]
				assert_eq(String(next["kind"]), IntensityCurve.KIND_BREATHER,
					"seed %d peak %d is followed by a breather" % [seed, i])
				assert_lte(float(next["intensity"]), IntensityCurve.BREATHER_MAX,
					"seed %d breather %d stays at or below the cap" % [seed, i])
				assert_lt(i + 2, plan.size(), "seed %d breather %d has a next beat" % [seed, i])
				var after: Dictionary = plan[i + 2]
				var duration := float(after["t"]) - float(next["t"])
				assert_gte(duration, IntensityCurve.BREATHER_S - IntensityCurve.EPSILON,
					"seed %d breather %d lasts at least BREATHER_S" % [seed, i])

	var easy := IntensityCurve.plan(LONG_SECTOR_S, 0.0, _rng(3))
	var hard := IntensityCurve.plan(LONG_SECTOR_S, 1.0, _rng(3))
	var easy_duration := _first_breather_duration(easy)
	var hard_duration := _first_breather_duration(hard)
	assert_gte(easy_duration, IntensityCurve.BREATHER_S, "a breather never drops below the minimum")
	assert_lte(hard_duration, easy_duration + IntensityCurve.EPSILON,
		"higher difficulty shortens breathers")


func test_curve_is_deterministic() -> void:
	for seed in SEEDS:
		var a := IntensityCurve.plan(SECTOR_S, 0.4, _rng(seed))
		var b := IntensityCurve.plan(SECTOR_S, 0.4, _rng(seed))
		assert_eq(a, b, "seed %d rebuilds the same plan" % seed)
	var plan := IntensityCurve.plan(SECTOR_S, 0.4, _rng(31))
	assert_almost_eq(IntensityCurve.sample(plan, 10.0),
		IntensityCurve.sample(plan, 10.0), 0.0)
	assert_almost_eq(IntensityCurve.sample(plan, SECTOR_S * 0.5),
		IntensityCurve.sample(IntensityCurve.plan(SECTOR_S, 0.4, _rng(31)), SECTOR_S * 0.5),
		0.0, "the same plan samples the same value")


func test_ends_with_boss_lead() -> void:
	for diff in DIFFICULTIES:
		var plan := IntensityCurve.plan(SECTOR_S, diff, _rng(11))
		assert_gt(plan.size(), 0, "the planner emits beats")
		var last: Dictionary = plan[plan.size() - 1]
		assert_eq(String(last["kind"]), IntensityCurve.KIND_BOSS_LEAD,
			"the last beat is the boss lead")
		assert_almost_eq(float(last["t"]), SECTOR_S - IntensityCurve.BOSS_LEAD_S, 0.001,
			"the boss lead begins BOSS_LEAD_S before the end")
		assert_lte(float(last["intensity"]), IntensityCurve.BREATHER_MAX,
			"the boss lead is calm")

		var leads := _of_kind(plan, IntensityCurve.KIND_BOSS_LEAD)
		assert_eq(leads.size(), 1, "there is exactly one boss lead")
		for i in range(plan.size()):
			if String(plan[i]["kind"]) == IntensityCurve.KIND_BOSS_LEAD:
				assert_eq(i, plan.size() - 1, "the boss lead is the final beat")

		var lead_start := SECTOR_S - IntensityCurve.BOSS_LEAD_S
		for step in range(11):
			var t := lead_start + IntensityCurve.BOSS_LEAD_S * float(step) / 10.0
			assert_lte(IntensityCurve.sample(plan, t),
				IntensityCurve.BREATHER_MAX + IntensityCurve.EPSILON,
				"the final BOSS_LEAD_S stays calm at t=%.2f" % t)
		assert_lte(IntensityCurve.sample(plan, SECTOR_S * 3.0),
			IntensityCurve.BREATHER_MAX + IntensityCurve.EPSILON,
			"intensity holds calm past the sector end")


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _of_kind(plan: Array, kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for beat_any in plan:
		var beat: Dictionary = beat_any
		if String(beat["kind"]) == kind:
			out.append(beat)
	return out


func _first_of_kind(plan: Array, kind: String) -> Dictionary:
	for beat_any in plan:
		var beat: Dictionary = beat_any
		if String(beat["kind"]) == kind:
			return beat
	return {}


func _first_breather_duration(plan: Array) -> float:
	for i in range(plan.size() - 1):
		var beat: Dictionary = plan[i]
		if String(beat["kind"]) == IntensityCurve.KIND_BREATHER:
			var after: Dictionary = plan[i + 1]
			return float(after["t"]) - float(beat["t"])
	return -1.0
