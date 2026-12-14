extends GutTest

const STAGE_5: StageDef = preload("res://data/stages/stage_5.tres")
const ENEMIES_DIR := "res://data/enemies"
const STAGE_2_ENEMY_IDS: Array[StringName] = [
	&"dart", &"weaver", &"turret", &"spinner", &"carrier", &"hatch",
	&"walker", &"mine", &"sniper", &"bomber", &"shieldbearer", &"splitter",
	&"lancer", &"stalker", &"pulsar", &"swarmling", &"hornet", &"orbiter",
	&"sentinel",
]
const ORIGINAL_WAVE_TIMES: Array[float] = [
	0.8, 1.5, 3.1, 4.2, 5.8, 7.0, 8.6, 10.0, 11.2, 12.5, 13.8, 14.6,
	15.5, 18.0, 19.0, 20.2, 21.5, 22.5, 23.5, 24.4, 25.0, 26.5, 27.2, 28.0,
	28.4, 30.0, 31.8, 33.0, 36.0, 37.0, 38.5, 41.0, 42.3, 43.5, 45.5, 47.5,
	47.7, 54.8, 60.2, 63.0, 65.8, 68.6, 71.0, 84.5, 87.0, 89.8, 92.6, 95.4,
	98.2, 100.8, 103.6, 106.4, 109.2, 112.0, 114.9, 117.7, 120.5, 123.3,
	126.1, 129.0, 131.8, 134.6, 137.2, 139.6,
]


func test_stage5_has_no_stage2_copied_enemies() -> void:
	var typing_roster_ids: Dictionary = {}
	for segment: TypingSegmentDef in STAGE_5.typing_segments:
		assert_not_null(segment, "stage_5 typing segments load")
		if segment == null:
			continue
		for enemy: EnemyDef in segment.roster:
			if enemy != null:
				typing_roster_ids[enemy.id] = true
	assert_true(typing_roster_ids.has(&"dart"), "dart remains available to typing rosters")
	assert_true(typing_roster_ids.has(&"weaver"), "weaver remains available to typing rosters")

	var copied: Array[String] = []
	for i in STAGE_5.waves.size():
		var wave: WaveDef = STAGE_5.waves[i]
		assert_not_null(wave, "wave %d is authored" % i)
		if wave == null:
			continue
		assert_not_null(wave.enemy, "wave %d names an enemy" % i)
		if wave.enemy == null:
			continue
		var enemy_id: StringName = wave.enemy.id
		if STAGE_2_ENEMY_IDS.has(enemy_id) and not typing_roster_ids.has(enemy_id):
			copied.append("wave %d at %.1fs uses %s" % [i, wave.time, enemy_id])
	assert_true(copied.is_empty(), "non-typing waves use no stage 2 enemies: %s" % ", ".join(copied))


func test_stage5_wave_times_unchanged() -> void:
	var actual: Array[float] = []
	for i in STAGE_5.waves.size():
		var wave: WaveDef = STAGE_5.waves[i]
		assert_not_null(wave, "wave %d is authored" % i)
		if wave != null:
			actual.append(wave.time)
	actual.sort()
	assert_eq(actual, ORIGINAL_WAVE_TIMES, "stage_5 keeps all 64 original wave times")


func test_stage5_enemies_exist_and_load() -> void:
	var loaded: Dictionary = {}
	for i in STAGE_5.waves.size():
		var wave: WaveDef = STAGE_5.waves[i]
		assert_not_null(wave, "wave %d is authored" % i)
		if wave == null:
			continue
		assert_not_null(wave.enemy, "wave %d names an enemy" % i)
		if wave.enemy == null:
			continue
		var path: String = wave.enemy.resource_path
		assert_true(path.begins_with(ENEMIES_DIR + "/"), "wave %d uses data/enemies" % i)
		assert_true(ResourceLoader.exists(path), "wave %d enemy exists at %s" % [i, path])
		if loaded.has(path):
			continue
		var enemy := load(path) as EnemyDef
		assert_not_null(enemy, "wave %d enemy loads from %s" % [i, path])
		if enemy != null:
			assert_eq(enemy.id, wave.enemy.id, "wave %d enemy id matches its resource" % i)
		loaded[path] = true
	assert_gt(loaded.size(), 0, "stage_5 loads at least one enemy resource")
