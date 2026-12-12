extends GutTest
## LVL-6 contract tests: Level 2 (hard-surface pixel) validates, follows
## Level 1 in sector order, keeps the neon protagonist, and its stage waves
## only reference known enemies ending with the Core Warden.

const LEVEL_ID := &"level_2"
const STAGE_ID := &"stage_2"
const ART_ID := "hardsurface_pixel"
const ART_DIR := "res://assets/auditions/hardsurface_pixel"
const HERO_ID := "protagonist_neon"
const BOSS_ID := &"core_warden"
const ENEMIES_DIR := "res://data/enemies"
const MIN_WAVES := 14
const EXPECTED_ORDER := 2


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func test_level_2_validates() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level, "level_2 is loaded by LevelLibrary")
	assert_eq(level.validate(), PackedStringArray(), "level_2 validates cleanly")
	assert_eq(level.order, EXPECTED_ORDER, "level_2 has order = 2")
	assert_null(level.track, "level_2 keeps tiled ParallaxBackdrop (track = null)")
	assert_not_null(level.palette, "level_2 has a palette")
	assert_not_null(level.vfx_tint, "level_2 has a VFX tint")
	assert_gt(level.vfx_tint.tint.r, level.vfx_tint.tint.g, "VFX tint warms toward orange (R > G)")
	assert_gt(level.vfx_tint.tint.g, level.vfx_tint.tint.b, "VFX tint warms toward orange (G > B)")
	assert_not_null(level.music, "level_2 references an existing music cue")
	assert_eq(level.music.validate(), PackedStringArray(), "level_2 music validates")
	assert_gte(level.backgrounds.size(), 3, "level_2 defines at least 3 parallax layers")

	var art := level.art
	assert_not_null(art, "level_2 has an art set")
	assert_eq(art.id, ART_ID)
	assert_false(art.fit_to_size, "hard-surface pixel art uses pixel_scale, not fit_to_size")
	assert_gt(art.pixel_scale, 0.0, "pixel_scale is positive")
	assert_has(art.search_dirs, ART_DIR, "art set points at auditions/hardsurface_pixel")
	for key: String in ["enemy_dart", "enemy_weaver", "boss_core_warden", "bg_layer_0", "bg_layer_1", "bg_layer_2"]:
		var entry := art.lookup(key)
		assert_false(entry.is_empty(), "art set resolves %s" % key)
		assert_false(bool(entry.get("fit", true)), "%s uses pixel_scale" % key)


func test_level_2_follows_level_1() -> void:
	var levels := LevelLibrary.all()
	assert_gte(levels.size(), 2, "at least two levels exist")
	assert_eq(levels[0].id, &"level_1", "level_1 is first")
	assert_eq(levels[1].id, LEVEL_ID, "level_2 is second")
	assert_eq(LevelLibrary.for_sector(0).id, &"level_1", "sector 1 plays level_1")
	assert_eq(LevelLibrary.for_sector(1).id, LEVEL_ID, "sector 2 plays level_2")


func test_level_2_keeps_neon_protagonist() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	assert_not_null(level.protagonist, "level_2 assigns a protagonist art set")
	assert_eq(level.protagonist.id, HERO_ID)
	assert_true(level.protagonist.covers("player_ship"), "protagonist covers hero ship")
	assert_false(level.protagonist.covers("enemy_dart"), "protagonist does not cover enemies")

	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.activate(level)
	var hero_entry := SkinLibrary.lookup("player_ship")
	assert_false(hero_entry.is_empty(), "player_ship resolves under level_2")
	assert_false(String(hero_entry.get("path", "")).contains("hardsurface_pixel"),
		"player_ship stays on the neon protagonist set")
	var enemy_entry := SkinLibrary.lookup("enemy_dart")
	assert_false(enemy_entry.is_empty(), "enemy_dart resolves under level_2")
	assert_string_contains(String(enemy_entry.get("path", "")), "hardsurface_pixel",
		"enemies use the level_2 hard-surface pixel art set")


func test_stage_2_waves_name_known_enemies() -> void:
	var level := LevelLibrary.by_id(LEVEL_ID)
	assert_not_null(level)
	var stage := level.stage
	assert_not_null(stage, "level_2 has a stage")
	assert_eq(stage.id, STAGE_ID)
	assert_gte(stage.waves.size(), MIN_WAVES, "stage_2 runs at least %d waves" % MIN_WAVES)
	assert_not_null(stage.boss, "stage_2 ends with a boss")
	assert_eq(stage.boss.id, BOSS_ID, "stage_2 ends with the Core Warden")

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
