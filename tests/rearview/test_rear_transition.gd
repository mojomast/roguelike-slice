extends GutTest

const TRANSITION_SCRIPT = preload("res://src/rearview/rear_transition.gd")
const DT: float = 1.0 / 60.0


func _advance_until_phase(transition: RearTransition, target: RearTransition.Phase, max_ticks: int = 240) -> void:
	for tick_index in max_ticks:
		if transition.phase == target:
			return
		transition.tick(DT)
	assert_eq(transition.phase, target, "phase %s is reached within %s ticks" % [target, max_ticks])


func _advance_seconds(transition: RearTransition, seconds: float) -> void:
	var ticks: int = int(ceil(seconds / DT))
	for tick_index in ticks:
		transition.tick(DT)


func test_control_authority_transfers_exactly_once_each_way() -> void:
	var transition: RearTransition = TRANSITION_SCRIPT.new()
	var events: Array[bool] = []
	transition.control_authority_changed.connect(func(rear_active: bool) -> void: events.append(rear_active))
	assert_true(transition.start())
	assert_false(transition.start(), "a live transition cannot be restarted")
	_advance_seconds(transition, RearTransition.ENTER_DURATION_S * 0.5)
	assert_eq(events, [], "authority stays with the horizontal mode until ENTER completes")
	assert_false(transition.rear_control_active)
	_advance_until_phase(transition, RearTransition.Phase.ACTIVE)
	assert_eq(events, [true], "rear authority is acquired once at the end of ENTER")
	assert_true(transition.rear_control_active)
	assert_eq(transition.enter_authority_count, 1)
	assert_eq(transition.exit_authority_count, 0)
	assert_almost_eq(transition.camera_blend, 1.0, 0.000001)
	_advance_seconds(transition, 0.5)
	assert_eq(events, [true], "ACTIVE ticks do not repeat the acquisition")

	assert_true(transition.request_exit())
	assert_false(transition.request_exit(), "duplicate exit requests do nothing")
	_advance_seconds(transition, RearTransition.EXIT_DURATION_S * 0.5)
	assert_eq(events, [true], "rear authority remains owner throughout EXIT")
	_advance_until_phase(transition, RearTransition.Phase.DONE)
	assert_eq(events, [true, false], "horizontal authority is restored once at the end of EXIT")
	assert_false(transition.rear_control_active)
	assert_eq(transition.enter_authority_count, 1)
	assert_eq(transition.exit_authority_count, 1)
	assert_almost_eq(transition.camera_blend, 0.0, 0.000001)
	_advance_seconds(transition, 1.0)
	assert_eq(events, [true, false], "DONE ticks never emit another transfer")


func test_player_is_invulnerable_during_transitions() -> void:
	var transition: RearTransition = TRANSITION_SCRIPT.new()
	assert_false(transition.is_invulnerable(), "IDLE has no transition protection")
	transition.start()
	assert_true(transition.is_invulnerable(), "ENTER protects from its first tick")
	_advance_seconds(transition, RearTransition.ENTER_DURATION_S * 0.5)
	assert_true(transition.is_invulnerable())
	_advance_until_phase(transition, RearTransition.Phase.ACTIVE)
	assert_true(transition.is_invulnerable(), "ENTER leaves a short ACTIVE grace")
	_advance_seconds(transition, RearTransition.INVULNERABILITY_GRACE_S + DT * 2.0)
	assert_false(transition.is_invulnerable(), "ordinary ACTIVE play is vulnerable after grace")
	transition.request_exit()
	assert_true(transition.is_invulnerable(), "EXIT protects from its first tick")
	_advance_seconds(transition, RearTransition.EXIT_DURATION_S * 0.5)
	assert_true(transition.is_invulnerable())
	_advance_until_phase(transition, RearTransition.Phase.DONE)
	assert_true(transition.is_invulnerable(), "protection includes the post-EXIT grace")
	_advance_seconds(transition, RearTransition.INVULNERABILITY_GRACE_S + DT * 2.0)
	assert_false(transition.is_invulnerable(), "grace expires after the camera has settled")


func test_reduced_motion_uses_simplified_transition() -> void:
	var normal: RearTransition = TRANSITION_SCRIPT.new()
	var reduced: RearTransition = TRANSITION_SCRIPT.new()
	normal.start(false)
	reduced.start(true)
	assert_false(normal.is_simplified_transition())
	assert_true(reduced.is_simplified_transition())
	assert_eq(normal.transition_style(), &"camera_blend")
	assert_eq(reduced.transition_style(), &"crossfade")
	assert_lt(reduced.phase_duration(), normal.phase_duration(), "reduced ENTER is a short crossfade")
	normal.set_ship_input(Vector2(1.0, 0.0))
	reduced.set_ship_input(Vector2(1.0, 0.0))
	assert_eq(normal.bank_pose, &"ship_bank_right")
	assert_eq(reduced.bank_pose, &"ship_rear", "reduced motion suppresses bank animation")
	_advance_seconds(reduced, RearTransition.REDUCED_ENTER_DURATION_S + DT)
	assert_eq(reduced.phase, RearTransition.Phase.ACTIVE)
	assert_eq(normal.phase, RearTransition.Phase.ENTER, "the full camera move is still running")
	reduced.request_exit()
	assert_lt(reduced.phase_duration(), RearTransition.EXIT_DURATION_S, "reduced EXIT is also shortened")
	_advance_until_phase(reduced, RearTransition.Phase.DONE, 30)
	assert_eq(reduced.camera_blend, 0.0)
	assert_eq(reduced.exit_authority_count, 1, "the simplified path preserves authority semantics")
