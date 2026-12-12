extends GutTest
## HOOK-10: fibrin weavers and macrophages join the blood stretch without
## disturbing its timeline or overlapping the tapeworm pressure spikes.

const STAGE_3 := preload("res://data/stages/stage_3.tres")
const STAGE_2 := preload("res://data/stages/stage_2.tres")
const FIBRIN_WEAVER := &"fibrin_weaver"
const MACROPHAGE := &"macrophage"
const TAPEWORM_HEAD := &"tapeworm_head"
const STRETCH_START := 55.0
const STRETCH_END := 97.0
const FIBRIN_MIN_Y := 0.3
const FIBRIN_MAX_Y := 0.7
const TAPEWORM_CLEARANCE := 3.0


func _extra_waves() -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for i in range(STAGE_2.waves.size(), STAGE_3.waves.size()):
		out.append(STAGE_3.waves[i])
	return out


func _extra_waves_of(enemy_id: StringName) -> Array[WaveDef]:
	var out: Array[WaveDef] = []
	for wave in _extra_waves():
		if wave.enemy != null and wave.enemy.id == enemy_id:
			out.append(wave)
	return out


func test_fibrin_weaver_and_macrophage_appear_in_the_blood_stretch() -> void:
	var fibrins := _extra_waves_of(FIBRIN_WEAVER)
	var macrophages := _extra_waves_of(MACROPHAGE)
	assert_gt(fibrins.size(), 0, "at least one fibrin weaver wave joins the blood stretch")
	assert_eq(macrophages.size(), 1, "one calm macrophage wave joins the blood stretch")

	for wave in fibrins:
		assert_between(wave.time, STRETCH_START, STRETCH_END,
			"fibrin weaver spawns inside the blood stretch")
		assert_between(wave.count, 1, 2, "fibrin weaver waves stay small")
		assert_between(wave.y, FIBRIN_MIN_Y, FIBRIN_MAX_Y,
			"fibrin weaver enters in the middle band")

	var tapeworm_times: Array[float] = []
	for wave in _extra_waves_of(TAPEWORM_HEAD):
		tapeworm_times.append(wave.time)
	for wave in macrophages:
		assert_between(wave.time, STRETCH_START, STRETCH_END,
			"macrophage spawns inside the blood stretch")
		assert_eq(wave.count, 1, "the macrophage wave is a single heavy enemy")
		for tapeworm_time in tapeworm_times:
			assert_gt(absf(wave.time - tapeworm_time), TAPEWORM_CLEARANCE,
				"macrophage does not overlap a tapeworm pressure spike")


func test_new_waves_keep_the_extra_waves_in_time_order() -> void:
	var extra := _extra_waves()
	assert_gte(extra.size(), 14, "the HOOK-9 waves are still present")
	for i in range(1, extra.size()):
		assert_gt(extra[i].time, extra[i - 1].time,
			"extra wave %d stays after wave %d in the timeline" % [i, i - 1])


func test_new_waves_arrive_before_the_heart_warning() -> void:
	var level := LevelLibrary.by_id(&"level_3")
	assert_not_null(level, "level_3 is loaded")
	var composed: StageDef = level.track.compose_stage(level.stage)
	for enemy_id in [FIBRIN_WEAVER, MACROPHAGE]:
		for wave in _extra_waves_of(enemy_id):
			assert_lt(wave.time, composed.duration,
				"%s at %.2fs arrives before the Heart warning" % [enemy_id, wave.time])
