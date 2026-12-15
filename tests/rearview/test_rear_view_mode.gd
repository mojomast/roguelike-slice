extends GutTest

const MODE_SCENE = preload("res://src/rearview/rear_view_mode.tscn")
const SNAPSHOT_SCRIPT = preload("res://src/rearview/run_snapshot.gd")
const DT: float = RailSpace.FIXED_DT


func _authoritative_state() -> Dictionary:
	return {
		"schema_version": SNAPSHOT_SCRIPT.SCHEMA_VERSION,
		"transaction_id": "rear-mode-contract",
		"sector_id": &"level_1",
		"simulation_tick": 900,
		"authoritative_time": 15.0,
		"weapon_slots": [
			{"id": &"speed", "level": 2, "weapon_id": &"standard", "charge": 0.0},
			{"id": &"laser", "level": 3, "weapon_id": &"rail", "charge": 0.7},
		],
		"fusion": {
			"essences": [&"burn", &"pierce", &"burn"],
			"active_recipe": &"sun_lance",
			"layers": [{"id": &"orbit", "stacks": 2, "timer": 0.5}],
		},
		"health": {"lives": 3, "current": 12, "shield": 2, "alive": true, "respawn": 0.0},
		"score": {"total": 5000, "chain": 4, "multiplier": 1.5, "unbanked_mode_score": 0},
		"inventory": {
			"capsules": 2,
			"cursor": 1,
			"upgrades": [{"id": &"rail_driver", "stacks": 1}],
			"scrap": 42,
		},
		"persistent_modifiers": {
			"rules": {"damage_mult": 1.25, "option_cap": 3},
			"pressure": 1,
			"difficulty": &"normal",
		},
		"run_seed": 112233,
		"cooldowns": {"slots": {"speed": 0.0, "laser": 0.35}, "dash": 0.2, "parry": 0.0},
		"music_position": 12.75,
	}


func _make_mode() -> RearViewMode:
	return add_child_autofree(MODE_SCENE.instantiate()) as RearViewMode


func test_mode_runs_headless_and_is_deterministic() -> void:
	var first: RearViewMode = _make_mode()
	var second: RearViewMode = _make_mode()
	assert_true(first.begin(SNAPSHOT_SCRIPT.new(_authoritative_state()), 445566, 30.0))
	assert_true(second.begin(SNAPSHOT_SCRIPT.new(_authoritative_state()), 445566, 30.0))
	assert_eq(DisplayServer.get_name(), "headless")
	assert_not_null(first.presenter)
	assert_false(first.presenter.is_render_enabled(), "the presenter creates no GPU work in headless tests")
	assert_false(first.presenter.is_hybrid(), "headless always uses the no-op path")
	var initial_rail: Dictionary = first.rail_space.snapshot()

	for tick_index in 600:
		var intent := Vector2(sin(float(tick_index) * 0.031) * 0.65, cos(float(tick_index) * 0.023) * 0.55)
		first.set_intent(intent)
		second.set_intent(intent)
		assert_true(first.step(DT))
		assert_true(second.step(DT))
		if tick_index % 60 == 59:
			assert_eq(first.simulation_state(), second.simulation_state(),
				"same seed and intents match at fixed tick %s" % (tick_index + 1))

	assert_eq(first.simulation_state(), second.simulation_state())
	assert_ne(first.rail_space.snapshot(), initial_rail, "seeded placeholders moved through logical depth")
	assert_gt(first.current_score(), 5000, "the deterministic section awarded score")
	assert_ne(first.player_position, Vector3(0.0, 0.0, RearViewMode.PLAYER_DEPTH), "x/y intent moved the ship")
	assert_true(Rect2(Vector2.ZERO, RearViewMode.VIEWPORT_SIZE).has_point(first.reticle_screen_position()),
		"the aim reticle has a visible projected position")
	var before_invalid: Dictionary = first.simulation_state()
	assert_false(first.step(0.016), "non-fixed steps are rejected")
	assert_eq(first.simulation_state(), before_invalid, "a rejected step advances neither RNG nor simulation")


func test_section_ends_and_returns_state_unchanged_except_score_and_health() -> void:
	var mode: RearViewMode = _make_mode()
	var source: Dictionary = _authoritative_state()
	var snapshot := SNAPSHOT_SCRIPT.new(source)
	var returned: Array[Dictionary] = []
	var completions: Array[int] = []
	mode.rear_view_returned.connect(func(result: Dictionary) -> void: returned.append(result))
	mode.section_finished.connect(func() -> void: completions.append(1))
	assert_true(mode.begin(snapshot, 778899, RearViewMode.MIN_DURATION_S))

	var ticks: int = 0
	var max_ticks: int = int(ceil((RearViewMode.MIN_DURATION_S + 3.0) * 60.0))
	while not mode.is_finished() and ticks < max_ticks:
		mode.set_intent(Vector2.ZERO)
		assert_true(mode.step(DT))
		ticks += 1

	assert_true(mode.is_finished(), "the section enters and exits within the bounded tick budget")
	assert_eq(mode.transition.phase, RearTransition.Phase.DONE)
	assert_almost_eq(mode.elapsed, RearViewMode.MIN_DURATION_S, 0.00001)
	assert_eq(completions.size(), 1, "completion is announced once")
	assert_false(mode.step(DT), "a finished section cannot advance")
	var result: Variant = mode.finish()
	assert_not_null(result)
	assert_true(result is Dictionary)
	assert_eq(returned.size(), 1, "the result signal is emitted once")
	assert_null(mode.finish(), "the snapshot result cannot be returned twice")
	assert_eq(returned.size(), 1)

	var result_score: Dictionary = result["score"]
	var source_score: Dictionary = source["score"]
	assert_gt(int(result_score["total"]), int(source_score["total"]), "section score is a deliberate mutation")
	var expected: Dictionary = source.duplicate(true)
	var actual: Dictionary = result.duplicate(true)
	expected.erase("score")
	expected.erase("health")
	actual.erase("score")
	actual.erase("health")
	assert_eq(actual, expected,
		"weapons, fusion, inventory, modifiers, seed, cooldowns, music and identity return byte-for-byte equal")
	assert_eq(result["weapon_slots"], source["weapon_slots"])
	assert_eq(result["fusion"], source["fusion"])
	assert_eq(result["inventory"], source["inventory"])
	assert_eq(result["persistent_modifiers"], source["persistent_modifiers"])
	assert_eq(result["cooldowns"], source["cooldowns"])
	assert_eq(result["music_position"], source["music_position"])
	assert_eq(result["run_seed"], source["run_seed"])
