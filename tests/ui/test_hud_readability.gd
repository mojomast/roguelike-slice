extends GutTest


func test_debug_footer_hidden_by_default() -> void:
	var hud := add_child_autofree(Hud.new()) as Hud
	assert_false(hud.debug_hud)
	assert_false(Hud.debug_footer_visible(false, hud.debug_hud))


func test_debug_footer_visible_only_with_debug_hud_and_not_film() -> void:
	assert_false(Hud.debug_footer_visible(false, false))
	assert_true(Hud.debug_footer_visible(false, true))
	assert_false(Hud.debug_footer_visible(true, false))
	assert_false(Hud.debug_footer_visible(true, true))


func test_boss_title_min_size_is_readable() -> void:
	assert_gte(Hud.BOSS_TITLE_MIN_PX, 20)
	assert_gte(Hud.BOSS_TITLE_PLATE_ALPHA, 0.5)
	assert_lte(Hud.BOSS_TITLE_PLATE_ALPHA, 0.7)


func test_boss_title_plate_contains_text_with_padding() -> void:
	var bar := Rect2(340, 52, 600, 12)
	var text_width := 180.0
	var plate := Hud.boss_title_plate_rect(bar, text_width)
	var text_rect := Rect2(plate.position + Hud.BOSS_TITLE_PADDING,
		Vector2(text_width, Hud.BOSS_TITLE_MIN_PX))
	assert_true(plate.encloses(text_rect))
	assert_gte(plate.position.y, bar.end.y)
	assert_gte(plate.position.x, bar.position.x)
	assert_lte(plate.end.x, bar.end.x)
	var clamped := Hud.boss_title_plate_rect(bar, bar.size.x * 2.0)
	assert_lte(clamped.end.x, bar.end.x)
