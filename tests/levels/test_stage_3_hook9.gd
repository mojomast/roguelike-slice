extends GutTest
## HOOK-9: the blood level's quiet track stretch (after stage_2's mirrored
## waves, before the Heart arena) is filled with the blood-only enemies.

const STAGE_3 := preload("res://data/stages/stage_3.tres")
const STAGE_2 := preload("res://data/stages/stage_2.tres")
const BLOOD_IDS: Array[StringName] = [
	&"bile_spitter", &"platelet_mine", &"antibody", &"tapeworm_head", &"sickle_cell", &"parasite",
]


func _extra_waves() -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for i in range(STAGE_2.waves.size(), STAGE_3.waves.size()):
		out.append(STAGE_3.waves[i])
	return out


func test_every_unwired_blood_enemy_gets_a_wave() -> void:
	var seen := {}
	for w in _extra_waves():
		seen[w.enemy.id] = true
	for id in BLOOD_IDS:
		assert_true(seen.has(id), "%s appears in the blood stretch" % id)


func test_blood_stretch_covers_the_quiet_gap() -> void:
	var extra := _extra_waves()
	assert_gte(extra.size(), 10, "the stretch has a steady stream of waves")
	var first := 1000.0
	var last := 0.0
	var prev := -1.0
	for w in extra:
		first = minf(first, w.time)
		last = maxf(last, w.time)
		assert_gt(w.time, prev, "extra waves are in time order")
		prev = w.time
	assert_lt(first, 60.0, "the stretch starts soon after the mirrored waves")
	assert_gt(last, 90.0, "the stretch runs up to the boss approach")
	assert_lt(last, 102.0, "the last wave arrives before the Heart warning")


func test_composed_track_stage_keeps_the_stretch_before_the_boss() -> void:
	var level := LevelLibrary.by_id(&"level_3")
	assert_not_null(level)
	var composed: StageDef = level.track.compose_stage(level.stage)
	var last := 0.0
	for w in composed.waves:
		last = maxf(last, w.time)
	assert_lt(last, composed.duration, "every wave spawns before the boss warning")
