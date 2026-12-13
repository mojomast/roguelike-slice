extends GutTest
## BAL-4I: pin the Ink Tyrant Brush Burst hover distance after the balance
## probe. Before/after level 4 seeds 0-7: total lives lost fell 3 -> 1 and the
## three 30-34 s Brush Burst fights shortened to 10-23 s. The full table is in
## docs/progress/BAL-4I.md.

const BOSS: BossDef = preload("res://data/bosses/ink_tyrant.tres")
const BRUSH_PHASE := 1
const PINNED_STOP_X := 1060.0


func test_ink_tyrant_stop_x_is_pinned() -> void:
	assert_eq(BOSS.phases[BRUSH_PHASE].display_name, "Brush Burst",
		"phase 1 is the Brush Burst")
	var move: MoveDef = BOSS.phases[BRUSH_PHASE].move
	assert_not_null(move, "Brush Burst has a movement recipe")
	if move == null:
		return
	assert_eq(move.stop_x, PINNED_STOP_X,
		"Brush Burst hovers at x=1060; see docs/progress/BAL-4I.md")
