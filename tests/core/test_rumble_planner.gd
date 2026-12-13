extends GutTest
## RumblePlanner mixes controller-rumble requests without touching Input.
## Tests cover priority overriding, expiry/pruning, the intensity setting and
## the named presets.

const EPS := 0.0001
const PRESET_NAMES: Array[StringName] = [&"hit", &"bomb", &"boss_death", &"pickup"]


func _planner() -> RumblePlanner:
	return RumblePlanner.new()


func test_strongest_request_wins() -> void:
	var planner := _planner()
	planner.request(0.0, 0.2, 0.1, 10.0, 0)
	planner.request(0.0, 0.9, 0.8, 10.0, 2)
	# A higher priority overrides the lower one entirely, per motor.
	var high := planner.sample(0.5)
	assert_almost_eq(high["weak"], 0.9, EPS)
	assert_almost_eq(high["strong"], 0.8, EPS)

	# Equal priority mixes by taking the max of each motor independently.
	planner.request(0.0, 0.3, 1.0, 10.0, 2)
	var mixed := planner.sample(0.5)
	assert_almost_eq(mixed["weak"], 0.9, EPS, "weak keeps the larger equal-priority value")
	assert_almost_eq(mixed["strong"], 1.0, EPS, "strong takes the larger equal-priority value")

	# The lower-priority request never leaks through while the high one lives.
	assert_almost_eq(high["weak"], 0.9, EPS)


func test_requests_expire() -> void:
	var planner := _planner()
	planner.request(0.0, 0.6, 0.7, 0.5, 0)
	var during := planner.sample(0.25)
	assert_almost_eq(during["weak"], 0.6, EPS)
	assert_almost_eq(during["strong"], 0.7, EPS)

	var after := planner.sample(0.75)
	assert_almost_eq(after["weak"], 0.0, EPS, "expired request contributes no weak motor")
	assert_almost_eq(after["strong"], 0.0, EPS, "expired request contributes no strong motor")

	# Prune drops the expired request outright, so it cannot resurface.
	planner.prune(5.0)
	assert_eq(planner.request_count(), 0, "prune removes every expired request")
	assert_almost_eq(planner.sample(0.1)["weak"], 0.0, EPS)


func test_rumble_disabled_or_scaled_by_setting() -> void:
	var planner := _planner()
	planner.request(0.0, 0.8, 1.0, 10.0, 0)

	planner.set_intensity(0.0)
	var off := planner.sample(0.5)
	assert_almost_eq(off["weak"], 0.0, EPS, "intensity 0 disables the weak motor")
	assert_almost_eq(off["strong"], 0.0, EPS, "intensity 0 disables the strong motor")

	planner.set_intensity(0.5)
	var half := planner.sample(0.5)
	assert_almost_eq(half["weak"], 0.4, EPS, "half intensity scales the weak motor")
	assert_almost_eq(half["strong"], 0.5, EPS, "half intensity scales the strong motor")

	planner.set_intensity(2.0)
	var full := planner.sample(0.5)
	assert_almost_eq(full["weak"], 0.8, EPS, "intensity clamps to 1")
	assert_almost_eq(full["strong"], 1.0, EPS)


func test_presets_exist_and_play() -> void:
	var planner := _planner()
	for name in PRESET_NAMES:
		assert_true(RumblePlanner.PRESETS.has(name), "%s preset exists" % name)
		assert_true(planner.play_preset(0.0, name), "%s preset plays" % name)

	# Each preset produces its own strengths at trigger time.
	for name in PRESET_NAMES:
		var fresh := _planner()
		fresh.play_preset(0.0, name)
		var live := fresh.sample(0.0)
		var spec: Dictionary = RumblePlanner.PRESETS[name]
		assert_almost_eq(live["weak"], float(spec["weak"]), EPS, "%s weak strength" % name)
		assert_almost_eq(live["strong"], float(spec["strong"]), EPS, "%s strong strength" % name)

	# Presets stop after their duration, and unknown names are rejected.
	var bomb := _planner()
	bomb.play_preset(0.0, &"bomb")
	assert_almost_eq(bomb.sample(10.0)["strong"], 0.0, EPS, "preset expires")
	assert_false(bomb.play_preset(0.0, &"not_a_preset"), "unknown preset is ignored")
