extends GutTest

const LAYOUT := preload("res://data/power_bar/classic.tres")


func _rules(effects: Dictionary = {}) -> RuleSet:
	var r := RuleSet.new()
	if not effects.is_empty():
		var u := UpgradeDef.new()
		u.effects = effects
		r.apply(u)
	return r


func test_capsules_walk_the_cursor_and_wrap() -> void:
	var bar := PowerBar.new(LAYOUT, _rules())
	assert_eq(bar.highlighted(), &"")
	bar.collect()
	assert_eq(bar.highlighted(), &"speed")
	for i in LAYOUT.slots.size():
		bar.collect()
	assert_eq(bar.highlighted(), &"speed", "wrapped around")


func test_activate_buys_and_resets_cursor() -> void:
	var bar := PowerBar.new(LAYOUT, _rules())
	bar.collect()
	assert_eq(bar.activate(), &"speed")
	assert_eq(bar.level(&"speed"), 1)
	assert_eq(bar.cursor, -1)


func test_double_and_laser_are_exclusive() -> void:
	var bar := PowerBar.new(LAYOUT, _rules())
	bar.cursor = LAYOUT.index_of(&"double")
	bar.activate()
	bar.cursor = LAYOUT.index_of(&"laser")
	bar.activate()
	assert_eq(bar.level(&"double"), 0)
	assert_eq(bar.level(&"laser"), 1)
	assert_eq(bar.weapon_for_group(&"main", "shot_weapon"), &"laser")


func test_twin_cursor_steps_two() -> void:
	var rules := _rules({"cursor_step": 1})
	var bar := PowerBar.new(LAYOUT, rules)
	bar.collect(rules.i("cursor_step"))
	assert_eq(bar.highlighted(), &"missile")


func test_sticky_cursor_keeps_position() -> void:
	var bar := PowerBar.new(LAYOUT, _rules({"cursor_keep": true}))
	bar.collect()
	bar.activate()
	assert_eq(bar.highlighted(), &"speed")
	bar.activate()
	assert_eq(bar.level(&"speed"), 2)


func test_rail_driver_rewires_the_laser_slot() -> void:
	var bar := PowerBar.new(LAYOUT, _rules({"laser_weapon": "rail"}))
	bar.cursor = LAYOUT.index_of(&"laser")
	bar.activate()
	assert_eq(bar.weapon_for_group(&"main", "shot_weapon"), &"rail")


func test_option_cap_comes_from_rules() -> void:
	assert_eq(PowerBar.new(LAYOUT, _rules()).max_level(&"option"), 3)
	assert_eq(PowerBar.new(LAYOUT, _rules({"max_options": 1})).max_level(&"option"), 4)


func test_death_clears_power_unless_phoenix() -> void:
	var bar := PowerBar.new(LAYOUT, _rules())
	bar.levels[&"speed"] = 3
	bar.lose_power()
	assert_eq(bar.total_levels(), 0)
	var kept := PowerBar.new(LAYOUT, _rules({"keep_power_on_death": true}))
	kept.levels[&"speed"] = 3
	kept.lose_power()
	assert_eq(kept.total_levels(), 3)
