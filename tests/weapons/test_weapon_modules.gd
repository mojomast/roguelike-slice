extends GutTest
## WPN-20: standalone weapon logic modules. ChargeShotModel turns held time
## into a tiered release payload; HomingSteer caps turn rate and picks the
## nearest target in range. Neither is wired into WeaponDef/WeaponSystem.

# --- ChargeShotModel -------------------------------------------------------

func test_charge_tiers_and_release() -> void:
	var empty := ChargeShotModel.new()
	var zero := empty.release()
	assert_eq(zero["tier"], 0, "no charge releases tier 0")
	assert_eq(zero["pierce"], 0, "tier 0 does not pierce")
	assert_almost_eq(float(zero["damage_mult"]), 1.0, 0.0001, "tier 0 is unmodified")
	assert_almost_eq(float(zero["width_mult"]), 1.0, 0.0001, "tier 0 keeps base width")

	for tier in range(1, ChargeShotModel.TIERS.size()):
		var model := ChargeShotModel.new()
		model.hold(float(ChargeShotModel.TIER_THRESHOLDS_S[tier]))
		var shot := model.release()
		var row: Dictionary = ChargeShotModel.TIERS[tier] as Dictionary
		assert_eq(shot["tier"], tier, "threshold %d reaches tier %d" % [tier, tier])
		assert_almost_eq(float(shot["damage_mult"]), float(row["damage_mult"]), 0.0001,
			"tier %d damage comes from the table" % tier)
		assert_almost_eq(float(shot["width_mult"]), float(row["width_mult"]), 0.0001,
			"tier %d width comes from the table" % tier)
		assert_eq(shot["pierce"], row["pierce"], "tier %d pierce comes from the table" % tier)
		assert_false(model.is_charged(), "release resets the charge")

	var over := ChargeShotModel.new()
	over.hold(ChargeShotModel.MAX_CHARGE_S)
	assert_true(over.is_charged(), "max hold is a full charge")
	assert_false(over.is_overcharged(), "max hold is not overcharged")
	over.hold(ChargeShotModel.OVERCHARGE_WINDOW_S * 0.5)
	assert_true(over.is_overcharged(), "holding past max enters the overcharge window")
	var punished := over.release()
	var top: Dictionary = ChargeShotModel.TIERS[ChargeShotModel.TIERS.size() - 1] as Dictionary
	assert_eq(punished["tier"], ChargeShotModel.TIERS.size() - 1, "overcharge keeps the top tier")
	assert_almost_eq(float(punished["damage_mult"]),
		float(top["damage_mult"]) * ChargeShotModel.OVERCHARGE_PENALTY, 0.0001,
		"overcharge applies the penalty to damage")


func test_cancel_resets_charge() -> void:
	var model := ChargeShotModel.new()
	model.hold(ChargeShotModel.MAX_CHARGE_S * 0.5)
	assert_gt(model.get_charge(), 0.0, "holding builds charge")
	model.cancel()
	assert_almost_eq(model.get_charge(), 0.0, 0.0001, "cancel clears charge")
	assert_false(model.is_charged(), "cancel leaves the model uncharged")
	var shot := model.release()
	assert_eq(shot["tier"], 0, "release after cancel is tier 0")
	assert_eq(shot["pierce"], 0, "release after cancel does not pierce")

# --- HomingSteer -----------------------------------------------------------

func test_homing_turn_rate_is_limited() -> void:
	var pos := Vector2.ZERO
	var vel := Vector2(100.0, 0.0)
	var target := Vector2(100.0, 300.0)
	var rate := 2.0
	var dt := 0.1
	var targets: Array[Vector2] = [target]
	var out := HomingSteer.steer(pos, vel, targets, rate, dt, 100.0)
	assert_almost_eq(out.length(), 100.0, 0.0001, "speed is preserved")
	var turned := absf(vel.angle_to(out))
	assert_almost_eq(turned, rate * dt, 0.0001, "turn is capped at max_turn_rate * dt")
	assert_lt(turned, absf(vel.angle_to(target - pos)), "the cap leaves some turn for later")

func test_homing_picks_nearest_target() -> void:
	var pos := Vector2.ZERO
	var vel := Vector2(100.0, 0.0)
	var near := Vector2(0.0, 100.0)
	var far := Vector2(500.0, 0.0)
	var targets: Array[Vector2] = [far, near]
	var out := HomingSteer.steer(pos, vel, targets, 20.0, 0.2, 100.0)
	assert_almost_eq(out.length(), 100.0, 0.0001, "speed is preserved")
	assert_almost_eq(out.normalized().angle_to(Vector2.DOWN), 0.0, 0.001,
		"steering points at the nearest target, not the far one")

	var none: Array[Vector2] = []
	var unchanged := HomingSteer.steer(pos, vel, none, 2.0, 0.1, 100.0)
	assert_eq(unchanged, vel, "no targets leaves velocity untouched")
	var distant: Array[Vector2] = [Vector2(HomingSteer.ACQUIRE_RADIUS * 2.0, 0.0)]
	var out_of_range := HomingSteer.steer(pos, vel, distant, 2.0, 0.1, 100.0)
	assert_eq(out_of_range, vel, "targets outside acquire_radius are ignored")
