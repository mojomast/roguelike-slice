extends GutTest
## BAL-3H: pin the Arteries stop position after the level 3 balance probe.
## The probe moved Move_arteries.stop_x from 1000 to 1060. With the old value
## the Heart's contact wall cost 5 lives across seeds 0-7; with 1060 the same
## seeds kept 2 lives lost and still cleared 8/8 (see docs/progress/BAL-3H.md).

const HEART: BossDef = preload("res://data/bosses/heart_of_the_vein.tres")
const ARTERIES_STOP_X := 1060.0


func test_heart_of_the_vein_stop_x_is_pinned() -> void:
	var arteries: BossPhaseDef = HEART.phases[1]
	assert_eq(arteries.display_name, "Arteries")
	assert_not_null(arteries.move, "Arteries has a movement recipe")
	if arteries.move == null:
		return
	assert_almost_eq(arteries.move.stop_x, ARTERIES_STOP_X, 0.001,
		"Arteries parks at 1060 px after the BAL-3H balance probe")
