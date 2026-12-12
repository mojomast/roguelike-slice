extends GutTest

const STAGE_4 := preload("res://data/stages/stage_4.tres")
const STAGE_2 := preload("res://data/stages/stage_2.tres")
const LEVEL: LevelDef = preload("res://data/levels/level_4.tres")
const LEVEL_4_ENEMY_IDS: Array[StringName] = [
	&"rubber_drone", &"ink_blot", &"windup_toy", &"paint_can", &"comic_bubble",
	&"balloon_bomber", &"jelly_blob", &"crayon_sprinter", &"stamp_press",
]


func _level_4_waves() -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for i in range(STAGE_2.waves.size(), STAGE_4.waves.size()):
		out.append(STAGE_4.waves[i])
	return out


func test_stage_4_uses_every_level_4_enemy() -> void:
	var seen := {}
	for wave: WaveDef in STAGE_4.waves:
		assert_not_null(wave, "stage_4 contains only authored waves")
		if wave != null and wave.enemy != null:
			seen[wave.enemy.id] = true
	for enemy_id: StringName in LEVEL_4_ENEMY_IDS:
		assert_true(seen.has(enemy_id), "%s appears in stage_4" % enemy_id)


func test_stage_4_waves_are_in_time_order() -> void:
	var waves := _level_4_waves()
	var composed: StageDef = LEVEL.track.compose_stage(STAGE_4)
	assert_gte(waves.size(), LEVEL_4_ENEMY_IDS.size(), "the toon stretch has a full wave sequence")
	var previous := -1.0
	for i in waves.size():
		var wave := waves[i]
		assert_not_null(wave, "toon wave %d is present" % i)
		if wave == null:
			continue
		assert_gt(wave.time, previous, "toon wave %d follows the preceding wave" % i)
		assert_lt(wave.time, composed.duration, "toon wave %d arrives before the boss warning" % i)
		previous = wave.time
