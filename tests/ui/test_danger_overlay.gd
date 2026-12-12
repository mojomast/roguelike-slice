extends GutTest
## Player danger edges: red flash on shield hits and deaths, a heartbeat on
## the last life, and no flashing or pulsing under reduced motion.

var _prev_reduced_motion := false


func before_each() -> void:
	_prev_reduced_motion = Settings.instance().reduced_motion_enabled
	Settings.instance().reduced_motion_enabled = false


func after_each() -> void:
	Settings.instance().reduced_motion_enabled = _prev_reduced_motion


func _overlay() -> DangerOverlay:
	var o: DangerOverlay = add_child_autofree(DangerOverlay.new())
	o.set_process(false)
	return o


func test_death_flashes_the_edges_then_fades() -> void:
	var o := _overlay()
	EventBus.player_died.emit(Vector2(200, 300), 2)
	assert_eq(o.flash, DangerOverlay.DEATH_FLASH)
	assert_gt(o.flash_alpha(), 0.0)
	o.advance(DangerOverlay.FLASH_TIME + 0.01)
	assert_eq(o.flash, 0.0)


func test_shield_hit_flashes_softer_than_death() -> void:
	var o := _overlay()
	EventBus.shield_hit.emit(Vector2(200, 300))
	assert_gt(o.flash, 0.0)
	assert_lt(o.flash, DangerOverlay.DEATH_FLASH)


func test_last_life_heartbeat() -> void:
	var o := _overlay()
	EventBus.lives_changed.emit(2)
	assert_false(o.last_life)
	assert_eq(o.beat_alpha(), 0.0)
	EventBus.player_died.emit(Vector2.ZERO, 1)
	assert_true(o.last_life)
	var lo := 1.0
	var hi := 0.0
	for i in 30:
		o.advance(0.05)
		lo = minf(lo, o.beat_alpha())
		hi = maxf(hi, o.beat_alpha())
	assert_gt(hi - lo, 0.03, "the heartbeat pulses")
	assert_lte(hi, DangerOverlay.BEAT_MAX_ALPHA + 0.0001, "and stays low alpha")
	EventBus.lives_changed.emit(2)
	assert_eq(o.beat_alpha(), 0.0, "an extra ship stops the heartbeat")


func test_game_over_and_new_run_stop_the_heartbeat() -> void:
	var o := _overlay()
	EventBus.lives_changed.emit(1)
	assert_true(o.last_life)
	EventBus.player_died.emit(Vector2.ZERO, 0)
	assert_false(o.last_life)
	EventBus.lives_changed.emit(1)
	EventBus.run_started.emit(3)
	assert_false(o.last_life)


func test_reduced_motion_has_no_flash_and_a_steady_warning() -> void:
	Settings.instance().reduced_motion_enabled = true
	var o := _overlay()
	EventBus.player_died.emit(Vector2.ZERO, 1)
	assert_eq(o.flash, 0.0, "no flash")
	assert_true(o.last_life)
	var a := o.beat_alpha()
	assert_gt(a, 0.0, "last life still reads")
	for i in 20:
		o.advance(0.05)
		assert_eq(o.beat_alpha(), a, "no pulsing")


func test_heartbeat_shape_has_two_thumps() -> void:
	var p := DangerOverlay.BEAT_PERIOD
	assert_almost_eq(DangerOverlay.heartbeat(p * 0.06), 1.0, 0.001, "lub")
	assert_gt(DangerOverlay.heartbeat(p * 0.26), 0.3, "dub")
	assert_almost_eq(DangerOverlay.heartbeat(p * 0.7), 0.0, 0.001, "rest")
