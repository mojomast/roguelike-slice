extends GutTest


func _model(max_hp: float = 100.0, segments: int = BossBarModel.SEGMENTS) -> BossBarModel:
	var model := BossBarModel.new()
	var thresholds: Array[float] = [0.6, 0.25]
	model.configure(max_hp, thresholds, segments)
	return model


func test_damage_trail_lags_then_catches_up() -> void:
	var model := _model()
	model.set_hp(100.0, 0.0)
	model.set_hp(50.0, 1.0)
	assert_almost_eq(model.fraction(), 0.5, 0.0001)
	# The trail keeps the pre-hit value while the hold window runs.
	assert_almost_eq(model.trail_fraction(1.1), 1.0, 0.0001)
	assert_almost_eq(model.trail_fraction(1.0 + BossBarModel.TRAIL_HOLD_S), 1.0, 0.0001)
	# Past the hold it eases toward the live fraction, not past it.
	var eased := model.trail_fraction(1.0 + BossBarModel.TRAIL_HOLD_S + 0.25)
	assert_almost_eq(eased, 1.0 - BossBarModel.TRAIL_RATE * 0.25, 0.0001)
	assert_lt(eased, 1.0)
	assert_gt(eased, model.fraction())
	# Long after the hit it has caught up and stays there.
	assert_almost_eq(model.trail_fraction(10.0), 0.5, 0.0001)
	assert_almost_eq(model.trail_fraction(20.0), 0.5, 0.0001)


func test_phase_markers_from_thresholds() -> void:
	var model := BossBarModel.new()
	var thresholds: Array[float] = [0.6, 0.25, 0.75]
	model.configure(200.0, thresholds)
	var markers := model.markers()
	assert_eq(markers.size(), thresholds.size())
	assert_almost_eq(markers[0], 0.25, 0.0001)
	assert_almost_eq(markers[1], 0.6, 0.0001)
	assert_almost_eq(markers[2], 0.75, 0.0001)
	# Out-of-range thresholds are clamped into the bar.
	var messy: Array[float] = [1.4, -0.2]
	model.configure(100.0, messy)
	var clamped := model.markers()
	assert_almost_eq(clamped[0], 0.0, 0.0001)
	assert_almost_eq(clamped[1], 1.0, 0.0001)
	# Damage does not move the break lines.
	model.set_hp(10.0, 3.0)
	assert_eq(model.markers().size(), 2)


func test_segments_and_fraction() -> void:
	var model := BossBarModel.new()
	var no_marks: Array[float] = []
	model.configure(200.0, no_marks, 4)
	model.set_hp(200.0, 0.0)
	assert_almost_eq(model.fraction(), 1.0, 0.0001)
	for i in 4:
		assert_almost_eq(model.segment_fill(i), 1.0, 0.0001)
	model.set_hp(150.0, 1.0)
	assert_almost_eq(model.fraction(), 0.75, 0.0001)
	assert_almost_eq(model.segment_fill(0), 1.0, 0.0001)
	assert_almost_eq(model.segment_fill(1), 1.0, 0.0001)
	assert_almost_eq(model.segment_fill(2), 1.0, 0.0001)
	assert_almost_eq(model.segment_fill(3), 0.0, 0.0001)
	model.set_hp(50.0, 2.0)
	assert_almost_eq(model.fraction(), 0.25, 0.0001)
	assert_almost_eq(model.segment_fill(0), 1.0, 0.0001)
	assert_almost_eq(model.segment_fill(1), 0.0, 0.0001)
	model.set_hp(25.0, 3.0)
	assert_almost_eq(model.fraction(), 0.125, 0.0001)
	assert_almost_eq(model.segment_fill(0), 0.5, 0.0001)
	assert_almost_eq(model.segment_fill(1), 0.0, 0.0001)
	# Indices outside the bar are empty.
	assert_almost_eq(model.segment_fill(-1), 0.0, 0.0001)
	assert_almost_eq(model.segment_fill(4), 0.0, 0.0001)
	# configure() defaults to the shipped segment count.
	model.configure(100.0, no_marks)
	assert_almost_eq(model.segment_fill(BossBarModel.SEGMENTS - 1), 1.0, 0.0001)
	assert_almost_eq(model.segment_fill(BossBarModel.SEGMENTS), 0.0, 0.0001)


func test_overheal_is_clamped() -> void:
	var model := BossBarModel.new()
	var no_marks: Array[float] = []
	model.configure(100.0, no_marks)
	model.set_hp(250.0, 1.0)
	assert_almost_eq(model.fraction(), 1.0, 0.0001)
	assert_almost_eq(model.trail_fraction(1.0), 1.0, 0.0001)
	assert_false(model.is_dead())
	for i in BossBarModel.SEGMENTS:
		assert_almost_eq(model.segment_fill(i), 1.0, 0.0001)
	model.set_hp(-50.0, 2.0)
	assert_almost_eq(model.fraction(), 0.0, 0.0001)
	assert_true(model.is_dead())
	for i in BossBarModel.SEGMENTS:
		assert_almost_eq(model.segment_fill(i), 0.0, 0.0001)
	assert_almost_eq(model.trail_fraction(5.0), 0.0, 0.0001)
