extends GutTest
## HOOK-L5: Hive Forge wires its biomechanical enemy set into one ordered
## stage timeline, with the Hive Guardian mid-stage and the Forge Core at the end.

const STAGE_5 := preload("res://data/stages/stage_5.tres")
const LEVEL_5_ENEMIES: Array[StringName] = [
	&"piston_crawler", &"sinew_whip", &"chrome_wasp", &"nerve_spitter", &"bone_turret",
	&"forge_drone", &"coolant_leech", &"rivet_mine", &"gear_grinder",
]


func test_stage_5_uses_every_level_5_enemy() -> void:
	var seen := {}
	for wave: WaveDef in STAGE_5.waves:
		assert_not_null(wave, "every stage_5 wave is authored")
		assert_not_null(wave.enemy, "every stage_5 wave names an enemy")
		seen[wave.enemy.id] = true
	for id in LEVEL_5_ENEMIES:
		assert_true(seen.has(id), "%s appears in the Hive Forge timeline" % id)
	assert_not_null(STAGE_5.mid_boss, "stage_5 has a mid-boss")
	assert_eq(STAGE_5.mid_boss.id, &"hive_guardian", "the mid-boss is the Hive Guardian")
	assert_between(STAGE_5.mid_boss_time, 70.0, 90.0, "the mid-boss arrives in the middle stretch")
	assert_not_null(STAGE_5.boss, "stage_5 has an end boss")
	assert_eq(STAGE_5.boss.id, &"forge_core", "the end boss is the Forge Core")


func test_stage_5_waves_are_in_time_order() -> void:
	assert_gt(STAGE_5.waves.size(), LEVEL_5_ENEMIES.size(), "stage_5 has a real wave sequence")
	for i in range(1, STAGE_5.waves.size()):
		assert_gt(STAGE_5.waves[i].time, STAGE_5.waves[i - 1].time,
			"wave %d stays after wave %d in the timeline" % [i, i - 1])
