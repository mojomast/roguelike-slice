extends GutTest
## STG-4FIX: Cel Shock (stage 4) must never park two shooters on the same lane
## at nearly the same moment. A parked shooter flies to a fixed x, holds, and
## fires from that height, so a second one on the same lane within three
## seconds leaves the player nowhere to dodge.

const STAGE_PATH := "res://data/stages/stage_4.tres"
## STOP_AND_GO is the move recipe that stops at stop_x and holds: a parked
## shooter. Patterns are required so the lane rule only covers shooters.
const PARKED_MOVE_KIND := MoveDef.Kind.STOP_AND_GO
const LANE_CLEARANCE := 3.0


func _stage() -> StageDef:
	var stage := load(STAGE_PATH) as StageDef
	assert_not_null(stage, "stage_4 loads as a StageDef")
	return stage


func _is_parked_shooter(wave: WaveDef) -> bool:
	return wave != null and wave.enemy != null and wave.enemy.move != null \
		and wave.enemy.move.kind == PARKED_MOVE_KIND \
		and not wave.enemy.patterns.is_empty()


func test_stage_4_no_parked_shooters_share_a_lane_within_3s() -> void:
	var stage := _stage()
	if stage == null:
		return

	var parked: Array[WaveDef] = []
	for wave: WaveDef in stage.waves:
		assert_not_null(wave, "stage_4 contains only authored waves")
		if not _is_parked_shooter(wave):
			continue
		for other: WaveDef in parked:
			if absf(wave.time - other.time) > LANE_CLEARANCE:
				continue
			assert_false(is_equal_approx(wave.y, other.y),
				"parked shooters %s at %.2fs and %s at %.2fs share lane %.2f"
				% [other.enemy.id, other.time, wave.enemy.id, wave.time, wave.y])
		parked.append(wave)

	assert_gt(parked.size(), 1, "stage_4 has parked shooters to compare")
