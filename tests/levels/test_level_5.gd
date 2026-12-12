extends GutTest
## LVL-5 contract tests: Level 5 is the biomech level ("Hive Forge"), follows
## Level 4 in sector order, keeps the neon protagonist, reuses stage 2's waves
## on an extended stage 5, grades VFX green-amber without the blood role, and
## ships an eight-segment biomech track.

const LEVEL_ID := &"level_5"
const STAGE_ID := &"stage_5"
const ART_ID := "biomech"
const HERO_ID := "protagonist_neon"
const TRACK_PATH := "res://data/levels/tracks/level_5_track.tres"
const ART_ROOT := "res://assets/level5"
const TRACK_ART_ROOT := "res://assets/level5/track"
const STAGE_2 := preload("res://data/stages/stage_2.tres")
const ENEMIES_DIR := "res://data/enemies"
const EXPECTED_ORDER := 5
const EXPECTED_DURATION := 180.0
const DURATION_TOLERANCE := 20.0
const SEGMENT_IDS: Array[StringName] = [
	&"s01_bone_gate", &"s02_sinew_corridor", &"s03_piston_heart",
	&"s04_coolant_veins", &"s05_hive_forge", &"s06_neural_spire",
	&"s07_chrome_gullet", &"s08_core_arena",
]
const SEGMENT_NAMES: Array[String] = [
	"Bone Gate", "Sinew Corridor", "Piston Heart", "Coolant Veins",
	"Hive Forge", "Neural Spire", "Chrome Gullet", "Core Arena",
]
const LAYER_NAMES: Array[StringName] = [&"sky", &"far", &"mid", &"near"]


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func test_level_5_validates() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_5 is loaded by LevelLibrary")
	assert_eq(level.validate(), PackedStringArray(), "level_5 validates cleanly")
	assert_eq(level.order, EXPECTED_ORDER, "level_5 has order = 5")
	assert_eq(level.display_name, "Hive Forge", "level_5 is the biomech level")
	assert_eq(level.stage.id, STAGE_ID, "level_5 plays stage_5")
	assert_not_null(level.palette, "level_5 has a palette")
	assert_eq(level.palette.id, &"biomech")
	assert_not_null(level.vfx_tint, "level_5 has a VFX tint")
	assert_eq(level.vfx_tint.id, &"biomech")
	assert_false(level.vfx_tint.color_roles.has(&"blood"),
		"the biomech tint does not enable the blood role")
	assert_false(level.vfx_tint.color_roles.has(&"blood_dark"),
		"the biomech tint does not enable the blood_dark role")
	assert_gt(level.vfx_tint.tint.g, level.vfx_tint.tint.r,
		"the biomech VFX tint leans green (G > R)")
	assert_gt(level.vfx_tint.tint.g, level.vfx_tint.tint.b,
		"the biomech VFX tint leans green (G > B)")
	assert_not_null(level.music, "level_5 uses the biomech music cue")
	assert_eq(level.music.validate(), PackedStringArray(), "level_5 music validates")
	assert_not_null(level.track, "level_5 is a full-length track")
	assert_eq(level.track, load(TRACK_PATH) as LevelTrackDef)
	assert_eq(level.track.validate(), PackedStringArray(), "level_5 track validates")

	var art := level.art
	assert_not_null(art, "level_5 has an art set")
	assert_eq(art.id, ART_ID)
	assert_eq(art.root_dir, ART_ROOT, "art set is rooted at assets/level5")
	assert_has(art.search_dirs, "res://assets/level3",
		"the fallback chain reaches the level 3 art")
	assert_has(art.search_dirs, "res://assets/level2",
		"the fallback chain reaches the level 2 art")
	assert_not_null(art.fallback, "the fallback chain ends in the neon set")
	for key: String in SkinLibrary.CORE_KEYS:
		assert_false(art.lookup(key).is_empty(),
			"art set resolves %s through its fallback chain" % key)
	for layer: BackgroundLayerDef in level.backgrounds:
		assert_false(art.lookup(layer.key).is_empty(),
			"fallback background %s resolves" % layer.key)


func test_level_5_keeps_neon_protagonist() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	assert_not_null(level.protagonist, "level_5 assigns a protagonist art set")
	assert_eq(level.protagonist.id, HERO_ID)
	assert_true(level.protagonist.covers("player_ship"), "protagonist covers hero ship")
	assert_false(level.protagonist.covers("enemy_dart"), "protagonist does not cover enemies")

	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.activate(level)
	var hero_entry := SkinLibrary.lookup("player_ship")
	assert_false(hero_entry.is_empty(), "player_ship resolves under level_5")
	assert_false(String(hero_entry.get("path", "")).contains("assets/level5"),
		"player_ship stays on the neon protagonist set")
	var enemy_entry := SkinLibrary.lookup("enemy_dart")
	assert_false(enemy_entry.is_empty(), "enemy_dart resolves through the fallback chain")


func test_level_5_track_has_eight_segments() -> void:
	var track := load(TRACK_PATH) as LevelTrackDef
	assert_not_null(track, "level_5 track loads")
	assert_eq(track.id, &"level_5_track")
	assert_eq(track.art_root, TRACK_ART_ROOT, "track art lives under assets/level5/track")
	assert_eq(track.segments.size(), 8, "track has eight segments")
	assert_eq(track.validate(), PackedStringArray(), "track validates cleanly")
	assert_eq(track.arena_index(), 7, "the core arena closes the track")

	for i in track.segments.size():
		var seg := track.segments[i]
		assert_eq(seg.id, SEGMENT_IDS[i], "segment %d keeps its fixed id" % i)
		assert_eq(seg.display_name, SEGMENT_NAMES[i], "segment %d keeps its name" % i)
		assert_null(seg.terrain, "segment %s is visual only (no terrain)" % seg.id)
		assert_eq(seg.waves.size(), 0, "segment %s carries no waves" % seg.id)
		assert_eq(seg.boss_arena, i == 7, "only the core arena is a boss arena")
		assert_gt(seg.accent.g, seg.accent.b, "segment %s glows green-amber" % seg.id)
		assert_eq(track.layers_of(i).size(), LAYER_NAMES.size(),
			"segment %s has sky/far/mid/near layers" % seg.id)
		for j in LAYER_NAMES.size():
			var layer := track.layers_of(i)[j]
			assert_eq(layer.name, LAYER_NAMES[j],
				"segment %s layer %d keeps its name" % [seg.id, j])
			var expected := TRACK_ART_ROOT.path_join(String(seg.id)).path_join(
				String(LAYER_NAMES[j]) + ".png")
			assert_eq(track.art_path(i, layer.name), expected,
				"segment %s layer %s points at %s" % [seg.id, layer.name, expected])


func test_stage_5_waves_name_known_enemies() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	var stage := level.stage
	assert_not_null(stage, "level_5 has a stage")
	assert_eq(stage.id, STAGE_ID)
	assert_gte(stage.waves.size(), STAGE_2.waves.size(),
		"stage_5 starts with stage_2's waves")
	assert_almost_eq(stage.duration, EXPECTED_DURATION, DURATION_TOLERANCE,
		"stage_5 runs about 180 s so the seeded autopilot keeps winning")
	assert_not_null(stage.boss, "stage_5 ends with a boss")

	var known_ids := {}
	for res in ResourceDirectory.load_all(ENEMIES_DIR):
		if res is EnemyDef:
			var enemy_def := res as EnemyDef
			known_ids[enemy_def.id] = true
	assert_gt(known_ids.size(), 0, "data/enemies defines known enemies")

	for i in stage.waves.size():
		var wave: WaveDef = stage.waves[i]
		assert_not_null(wave, "wave %d is not null" % i)
		assert_not_null(wave.enemy, "wave %d names an enemy" % i)
		assert_true(known_ids.has(wave.enemy.id),
			"wave %d enemy '%s' exists in %s" % [i, wave.enemy.id, ENEMIES_DIR])

	var copied := 0
	for source: WaveDef in STAGE_2.waves:
		for wave: WaveDef in stage.waves:
			if wave.enemy == source.enemy and is_equal_approx(wave.time, source.time):
				copied += 1
				break
	assert_eq(copied, STAGE_2.waves.size(),
		"stage_5 keeps every stage_2 wave and its time")
