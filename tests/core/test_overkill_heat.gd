extends GutTest
## A fresh gun does not heat the sector. A stacked gun does, and the heat stops
## before it cancels the lead.


func test_baseline_gun_is_the_authored_sector() -> void:
	var calm := OverkillHeat.offense(1.0, 1.0, 3, 0)
	assert_almost_eq(calm, 1.0, 0.0001)
	assert_almost_eq(OverkillHeat.hp_scale(calm), 1.0, 0.0001)
	assert_almost_eq(OverkillHeat.spawn_scale(1.0), 1.0, 0.0001)


func test_a_weaker_gun_is_not_punished() -> void:
	var frail := OverkillHeat.offense(0.8, 0.9, 1, 0)
	assert_lt(frail, 1.0)
	assert_almost_eq(OverkillHeat.hp_scale(frail), 1.0, 0.0001)


func test_surplus_firepower_raises_hp_and_stops_at_the_cap() -> void:
	var stacked := OverkillHeat.offense(2.4, 1.6, 6, 4)
	var hp := OverkillHeat.hp_scale(stacked)
	assert_gt(hp, 1.2)
	assert_almost_eq(hp, OverkillHeat.HP_CAP, 0.0001)
	assert_lte(OverkillHeat.spawn_scale(hp), OverkillHeat.SPAWN_CAP)
	assert_gt(stacked / hp, 1.5, "the gun is still ahead of the field")
