extends GutTest
## Chain fever edge glow: ramps with the score chain, pulses on milestones,
## fades fast when the chain drops, and never pulses under reduced motion.

var _prev_reduced_motion := false


func before_each() -> void:
	_prev_reduced_motion = Settings.instance().reduced_motion_enabled
	Settings.instance().reduced_motion_enabled = false


func after_each() -> void:
	Settings.instance().reduced_motion_enabled = _prev_reduced_motion


func _overlay() -> FeverOverlay:
	var o: FeverOverlay = add_child_autofree(FeverOverlay.new())
	o.set_process(false)
	return o


func _chain(n: int) -> void:
	EventBus.score_changed.emit(1000, 100, 1.0, n)


func test_no_fever_below_the_start_chain() -> void:
	var o := _overlay()
	_chain(FeverOverlay.START_CHAIN - 1)
	o.advance(2.0)
	assert_eq(o.intensity, 0.0)
	assert_eq(o.edge_alpha(), 0.0, "nothing drawn on a short chain")


func test_intensity_ramps_with_chain() -> void:
	var low := FeverOverlay.intensity_for(FeverOverlay.START_CHAIN)
	var mid := FeverOverlay.intensity_for(80)
	var peak := FeverOverlay.intensity_for(FeverOverlay.PEAK_CHAIN)
	assert_gt(low, 0.0)
	assert_gt(mid, low)
	assert_gt(peak, mid)
	assert_almost_eq(peak, 1.0, 0.0001)
	assert_almost_eq(FeverOverlay.intensity_for(400), 1.0, 0.0001, "caps at peak")


func test_displayed_intensity_follows_the_chain() -> void:
	var o := _overlay()
	_chain(60)
	o.advance(0.1)
	var early := o.intensity
	assert_gt(early, 0.0)
	assert_lt(early, o.target_intensity(), "eases in rather than snapping")
	o.advance(2.0)
	assert_almost_eq(o.intensity, FeverOverlay.intensity_for(60), 0.0001)
	_chain(160)
	o.advance(2.0)
	assert_almost_eq(o.intensity, 1.0, 0.0001)
	assert_gt(o.edge_alpha(), 0.0)


func test_alpha_stays_subtle() -> void:
	var o := _overlay()
	_chain(49)
	_chain(50)
	_chain(250)
	o.advance(2.0)
	o.pulse = 1.0
	assert_lte(o.edge_alpha(), 0.4, "even a pulsing peak stays low alpha")


func test_chain_drop_fades_out_quickly() -> void:
	var o := _overlay()
	_chain(120)
	o.advance(3.0)
	assert_gt(o.intensity, 0.5)
	_chain(0)
	assert_eq(o.target_intensity(), 0.0)
	o.advance(0.25)
	assert_eq(o.intensity, 0.0, "a broken chain clears within a quarter second")
	assert_eq(o.edge_alpha(), 0.0)


func test_milestones_pulse() -> void:
	var o := _overlay()
	_chain(49)
	assert_eq(o.pulse, 0.0)
	_chain(50)
	assert_eq(o.pulse, 1.0, "chain 50 pulses")
	o.advance(FeverOverlay.PULSE_TIME + 0.01)
	assert_eq(o.pulse, 0.0, "pulse decays")
	_chain(99)
	_chain(101)
	assert_eq(o.pulse, 1.0, "skipping past 100 still pulses")


func test_reduced_motion_disables_pulsing() -> void:
	Settings.instance().reduced_motion_enabled = true
	var o := _overlay()
	_chain(49)
	_chain(50)
	assert_eq(o.pulse, 0.0, "no milestone pulse")
	_chain(200)
	o.advance(3.0)
	assert_gt(o.intensity, 0.0, "the glow itself still shows")
	var a := o.edge_alpha()
	for i in 10:
		o.advance(0.07)
		assert_almost_eq(o.edge_alpha(), a, 0.00001, "no breathing at peak")


func test_breathes_at_peak_without_reduced_motion() -> void:
	var o := _overlay()
	_chain(200)
	o.advance(3.0)
	var lo := 1.0
	var hi := 0.0
	for i in 20:
		o.advance(0.05)
		lo = minf(lo, o.edge_alpha())
		hi = maxf(hi, o.edge_alpha())
	assert_gt(hi - lo, 0.005, "peak fever breathes")


func test_run_start_resets() -> void:
	var o := _overlay()
	_chain(120)
	o.advance(3.0)
	EventBus.run_started.emit(1)
	assert_eq(o.intensity, 0.0)
	assert_eq(o.chain, 0)


func test_hue_warms_from_gold_toward_cyan() -> void:
	assert_true(FeverOverlay.color_for(0.0).is_equal_approx(Palette.GOLD))
	assert_true(FeverOverlay.color_for(1.0).is_equal_approx(Palette.PLAYER))


func test_hud_adds_overlays_behind_its_widgets() -> void:
	var hud: Hud = add_child_autofree(Hud.new())
	assert_not_null(hud.fever)
	assert_not_null(hud.danger)
	assert_eq(hud.fever.get_parent(), hud)
	assert_true(hud.fever.show_behind_parent)
	assert_true(hud.danger.show_behind_parent)


func test_draws_edges_without_errors() -> void:
	var o := _overlay()
	_chain(49)
	_chain(150)
	o.advance(3.0)
	o.set_process(true)
	await wait_physics_frames(3)
	assert_gt(o.edge_alpha(), 0.0)
	var d: DangerOverlay = add_child_autofree(DangerOverlay.new())
	EventBus.player_died.emit(Vector2.ZERO, 1)
	await wait_physics_frames(3)
	assert_true(d.last_life)
