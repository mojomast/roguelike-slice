extends GutTest
## HOOK-L4B: sets D and E join the Cel Shock stretch by replacing existing
## waves, keeping the timeline readable and the overall density unchanged.

const STAGE_4 := preload("res://data/stages/stage_4.tres")
const STAGE_2 := preload("res://data/stages/stage_2.tres")
const SET_D_AND_E_ENEMY_IDS: Array[StringName] = [
	&"pencil_dart", &"sticker_swarm", &"eraser_block",
	&"glue_gunner", &"scribble_wisp", &"origami_crane",
]
## 158 enemies were in stage_4.tres before HOOK-L4B (the sum of every wave.count).
const BASELINE_ENEMY_COUNT := 158
const PARKED_SHOOTER_CLEARANCE := 3.0


func _level_4_waves() -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for i in range(STAGE_2.waves.size(), STAGE_4.waves.size()):
		out.append(STAGE_4.waves[i])
	return out


func _is_parked_shooter(wave: WaveDef) -> bool:
	return wave.enemy != null and wave.enemy.move != null \
		and wave.enemy.move.kind == MoveDef.Kind.STOP_AND_GO \
		and not wave.enemy.patterns.is_empty()


func test_stage_4_uses_sets_d_and_e() -> void:
	var seen := {}
	var previous := -1.0
	var parked: Array[WaveDef] = []
	for wave: WaveDef in _level_4_waves():
		assert_not_null(wave, "the Cel Shock stretch contains only authored waves")
		if wave == null:
			continue
		if wave.enemy != null:
			seen[wave.enemy.id] = true
		assert_gt(wave.time, previous, "Cel Shock waves stay in time order")
		previous = wave.time
		if _is_parked_shooter(wave):
			for other: WaveDef in parked:
				if absf(wave.time - other.time) <= PARKED_SHOOTER_CLEARANCE:
					assert_false(is_equal_approx(wave.y, other.y),
						"parked shooters at %.2fs and %.2fs do not share lane %.2f" % [other.time, wave.time, wave.y])
			parked.append(wave)
	for enemy_id: StringName in SET_D_AND_E_ENEMY_IDS:
		assert_true(seen.has(enemy_id), "%s appears in stage_4" % enemy_id)


func test_stage_4_density_is_unchanged() -> void:
	var total := 0
	for wave: WaveDef in STAGE_4.waves:
		assert_not_null(wave, "stage_4 contains only authored waves")
		if wave != null:
			total += wave.count
	assert_gte(float(total), BASELINE_ENEMY_COUNT * 0.9,
		"stage_4 keeps at least 90% of its pre-HOOK-L4B enemy count")
	assert_lte(float(total), BASELINE_ENEMY_COUNT * 1.1,
		"stage_4 keeps at most 110% of its pre-HOOK-L4B enemy count")
