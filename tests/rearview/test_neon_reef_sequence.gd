extends GutTest

var planner := NeonReefSequence.new()


func test_timeline_and_spawns_are_ordered_and_bounded() -> void:
	var plan := planner.plan(42)
	assert_between(float(plan.duration_seconds), 30.0, 60.0)
	var cursor := 0
	var by_id := {}
	for beat: Dictionary in plan.beats:
		assert_eq(beat.start_tick, cursor)
		assert_gt(beat.end_tick, cursor)
		assert_false(by_id.has(beat.id))
		by_id[beat.id] = beat
		cursor = beat.end_tick
	assert_eq(cursor, plan.duration_ticks)
	assert_eq(cursor / 60.0, plan.duration_seconds)
	var last := -1
	for spawn: Dictionary in plan.spawns:
		var beat: Dictionary = by_id[spawn.beat_id]
		assert_gte(spawn.tick, last)
		assert_between(spawn.tick, beat.start_tick, beat.end_tick - 1)
		assert_lte(absf(spawn.x), 1.0)
		assert_lte(absf(spawn.y), 1.0)
		last = spawn.tick


func test_three_formations_and_slalom() -> void:
	var plan := planner.plan(55)
	var formations := 0
	var runs := 0
	for beat: Dictionary in plan.beats:
		var units: Array = plan.spawns.filter(func(s: Dictionary) -> bool: return s.beat_id == beat.id)
		if beat.kind == "formation":
			formations += 1
			assert_gte(units.size(), 3)
			assert_true(units.any(func(s: Dictionary) -> bool: return s.x > 0))
			assert_true(units.any(func(s: Dictionary) -> bool: return s.x < 0))
		elif beat.kind == "obstacle_run":
			runs += 1
			assert_true(units.any(func(s: Dictionary) -> bool: return s.unit == "obstacle_pylon"))
			assert_true(units.any(func(s: Dictionary) -> bool: return s.unit == "obstacle_gate"))
	assert_eq(formations, 3)
	assert_eq(runs, 1)


func test_reflectable_impact_precedes_clear_charge_window() -> void:
	var plan := planner.plan(7)
	var windows := {}
	for beat: Dictionary in plan.beats:
		for window: Dictionary in beat.get("windows", []):
			assert_gte(window.start_tick, beat.start_tick)
			assert_lte(window.end_tick, beat.end_tick)
			windows[window.action] = window
	var shots: Array = plan.spawns.filter(func(s: Dictionary) -> bool: return s.unit == "shot_reflectable")
	assert_eq(shots.size(), 1)
	assert_lt(shots[0].tick, shots[0].impact_tick)
	assert_between(shots[0].impact_tick, windows.reflect.start_tick, windows.reflect.end_tick - 1)
	assert_gte(windows.charge.start_tick, windows.reflect.end_tick)
	assert_gte(windows.charge.end_tick - windows.charge.start_tick, 120)
	for spawn: Dictionary in plan.spawns:
		assert_false(spawn.tick >= windows.charge.start_tick and spawn.tick < windows.charge.end_tick)


func test_fork_resolves_exclusively_and_rejoins_for_guardian() -> void:
	var preview := planner.plan(42)
	assert_eq(preview.route_options.size(), 2)
	assert_ne(preview.route_options[0].side, preview.route_options[1].side)
	assert_ne(preview.route_options[0].id, preview.route_options[1].id)
	var forks: Array = preview.beats.filter(func(b: Dictionary) -> bool: return b.kind == "route_choice")
	assert_eq(forks.size(), 1)
	assert_true(planner.plan(42, "missing").is_empty())
	for option: Dictionary in preview.route_options:
		var resolved := planner.plan(42, option.id)
		var branch: Array = resolved.spawns.filter(func(s: Dictionary) -> bool: return s.has("route"))
		assert_gt(branch.size(), 0)
		for spawn: Dictionary in branch:
			assert_eq(spawn.route, option.id)
			assert_gte(spawn.tick, forks[0].end_tick)
		assert_eq(resolved.beats.back().kind, "miniboss")
		assert_eq(resolved.spawns.back().unit, "reef_guardian")
		assert_eq(resolved.spawns.back(), preview.spawns.back())


func test_seed_replay_and_mutation_isolation() -> void:
	var original := planner.plan(19)
	var expected := original.duplicate(true)
	original.route_options[0].id = "changed"
	original.spawns.clear()
	assert_eq(planner.plan(19), expected)
	assert_eq(NeonReefSequence.new().plan(19), expected)
	var varied := false
	for run_seed in 16:
		if planner.plan(run_seed).spawns != expected.spawns:
			varied = true
	assert_true(varied)
