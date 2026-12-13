extends GutTest
## HOOK-L5B2: the Hive Forge's biomech sets D and E join the forge stretch by
## replacing existing waves, keeping the timeline readable and its density unchanged.

const STAGE_5 := preload("res://data/stages/stage_5.tres")
const SET_D_AND_E_ENEMY_IDS: Array[StringName] = [
	&"steam_vent", &"cable_snake", &"hive_cell",
	&"marrow_pump", &"slag_spitter", &"synapse_node",
]
## 185 enemies were in stage_5.tres before HOOK-L5B2 (the sum of every wave.count).
const BASELINE_ENEMY_COUNT := 185
## The forge stretch starts just before the first post-stage-2 wave at 54.8 s.
const FORGE_START := 54.0
const PARKED_SHOOTER_CLEARANCE := 3.0


func _forge_waves() -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave: WaveDef in STAGE_5.waves:
		if wave != null and wave.time >= FORGE_START:
			out.append(wave)
	return out


func _is_parked_shooter(wave: WaveDef) -> bool:
	return wave.enemy != null and wave.enemy.move != null \
		and wave.enemy.move.kind == MoveDef.Kind.STOP_AND_GO \
		and not wave.enemy.patterns.is_empty()


func test_stage_5_uses_sets_d_and_e() -> void:
	var seen := {}
	var previous := -1.0
	var parked: Array[WaveDef] = []
	for wave: WaveDef in _forge_waves():
		assert_not_null(wave.enemy, "every forge wave names an enemy")
		if wave.enemy != null:
			seen[wave.enemy.id] = true
		assert_gt(wave.time, previous, "forge waves stay in time order")
		previous = wave.time
		if _is_parked_shooter(wave):
			for other: WaveDef in parked:
				if absf(wave.time - other.time) <= PARKED_SHOOTER_CLEARANCE:
					assert_false(is_equal_approx(wave.y, other.y),
						"parked shooters at %.2fs and %.2fs do not share lane %.2f" % [other.time, wave.time, wave.y])
			parked.append(wave)
	for enemy_id: StringName in SET_D_AND_E_ENEMY_IDS:
		assert_true(seen.has(enemy_id), "%s appears in stage_5" % enemy_id)


func test_stage_5_density_is_unchanged() -> void:
	var total := 0
	for wave: WaveDef in STAGE_5.waves:
		assert_not_null(wave, "stage_5 contains only authored waves")
		if wave != null:
			total += wave.count
	assert_gte(float(total), BASELINE_ENEMY_COUNT * 0.9,
		"stage_5 keeps at least 90% of its pre-HOOK-L5B2 enemy count")
	assert_lte(float(total), BASELINE_ENEMY_COUNT * 1.1,
		"stage_5 keeps at most 110% of its pre-HOOK-L5B2 enemy count")
