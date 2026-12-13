extends GutTest


func test_kills_build_combo_and_multiplier() -> void:
	var meter := ComboMeter.new()
	assert_eq(meter.register_kill(0.0, 100), 100, "first kill pays base points")
	assert_eq(meter.combo, 1)
	assert_eq(meter.register_kill(0.5, 100), 100, "second kill is still on the first tier")
	assert_eq(meter.combo, 2)
	assert_eq(meter.register_kill(1.0, 100), 100)
	assert_eq(meter.register_kill(1.5, 100), 100)
	assert_eq(meter.register_kill(2.0, 100), 150, "fifth kill reaches the 1.5x tier")
	assert_eq(meter.combo, 5)
	assert_eq(meter.best_combo(), 5)
	assert_almost_eq(meter.multiplier_for(5), 1.5, 0.001)
	assert_almost_eq(meter.multiplier_for(1), 1.0, 0.001)


func test_combo_decays_after_idle_window() -> void:
	var meter := ComboMeter.new()
	meter.register_kill(0.0, 100)
	meter.register_kill(1.0, 100)
	assert_eq(meter.combo, 2)
	meter.tick(ComboMeter.IDLE_WINDOW_S - 0.1)
	assert_eq(meter.combo, 2, "streak survives inside the idle window")
	meter.tick(ComboMeter.IDLE_WINDOW_S + 1.0)
	assert_eq(meter.combo, 0, "streak expires after the idle window")
	assert_eq(meter.best_combo(), 2, "best combo is remembered after decay")
	var paid := meter.register_kill(ComboMeter.IDLE_WINDOW_S + 2.0, 100)
	assert_eq(paid, 100, "a kill after decay restarts at the first tier")
	assert_eq(meter.combo, 1)


func test_hit_taken_breaks_combo() -> void:
	var meter := ComboMeter.new()
	for i in 6:
		meter.register_kill(float(i) * 0.1, 100)
	assert_eq(meter.combo, 6)
	assert_almost_eq(meter.multiplier_for(meter.combo), 1.5, 0.001)
	meter.register_hit_taken()
	assert_eq(meter.combo, 0, "taking a hit breaks the streak")
	assert_almost_eq(meter.multiplier_for(meter.combo), 1.0, 0.001)
	assert_eq(meter.best_combo(), 6, "best combo survives the break")
	assert_eq(meter.register_kill(1.0, 100), 100, "next kill starts a fresh streak")
	assert_eq(meter.combo, 1)


func test_multiplier_is_capped() -> void:
	var meter := ComboMeter.new()
	assert_almost_eq(meter.multiplier_for(ComboMeter.TIER_KILLS[-1]), ComboMeter.MAX_MULT, 0.001)
	assert_almost_eq(meter.multiplier_for(1000), ComboMeter.MAX_MULT, 0.001)
	for i in 60:
		meter.register_kill(float(i) * 0.05, 100)
	assert_eq(meter.combo, 60)
	assert_almost_eq(meter.multiplier_for(meter.combo), ComboMeter.MAX_MULT, 0.001)
	assert_eq(meter.register_kill(3.0, 100), int(round(100.0 * ComboMeter.MAX_MULT)))
