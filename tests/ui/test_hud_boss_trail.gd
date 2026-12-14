extends GutTest


func _hud() -> Hud:
	return add_child_autofree(Hud.new()) as Hud


func test_trail_rect_scales_with_fraction() -> void:
	var bar := Rect2(40.0, 20.0, 200.0, 12.0)
	var full := Hud.trail_rect(bar, 1.0)
	assert_almost_eq(full.position.x, bar.position.x, 0.0001)
	assert_almost_eq(full.position.y, bar.position.y, 0.0001)
	assert_almost_eq(full.size.x, bar.size.x, 0.0001)
	assert_almost_eq(full.size.y, bar.size.y, 0.0001)
	var half := Hud.trail_rect(bar, 0.5)
	assert_almost_eq(half.position.x, bar.position.x, 0.0001)
	assert_almost_eq(half.size.x, bar.size.x * 0.5, 0.0001)
	var empty := Hud.trail_rect(bar, 0.0)
	assert_almost_eq(empty.size.x, 0.0, 0.0001)
	# Out-of-range fractions stay inside the bar.
	assert_almost_eq(Hud.trail_rect(bar, 1.5).size.x, bar.size.x, 0.0001)
	assert_almost_eq(Hud.trail_rect(bar, -0.5).size.x, 0.0, 0.0001)


func test_trail_lags_behind_a_hit() -> void:
	var hud := _hud()
	EventBus.boss_spawned.emit("Core Warden")
	EventBus.boss_health_changed.emit(0.5)
	var model: BossBarModel = hud.get("_boss_model")
	assert_almost_eq(float(hud.get("_boss_frac")), 0.5, 0.001)
	var now := float(hud.get("_boss_clock"))
	# Right after the hit the trail holds its pre-hit fraction, above the fill.
	assert_almost_eq(model.trail_fraction(now), 1.0, 0.0001)
	assert_gt(model.trail_fraction(now), model.fraction())
	# Past the hold it eases down but stays above the live fraction.
	hud._process(BossBarModel.TRAIL_HOLD_S + 0.25)
	now = float(hud.get("_boss_clock"))
	var eased := model.trail_fraction(now)
	assert_lt(eased, 1.0)
	assert_gt(eased, model.fraction())
	# Long after the hit the trail catches up with the fill.
	hud._process(10.0)
	now = float(hud.get("_boss_clock"))
	assert_almost_eq(model.trail_fraction(now), 0.5, 0.0001)
	# Hiding the bar resets the trail for the next boss.
	EventBus.boss_defeated.emit("Core Warden", Vector2.ZERO)
	assert_almost_eq(model.trail_fraction(float(hud.get("_boss_clock"))), 1.0, 0.0001)
