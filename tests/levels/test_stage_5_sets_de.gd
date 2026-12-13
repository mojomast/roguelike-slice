extends GutTest
## HOOK-L5B: enemy sets D and E join the Hive Forge timeline without raising
## its density or stacking parked shooters in one lane.

const STAGE_5 := preload("res://data/stages/stage_5.tres")
const SET_D_E_IDS: Array[StringName] = [
	&"steam_vent", &"cable_snake", &"hive_cell",
	&"marrow_pump", &"slag_spitter", &"synapse_node",
]
const PARKED_SHOOTER_KINDS: Array[MoveDef.Kind] = [MoveDef.Kind.STOP_AND_GO, MoveDef.Kind.HOVER]
const PARKED_TIME_GAP := 3.0
## stage_5 had 185 authored wave members before HOOK-L5B.
const BASELINE_ENEMY_COUNT := 185
const DENSITY_TOLERANCE := 0.10


func _is_parked_shooter(wave: WaveDef) -> bool:
	if wave == null or wave.enemy == null or wave.enemy.move == null:
		return false
	if wave.enemy.patterns.is_empty():
		return false
	return PARKED_SHOOTER_KINDS.has(wave.enemy.move.kind)


func test_stage_5_uses_sets_d_and_e() -> void:
	var seen := {}
	for wave: WaveDef in STAGE_5.waves:
		assert_not_null(wave, "every stage_5 wave is authored")
		if wave == null:
			continue
		assert_not_null(wave.enemy, "every stage_5 wave names an enemy")
		if wave.enemy != null:
			seen[wave.enemy.id] = true
	for id in SET_D_E_IDS:
		assert_true(seen.has(id), "%s appears in the Hive Forge timeline" % id)

	for i in range(1, STAGE_5.waves.size()):
		assert_gt(STAGE_5.waves[i].time, STAGE_5.waves[i - 1].time,
			"wave %d stays after wave %d in the timeline" % [i, i - 1])

	for i in STAGE_5.waves.size():
		var first: WaveDef = STAGE_5.waves[i]
		if not _is_parked_shooter(first):
			continue
		for j in range(i + 1, STAGE_5.waves.size()):
			var second: WaveDef = STAGE_5.waves[j]
			if second.time - first.time > PARKED_TIME_GAP:
				break
			if not _is_parked_shooter(second):
				continue
			assert_false(is_equal_approx(first.y, second.y),
				"parked shooters at %.2fs and %.2fs do not share a lane" % [first.time, second.time])


func test_stage_5_density_is_unchanged() -> void:
	var total := 0
	for wave: WaveDef in STAGE_5.waves:
		assert_not_null(wave, "every stage_5 wave is authored")
		if wave != null:
			total += wave.count
	var low := float(BASELINE_ENEMY_COUNT) * (1.0 - DENSITY_TOLERANCE)
	var high := float(BASELINE_ENEMY_COUNT) * (1.0 + DENSITY_TOLERANCE)
	assert_between(float(total), low, high,
		"total enemy count stays within 10 percent of the original 185")
