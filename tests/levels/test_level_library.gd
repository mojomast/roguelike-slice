extends GutTest
## Levels are data: data/levels/*.tres in play order, each pointing at its
## stage, art set, protagonist, palette, VFX tint and backgrounds.


func after_each() -> void:
	LevelLibrary.reset()


func test_every_shipped_level_validates() -> void:
	var levels := LevelLibrary.all()
	assert_gt(levels.size(), 0)
	for level in levels:
		assert_eq(level.validate(), PackedStringArray(), String(level.id))


func test_level_one_is_first_and_neon() -> void:
	var level := LevelLibrary.all()[0]
	assert_eq(level.id, &"level_1")
	assert_eq(level.art.id, "neon_synthwave")
	assert_eq(level.art.search_dirs[0], "res://assets/level1", "level 1 art reads assets/level1/ first")
	assert_not_null(level.palette)
	assert_not_null(level.vfx_tint)
	assert_gte(level.backgrounds.size(), 3)


func test_every_level_uses_the_neon_protagonist() -> void:
	for level in LevelLibrary.all():
		assert_eq(level.protagonist.id, "protagonist_neon", String(level.id))
		assert_true(level.protagonist.covers("player_ship"))
		assert_false(level.protagonist.covers("enemy_dart"), "hero set only answers hero keys")


func test_for_sector_walks_levels_then_repeats_last() -> void:
	var levels := LevelLibrary.all()
	assert_eq(LevelLibrary.for_sector(0), levels[0])
	assert_eq(LevelLibrary.for_sector(99), levels[levels.size() - 1])
	assert_eq(LevelLibrary.for_sector(0, &"no_such_level"), levels[0])
	assert_eq(LevelLibrary.for_sector(0, levels[levels.size() - 1].id), levels[levels.size() - 1])


func test_activate_applies_art_palette_and_tint() -> void:
	watch_signals(EventBus)
	var level := LevelLibrary.by_id(&"level_1")
	LevelLibrary.activate(level)
	assert_eq(LevelLibrary.current(), level)
	assert_eq(SkinLibrary.level_art, level.art)
	assert_eq(SkinLibrary.protagonist, level.protagonist)
	assert_eq(Palette.active, level.palette)
	assert_eq(Palette.BG, level.palette.bg)
	assert_eq(Palette.ENEMY, level.palette.enemy)
	assert_eq(VfxBus.tint, level.vfx_tint)
	assert_signal_emitted_with_parameters(EventBus, "level_changed", [&"level_1", level.display_name])
	assert_signal_emitted(EventBus, "skin_changed")


func test_reset_restores_default_palette_and_no_art() -> void:
	LevelLibrary.activate(LevelLibrary.by_id(&"level_1"))
	LevelLibrary.reset()
	assert_null(LevelLibrary.current())
	assert_null(SkinLibrary.level_art)
	assert_null(VfxBus.tint)
	assert_eq(Palette.GOLD, LevelPalette.new().gold)


func test_validate_reports_missing_pieces() -> void:
	var level := LevelDef.new()
	var errors := level.validate()
	assert_gte(errors.size(), 3, "id, stage and art set are required")
	level.id = &"x"
	level.stage = StageDef.new()
	level.art = SkinDef.new()
	assert_eq(level.validate().size(), 1, "an art set without folders is an error")
