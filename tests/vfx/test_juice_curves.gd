extends GutTest

const DT := 1.0 / 60.0


func test_hitstop_scales_with_damage_and_caps() -> void:
	assert_eq(JuiceCurves.hitstop_seconds(0.0, false, false), 0.0, "no damage means no freeze")
	var light := JuiceCurves.hitstop_seconds(10.0, false, false)
	var heavy := JuiceCurves.hitstop_seconds(50.0, false, false)
	assert_gt(heavy, light, "more damage freezes longer")
	var crit := JuiceCurves.hitstop_seconds(10.0, true, false)
	assert_gt(crit, light, "a crit freezes longer than a normal hit")
	var massive := JuiceCurves.hitstop_seconds(100000.0, true, false)
	assert_almost_eq(massive, JuiceCurves.MAX_HITSTOP_S, 0.000001, "hit-stop is capped by MAX_HITSTOP_S")
	assert_lte(massive, JuiceCurves.MAX_HITSTOP_S, "hit-stop never exceeds the cap")


func test_screenshake_decays_to_zero() -> void:
	var trauma := 1.0
	var last_amplitude := JuiceCurves.shake_amplitude(trauma, false)
	assert_gt(last_amplitude, 0.0, "full trauma shakes")
	var elapsed := 0.0
	while trauma > 0.0 and elapsed < 5.0:
		var offset := JuiceCurves.shake_offset(trauma, elapsed, 7, false)
		assert_lte(offset.length(), last_amplitude * sqrt(2.0) + 0.000001,
			"offset stays within the amplitude envelope")
		trauma = JuiceCurves.decay_trauma(trauma, DT, false)
		elapsed += DT
		var amplitude := JuiceCurves.shake_amplitude(trauma, false)
		assert_lte(amplitude, last_amplitude + 0.000001, "amplitude never grows while decaying")
		last_amplitude = amplitude
	assert_eq(trauma, 0.0, "trauma decays all the way to zero")
	assert_eq(JuiceCurves.shake_amplitude(trauma, false), 0.0, "zero trauma has zero amplitude")
	assert_eq(JuiceCurves.shake_offset(trauma, elapsed, 7, false), Vector2.ZERO, "zero trauma has zero offset")


func test_juice_respects_reduced_motion() -> void:
	var normal_hitstop := JuiceCurves.hitstop_seconds(25.0, true, false)
	var reduced_hitstop := JuiceCurves.hitstop_seconds(25.0, true, true)
	assert_gt(normal_hitstop, 0.0, "normal hit-stop is felt")
	assert_almost_eq(reduced_hitstop, 0.0, 0.000001, "reduced motion near-zeroes hit-stop")

	var normal_amplitude := JuiceCurves.shake_amplitude(1.0, false)
	var reduced_amplitude := JuiceCurves.shake_amplitude(1.0, true)
	assert_gt(normal_amplitude, 0.0, "normal shake is felt")
	assert_almost_eq(reduced_amplitude, 0.0, 0.000001, "reduced motion near-zeroes shake amplitude")

	var normal_offset := JuiceCurves.shake_offset(1.0, 0.5, 3, false)
	var reduced_offset := JuiceCurves.shake_offset(1.0, 0.5, 3, true)
	assert_gt(normal_offset.length(), 0.0, "normal offset moves the camera")
	assert_almost_eq(reduced_offset.length(), 0.0, 0.000001, "reduced motion near-zeroes shake offset")

	var normal_decay := JuiceCurves.decay_trauma(1.0, DT, false)
	var reduced_decay := JuiceCurves.decay_trauma(1.0, DT, true)
	assert_gt(normal_decay, 0.0, "normal trauma lingers a little")
	assert_almost_eq(reduced_decay, 0.0, 0.000001, "reduced motion suppresses residual trauma")


func test_shake_offset_is_deterministic() -> void:
	var samples: Array[float] = [0.0, 0.01, 0.25, 0.5, 1.0, 2.5, 7.0]
	for t in samples:
		var a := JuiceCurves.shake_offset(0.8, t, 42, false)
		var b := JuiceCurves.shake_offset(0.8, t, 42, false)
		assert_eq(a, b, "same trauma, time and seed give the same offset")
	var same_time := JuiceCurves.shake_offset(0.8, 3.0, 42, false)
	var other_seed := JuiceCurves.shake_offset(0.8, 3.0, 43, false)
	assert_ne(same_time, other_seed, "a different seed produces a different path")
	var moved := false
	for i in 8:
		if JuiceCurves.shake_offset(0.9, float(i) * 0.05, 99, false) != Vector2.ZERO:
			moved = true
	assert_true(moved, "shake offset is non-zero while trauma is active")
