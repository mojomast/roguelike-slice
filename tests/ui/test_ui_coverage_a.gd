extends GutTest
## TST-18: coverage for headless-safe src/ui scripts with no dedicated tests.
## Covers EdgeGlow (unreferenced), GlyphSheet and HudLayoutDef (only
## incidentally referenced by other systems' tests).


func test_coverage_file_loads_and_runs() -> void:
	assert_true(true)


func test_edge_glow_additive_material_is_additive_and_unshaded() -> void:
	var mat := EdgeGlow.additive_material()
	assert_eq(mat.blend_mode, CanvasItemMaterial.BLEND_MODE_ADD)
	assert_eq(mat.light_mode, CanvasItemMaterial.LIGHT_MODE_UNSHADED)
	assert_ne(mat, EdgeGlow.additive_material(), "each overlay owns its material")


func test_edge_glow_draw_is_a_noop_for_invisible_or_hairline_bands() -> void:
	var glow := EdgeGlow.new()
	var ci: Node2D = add_child_autofree(Node2D.new())
	glow.draw(ci, Rect2(0, 0, 1280, 720), 24.0, Color(1, 0, 0, 0.0))
	glow.draw(ci, Rect2(0, 0, 1280, 720), 0.5, Color(1, 0, 0, 1.0))
	glow.draw(ci, Rect2(0, 0, 1280, 720), 0.0, Color(1, 0, 0, 1.0))
	var pts: PackedVector2Array = glow.get("_pts")
	var cols: PackedColorArray = glow.get("_cols")
	assert_eq(pts.size(), 4)
	assert_eq(cols.size(), 4)


func test_glyph_sheet_defaults() -> void:
	var sheet := GlyphSheet.new()
	assert_null(sheet.texture)
	assert_eq(sheet.cell, Vector2.ONE)
	assert_eq(sheet.cols, 1)
	assert_eq(sheet.chars, "")
	assert_almost_eq(sheet.tracking, 0.86, 0.0001)


func test_glyph_sheet_glyph_index_falls_back_to_upper_case() -> void:
	var sheet := GlyphSheet.new()
	sheet.chars = "0123456789ABCDEFGHIJ"
	assert_eq(sheet.glyph_index("0"), 0)
	assert_eq(sheet.glyph_index("a"), sheet.glyph_index("A"))
	assert_eq(sheet.glyph_index("A"), 10)
	assert_eq(sheet.glyph_index(" "), -1, "characters outside the sheet are blank")


func test_glyph_sheet_text_width_scales_with_cell_and_tracking() -> void:
	var sheet := GlyphSheet.new()
	sheet.cell = Vector2(10, 20)
	sheet.tracking = 0.5
	assert_almost_eq(sheet.text_width("abcd", 40.0), 40.0, 0.0001)
	assert_almost_eq(sheet.text_width("", 40.0), 0.0, 0.0001)


func test_glyph_sheet_from_key_is_null_for_empty_or_unknown_keys() -> void:
	assert_null(GlyphSheet.from_key(""))
	assert_null(GlyphSheet.from_key("tst18_no_such_art_key"))


func test_hud_layout_def_defaults_match_the_procedural_hud() -> void:
	var layout := HudLayoutDef.new()
	assert_eq(layout.frame_key, "")
	assert_eq(layout.frame_tint, Color.WHITE)
	assert_eq(layout.score_font_key, "font_score")
	assert_eq(layout.power_bar_art_slots, 6)
	assert_eq(layout.card_size, Vector2(240, 360))
	assert_eq(layout.boss_fill_area, Rect2(0.0, 0.0, 1.0, 1.0))
	assert_eq(layout.score_rect, Rect2(28, 18, 320, 30))
	assert_false(layout.score_align_right)
	assert_true(layout.lives_align_right)
	assert_eq(layout.upgrades_origin, Vector2(28, 92))


func test_hud_layout_def_duplicate_round_trips_fields() -> void:
	var layout := HudLayoutDef.new()
	layout.frame_key = "tst18_frame"
	layout.score_rect = Rect2(1, 2, 3, 4)
	layout.score_align_right = true
	layout.power_bar_art_slots = 8
	var copy := layout.duplicate() as HudLayoutDef
	assert_not_null(copy)
	assert_eq(copy.frame_key, "tst18_frame")
	assert_eq(copy.score_rect, Rect2(1, 2, 3, 4))
	assert_true(copy.score_align_right)
	assert_eq(copy.power_bar_art_slots, 8)
