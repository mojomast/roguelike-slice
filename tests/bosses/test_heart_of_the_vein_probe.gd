extends GutTest
## BAL-3H recorded Arteries at stop_x 1060 while the Heart was 1x
## (docs/progress/BAL-3H.md). body_scale multiplies the side artery, and the
## phase now parks where that scaled weak point stays on the playfield. The
## expected x is computed from the scaled hitbox, the hover wobble and the
## playfield, so a later scale change has to move the park with it.

const HEART: BossDef = preload("res://data/bosses/heart_of_the_vein.tres")
## Gap the scale pass leaves between the rightmost weak point, at the hover's
## right wobble, and the playfield edge. Heart and Dreadnought are both parked
## on this line: the weak point's right edge sits 28 px inside the 1280 width.
const WEAK_POINT_RIGHT_CLEARANCE := 28.0


func test_heart_of_the_vein_stop_x_is_pinned() -> void:
	var arteries: BossPhaseDef = HEART.phases[1]
	assert_eq(arteries.display_name, "Arteries")
	assert_not_null(arteries.move, "Arteries has a movement recipe")
	if arteries.move == null:
		return
	var expected := _on_screen_stop_x(HEART, arteries.move)
	assert_almost_eq(arteries.move.stop_x, expected, 0.001,
		"Arteries parks where the scaled side artery stays on screen")
	var sweep := BossArena.sweep(arteries.move, HEART.enter_from.y)
	assert_gte(sweep.position.x + HEART.front_extent(), HEART.arena_front_x,
		"Arteries leaves the player lane")


## stop_x whose hover keeps the rightmost scaled weak point inside the playfield.
## BossArena.sweep (and Mover's HOVER) extends x by 0.3 * amplitude.
func _on_screen_stop_x(def: BossDef, move: MoveDef) -> float:
	var playfield_right := WorldContext.new().bounds.end.x
	var wobble := BossArena.sweep(move, 0.0).end.x - move.stop_x
	return playfield_right - WEAK_POINT_RIGHT_CLEARANCE - _rightmost_weak_extent(def) - wobble


func _rightmost_weak_extent(def: BossDef) -> float:
	var k := def.body_scale
	var right := (def.core_offset.x + def.core_radius) * k
	for part: BossPartDef in def.parts:
		right = maxf(right, (part.offset.x + part.hitbox_radius) * k)
	return right
