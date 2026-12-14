extends GutTest
## WIRE-HUDLAYOUT: every shipped level declares a HudLayoutDef and therefore
## draws its bespoke ui_hud frame, power bar and boss bar. Levels 2-5 reuse the
## level 1 rects (their art sets keep the level 1 sizes) and only differ by the
## art keys resolving through each level's own art set.

const LEVEL_COUNT := 5
const HUD_FRAME_KEY := "hud_frame"


func after_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _level(level_number: int) -> LevelDef:
	return LevelLibrary.by_id(StringName("level_%d" % level_number))


func test_levels_1_to_5_declare_a_hud_layout() -> void:
	for level_number in range(1, LEVEL_COUNT + 1):
		var level := _level(level_number)
		assert_not_null(level, "level %d exists" % level_number)
		if level == null:
			continue
		assert_not_null(level.hud, "level %d declares a HudLayoutDef" % level_number)
		if level.hud == null:
			continue
		assert_eq(level.hud.frame_key, HUD_FRAME_KEY,
			"level %d draws its bespoke HUD frame" % level_number)


func test_each_level_frame_resolves_to_its_own_ui_hud() -> void:
	for level_number in range(1, LEVEL_COUNT + 1):
		var level := _level(level_number)
		assert_not_null(level, "level %d exists" % level_number)
		if level == null:
			continue
		LevelLibrary.activate(level)
		assert_eq(LevelLibrary.current(), level, "level %d is active" % level_number)
		var entry := SkinLibrary.lookup(HUD_FRAME_KEY)
		assert_false(entry.is_empty(), "level %d resolves the hud_frame key" % level_number)
		if entry.is_empty():
			continue
		var expected := "res://assets/level%d/ui_hud/hud_frame.png" % level_number
		assert_eq(String(entry.get("path", "")), expected,
			"level %d hud_frame comes from its own ui_hud set" % level_number)


func test_level_layouts_keep_level1_rects() -> void:
	var base := _level(1)
	assert_not_null(base, "level 1 exists")
	if base == null:
		return
	assert_not_null(base.hud, "level 1 declares a HudLayoutDef")
	if base.hud == null:
		return
	for level_number in range(2, LEVEL_COUNT + 1):
		var level := _level(level_number)
		assert_not_null(level, "level %d exists" % level_number)
		if level == null:
			continue
		assert_not_null(level.hud, "level %d declares a HudLayoutDef" % level_number)
		if level.hud == null:
			continue
		assert_eq(level.hud.score_rect, base.hud.score_rect,
			"level %d keeps the level 1 score rect" % level_number)
		assert_eq(level.hud.power_bar_rect, base.hud.power_bar_rect,
			"level %d keeps the level 1 power bar rect" % level_number)
		assert_eq(level.hud.boss_bar_rect, base.hud.boss_bar_rect,
			"level %d keeps the level 1 boss bar rect" % level_number)
