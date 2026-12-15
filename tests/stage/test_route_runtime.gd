extends GutTest

const ROUTE_PATH := "res://data/routes/neon_reef_fork_a.tres"
const TRACK_PATH := "res://data/levels/tracks/level_1_track.tres"
const BASE_SPEED := 90.0
const DT := 1.0 / 60.0


func _fixture(p_sector: int = 0) -> Dictionary:
	var level_track := load(TRACK_PATH) as LevelTrackDef
	var branch := load(ROUTE_PATH) as RouteBranchDef
	var track_runtime := TrackRuntime.new(level_track, BASE_SPEED)
	var route_runtime := RouteRuntime.new(branch, level_track, SeededRng.new(7331), p_sector)
	return {
		"track": level_track,
		"branch": branch,
		"track_runtime": track_runtime,
		"route_runtime": route_runtime,
	}


func _cross_trigger(track_runtime: TrackRuntime, route_runtime: RouteRuntime) -> void:
	track_runtime.distance = route_runtime.trigger_track_distance() - 1.0
	while track_runtime.distance < route_runtime.trigger_track_distance():
		track_runtime.step(DT)


func _branch_with_copied_options(source: RouteBranchDef) -> RouteBranchDef:
	var copy := RouteBranchDef.new()
	var options: Array[RouteOptionDef] = []
	for source_option in source.options:
		options.append(source_option.duplicate() as RouteOptionDef)
	copy.options = options
	return copy


func test_player_lane_at_trigger_selects_the_route_once() -> void:
	var fixture := _fixture()
	var branch := fixture.branch as RouteBranchDef
	var track_runtime := fixture.track_runtime as TrackRuntime
	var route_runtime := fixture.route_runtime as RouteRuntime
	var locked_ids: Array[StringName] = []
	route_runtime.option_locked.connect(func(option: RouteOptionDef) -> void:
		locked_ids.append(option.id))

	track_runtime.distance = route_runtime.trigger_track_distance() - 3.0
	track_runtime.step(DT)
	var state := route_runtime.step(track_runtime.distance, RouteRuntime.lane_center(0, 3))
	assert_false(state.choice_locked)
	assert_eq(state.preview_option_index, 0)
	state = route_runtime.step(track_runtime.distance, RouteRuntime.lane_center(2, 3))
	assert_false(state.choice_locked, "lane previews do not lock before the trigger")
	assert_eq(state.preview_option_index, 2, "the player can change lanes before the trigger")
	assert_true(locked_ids.is_empty())

	_cross_trigger(track_runtime, route_runtime)
	state = route_runtime.step(track_runtime.distance, RouteRuntime.lane_center(2, 3))
	assert_true(state.choice_locked)
	assert_true(state.choice_just_locked)
	assert_eq(locked_ids, [&"storm_conduit_reflection"] as Array[StringName])
	assert_eq(route_runtime.lock_count, 1)
	assert_eq(route_runtime.chosen_option, branch.options[2])
	assert_eq(state.option_id, &"storm_conduit_reflection")
	assert_eq(state.extra_layers, branch.options[2].extra_layers)
	assert_eq(state.enemy_set.size(), 2)
	assert_eq(state.enemy_set[0].enemy.id, &"sniper")
	assert_eq(state.enemy_set[1].enemy.id, &"lancer")
	assert_eq(state.rejoin_segment, branch.rejoin_segment)
	assert_same(route_runtime.consume_option_lock(), branch.options[2])
	assert_null(route_runtime.consume_option_lock(), "the polled lock event is consumed once")

	state = route_runtime.step(track_runtime.distance + 20.0, RouteRuntime.lane_center(0, 3))
	assert_eq(locked_ids.size(), 1, "crossing again does not emit another lock")
	assert_eq(route_runtime.lock_count, 1)
	assert_eq(state.option_id, &"storm_conduit_reflection", "later lane changes cannot alter the choice")
	assert_false(state.choice_just_locked)


func test_signage_shows_before_the_trigger_and_checkpoint_restores_choice() -> void:
	var fixture := _fixture(2)
	var level_track := fixture.track as LevelTrackDef
	var branch := fixture.branch as RouteBranchDef
	var track_runtime := fixture.track_runtime as TrackRuntime
	var route_runtime := fixture.route_runtime as RouteRuntime

	track_runtime.distance = route_runtime.signage_track_distance() - 3.0
	var state := route_runtime.step(track_runtime.distance, 360.0)
	assert_false(state.signage_visible)
	while track_runtime.distance < route_runtime.signage_track_distance():
		track_runtime.step(DT)
	state = route_runtime.step(track_runtime.distance, 360.0)
	assert_true(state.signage_visible)
	assert_lt(track_runtime.distance, route_runtime.trigger_track_distance())
	assert_false(state.choice_locked, "signage is only a preview")

	_cross_trigger(track_runtime, route_runtime)
	state = route_runtime.step(track_runtime.distance, RouteRuntime.lane_center(1, 3))
	assert_eq(state.option_id, &"maintenance_tunnel")
	var checkpoint := route_runtime.to_checkpoint()
	var restored := RouteRuntime.new(branch, level_track, SeededRng.new(99))
	var restored_locks: Array[StringName] = []
	restored.option_locked.connect(func(option: RouteOptionDef) -> void:
		restored_locks.append(option.id))
	assert_true(restored.from_checkpoint(checkpoint))
	assert_eq(restored.to_checkpoint(), checkpoint, "checkpoint round-trip preserves every runtime field")
	assert_true(restored.signage_visible)
	assert_true(restored.choice_locked)
	assert_eq(restored.chosen_option.id, &"maintenance_tunnel")
	assert_eq(restored.rejoin_segment(), branch.rejoin_segment)
	assert_eq(restored.sector, 2)

	state = restored.step(route_runtime.trigger_track_distance() + 512.0, RouteRuntime.lane_center(0, 3))
	assert_eq(state.option_id, &"maintenance_tunnel")
	assert_eq(restored.lock_count, 1)
	assert_true(restored_locks.is_empty(), "restoring a locked choice does not lock it again")
	assert_same(restored.consume_option_lock(), branch.options[1])
	assert_null(restored.consume_option_lock())


func test_branch_aware_autoplay_and_run_history_are_deterministic() -> void:
	var fixture_a := _fixture(3)
	var fixture_b := _fixture(3)
	var branch_a := fixture_a.branch as RouteBranchDef
	var branch_b := fixture_b.branch as RouteBranchDef
	var track_a := fixture_a.track_runtime as TrackRuntime
	var track_b := fixture_b.track_runtime as TrackRuntime
	var route_a := fixture_a.route_runtime as RouteRuntime
	var route_b := fixture_b.route_runtime as RouteRuntime
	var autoplay_a := RouteAutoplay.new(branch_a)
	var autoplay_b := RouteAutoplay.new(branch_b)

	assert_eq(autoplay_a.choose_option_index(), 0)
	assert_almost_eq(autoplay_a.target_lane_y(), RouteRuntime.lane_center(0, 3), 0.0001)
	assert_eq(autoplay_a.target_lane_y(), autoplay_b.target_lane_y())

	var aggressive_branch := _branch_with_copied_options(branch_a)
	aggressive_branch.options[0].reward_tag = &""
	aggressive_branch.options[1].reward_tag = &""
	aggressive_branch.options[2].objective_tag = &"elite_hunt"
	var aggressive := RouteAutoplay.new(aggressive_branch)
	assert_eq(aggressive.choose_option_index(&"aggressive"), 2)
	assert_almost_eq(aggressive.target_lane_y(&"aggressive"), RouteRuntime.lane_center(2, 3), 0.0001)

	var defensive_branch := _branch_with_copied_options(branch_a)
	defensive_branch.options[0].hazard_tag = &"gusts+lasers"
	defensive_branch.options[1].hazard_tag = &""
	defensive_branch.options[2].hazard_tag = &"reflection_laser"
	var defensive := RouteAutoplay.new(defensive_branch)
	assert_eq(defensive.choose_option_index(&"defensive"), 1)
	assert_almost_eq(defensive.target_lane_y(&"defensive"), RouteRuntime.lane_center(1, 3), 0.0001)

	_cross_trigger(track_a, route_a)
	_cross_trigger(track_b, route_b)
	var state_a := route_a.step(track_a.distance, autoplay_a.target_lane_y())
	var state_b := route_b.step(track_b.distance, autoplay_b.target_lane_y())
	assert_eq(state_a.option_id, &"upper_atmospheric")
	assert_eq(state_a.option_id, state_b.option_id)
	var history_a := route_a.to_history_entry()
	var history_b := route_b.to_history_entry()
	var expected := {
		"branch_id": &"neon_reef_fork_a",
		"option_id": &"upper_atmospheric",
		"sector": 3,
		"checkpoint_id": &"neon_reef_fork_a_checkpoint",
	}
	assert_eq(history_a, expected)
	assert_eq(history_b, expected)
	assert_eq(history_a, history_b)
	assert_eq(route_a.to_checkpoint(), route_b.to_checkpoint(), "identical seeded runs reach identical route progress")
