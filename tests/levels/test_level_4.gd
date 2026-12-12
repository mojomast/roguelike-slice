extends GutTest
## LVL-4 contract tests: Level 4 is the toon level ("Cel Shock"), follows
## Level 3 in sector order, keeps the neon protagonist, reuses stage 2's waves
## on a long stage, and ships an eight-segment visual track.

const LEVEL_ID := &"level_4"
const STAGE_ID := &"stage_4"
const ART_ID := "toon_cel"
const HERO_ID := "protagonist_neon"
const TRACK_PATH := "res://data/levels/tracks/level_4_track.tres"
const ART_ROOT := "res://assets/level4/track"
const STAGE_2 := preload("res://data/stages/stage_2.tres")
const ENEMIES_DIR := "res://data/enemies"
const EXPECTED_ORDER := 4
const EXPECTED_DURATION := 180.0
const SEGMENT_IDS: Array[StringName] = [
	&"s01_ink_gate", &"s02_cel_boulevard", &"s03_comic_city", &"s04_candy_chasm",
	&"s05_balloon_sky", &"s06_paint_factory", &"s07_pop_canyon", &"s08_toon_arena",
]
const SEGMENT_NAMES: Array[String] = [
	"Ink Gate", "Cel Boulevard", "Comic City", "Candy Chasm",
	"Balloon Sky", "Paint Factory", "Pop Canyon", "Toon Arena",
]
const LAYER_NAMES: Array[StringName] = [&"sky", &"far", &"mid", &"near"]
const RESOLVED_KEYS: Array[String] = [
	"enemy_dart", "enemy_weaver", "enemy_turret", "enemy_spinner",
	"boss_core_warden", "capsule", "bullet_player",
]


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func test_level_4_validates() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_4 is loaded by LevelLibrary")
	assert_eq(level.validate(), PackedStringArray(), "level_4 validates cleanly")
	assert_eq(level.order, EXPECTED_ORDER, "level_4 has order = 4")
	assert_eq(level.display_name, "Cel Shock", "level_4 is the toon level")
	assert_eq(level.stage.id, STAGE_ID, "level_4 plays stage_4")
	assert_not_null(level.palette, "level_4 has a palette")
	assert_eq(level.palette.id, &"toon_cel")
	assert_not_null(level.vfx_tint, "level_4 has a VFX tint")
	assert_eq(level.vfx_tint.id, &"toon_cel")
	assert_not_null(level.music, "level_4 references an existing music cue")
	assert_eq(level.music.validate(), PackedStringArray(), "level_4 music validates")
	assert_not_null(level.track, "level_4 is a full-length track")
	assert_eq(level.track, load(TRACK_PATH) as LevelTrackDef)
	assert_eq(level.track.validate(), PackedStringArray(), "level_4 track validates")
	assert_gte(level.backgrounds.size(), 3, "level_4 defines a tiled fallback backdrop")

	var art := level.art
	assert_not_null(art, "level_4 has an art set")
	assert_eq(art.id, ART_ID)
	assert_eq(art.root_dir, "res://assets/level4", "art set is rooted at assets/level4")
	assert_has(art.search_dirs, "res://assets/level3", "art falls back through level 3")
	assert_has(art.search_dirs, "res://assets/level2", "art falls back through level 2")
	assert_not_null(art.fallback, "art has a final fallback so every key resolves")
	for key in RESOLVED_KEYS:
		assert_false(art.lookup(key).is_empty(), "toon art chain resolves %s" % key)

	var tint := level.vfx_tint
	assert_false(tint.color_roles.has(&"blood"), "toon tint must not carry the blood role")
	assert_eq(tint.resolve_color(&"blood", Color.WHITE), Color.WHITE,
		"the blood role stays unchanged on the toon level")
	assert_eq(tint.resolve_color(&"ink", Color.WHITE), Color(0.05, 0.03, 0.09, 1),
		"ink role supplies the near-black cartoon outline colour")


func test_level_4_keeps_neon_protagonist() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	assert_not_null(level.protagonist, "level_4 assigns a protagonist art set")
	assert_eq(level.protagonist.id, HERO_ID)
	assert_true(level.protagonist.covers("player_ship"), "protagonist covers hero ship")
	assert_false(level.protagonist.covers("enemy_dart"), "protagonist does not cover enemies")

	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.activate(level)
	var hero_entry := SkinLibrary.lookup("player_ship")
	assert_false(hero_entry.is_empty(), "player_ship resolves under level_4")
	assert_false(String(hero_entry.get("path", "")).contains("assets/level4"),
		"player_ship stays on the neon protagonist set")
	var enemy_entry := SkinLibrary.lookup("enemy_dart")
	assert_false(enemy_entry.is_empty(), "enemy_dart resolves through the fallback chain")


func test_level_4_track_has_eight_segments() -> void:
	var track := load(TRACK_PATH) as LevelTrackDef
	assert_not_null(track, "level_4 track loads")
	assert_eq(track.id, &"level_4_track")
	assert_eq(track.art_root, ART_ROOT, "track art lives under assets/level4/track")
	assert_eq(track.segments.size(), 8, "track has eight segments")
	assert_eq(track.validate(), PackedStringArray(), "track validates cleanly")
	assert_eq(track.arena_index(), 7, "the toon arena closes the track")

	for i in track.segments.size():
		var seg := track.segments[i]
		assert_eq(seg.id, SEGMENT_IDS[i], "segment %d keeps its fixed id" % i)
		assert_eq(seg.display_name, SEGMENT_NAMES[i], "segment %d keeps its name" % i)
		assert_null(seg.terrain, "segment %s is visual only (no terrain)" % seg.id)
		assert_eq(seg.waves.size(), 0, "segment %s carries no waves" % seg.id)
		assert_eq(seg.boss_arena, i == 7, "only the toon arena is a boss arena")
		assert_gt(seg.accent.s, 0.5, "segment %s has a saturated toon accent" % seg.id)
		assert_gt(seg.sky_bottom.s, 0.4, "segment %s has a saturated sky" % seg.id)
		assert_lt(seg.terrain_color.v, 0.2, "segment %s uses near-black ink" % seg.id)
		var layers := track.layers_of(i)
		assert_eq(layers.size(), 4, "segment %s has sky/far/mid/near layers" % seg.id)
		for j in layers.size():
			var layer := layers[j]
			assert_eq(layer.name, LAYER_NAMES[j], "segment %s layer %d is %s" % [seg.id, j, LAYER_NAMES[j]])
			var expected := ART_ROOT.path_join(String(seg.id)).path_join(String(layer.name) + ".png")
			assert_eq(track.art_path(i, layer.name), expected,
				"segment %s layer %s points at the intended level 4 path" % [seg.id, layer.name])


func test_stage_4_waves_name_known_enemies() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	var stage := level.stage
	assert_not_null(stage, "level_4 has a stage")
	assert_eq(stage.id, STAGE_ID)
	assert_gte(stage.waves.size(), STAGE_2.waves.size(), "stage_4 starts with stage_2's waves")
	assert_almost_eq(stage.duration, EXPECTED_DURATION, 0.001, "stage_4 lasts about 180 s")
	assert_not_null(stage.boss, "stage_4 ends with a boss")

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
		if i >= STAGE_2.waves.size():
			continue
		var source: WaveDef = STAGE_2.waves[i]
		assert_eq(wave.enemy.id, source.enemy.id, "wave %d keeps stage_2's enemy" % i)
		assert_almost_eq(wave.time, source.time, 0.001, "wave %d keeps stage_2's time" % i)
