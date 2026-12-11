extends GutTest


func _up(effects: Dictionary) -> UpgradeDef:
	var u := UpgradeDef.new()
	u.effects = effects
	return u


func test_numbers_add_multipliers_multiply_bools_or_strings_replace() -> void:
	var r := RuleSet.from_upgrades([_up({"max_options": 1, "damage_mult": 1.5, "options_block": true}),
		_up({"max_options": 1, "damage_mult": 2.0, "option_mode": "orbit"})])
	assert_eq(r.i("max_options"), 5)
	assert_almost_eq(r.f("damage_mult"), 3.0, 0.001)
	assert_true(r.b("options_block"))
	assert_eq(r.s("option_mode"), "orbit")


func test_defaults_are_classic_gradius() -> void:
	var r := RuleSet.new()
	assert_eq(r.i("max_options"), 3)
	assert_eq(r.s("laser_weapon"), "laser")
	assert_false(r.b("keep_power_on_death"))
