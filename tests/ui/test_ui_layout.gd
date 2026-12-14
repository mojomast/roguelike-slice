extends GutTest
## UI-LAYOUT: the power bar, the shop objective overlay and the other HUD
## bands stay inside their frames and off each other. The game view is 1280x720;
## 1280x720, 1600x900 and 1920x1080 are the same layout scaled uniformly
## (canvas_items, 16:9), so a logical overlap is an overlap at every one of them.

const VIEW := Vector2(1280, 720)
const SCALES: Array[float] = [1.0, 1600.0 / 1280.0, 1920.0 / 1280.0]
const CLASSIC_LABELS: PackedStringArray = ["SPEED", "MISSILE", "DOUBLE", "LASER", "OPTION", "?"]
const LONG_LABELS: PackedStringArray = ["TWO-WAY MISSILE", "PHOTON TORPEDO", "SPLAT SHOTGUN", "SYNAPSE CHAIN"]


func _layout() -> HudLayoutDef:
	return LevelLibrary.by_id(&"level_1").hud


func _overlaps(a: Rect2, b: Rect2) -> bool:
	if not a.intersects(b, true):
		return false
	var hit := a.intersection(b)
	return hit.size.x > 0.5 and hit.size.y > 0.5


func _scale(rect: Rect2, factor: float) -> Rect2:
	return Rect2(rect.position * factor, rect.size * factor)


func _kill_feed_rect(view_width: float) -> Rect2:
	return Rect2(view_width - KillFeed.WIDTH - KillFeed.RIGHT_MARGIN, KillFeed.TOP,
		KillFeed.WIDTH, KillFeed.LINE_HEIGHT * float(KillFeed.MAX_ENTRIES))


func test_power_bar_slots_are_centred_and_do_not_collide() -> void:
	var layout := _layout()
	var bar := layout.power_bar_rect
	var outers := HudSlots.outer_rects(bar, HudSlots.SLOT_COUNT, true)
	var contents := HudSlots.content_rects(bar, HudSlots.SLOT_COUNT, true)
	var group := HudSlots.container_rect(contents)
	assert_eq(outers.size(), HudSlots.SLOT_COUNT)
	assert_almost_eq(group.get_center().x, bar.get_center().x, 0.75,
		"the slot group is centred in the power bar")
	assert_almost_eq(group.get_center().y, bar.get_center().y, 0.75,
		"the slot group is centred vertically in the power bar")
	var lives := layout.lives_rect
	var fusion := FusionHud.PANEL
	for factor in SCALES:
		var scaled_bar := _scale(bar, factor)
		assert_false(_overlaps(scaled_bar, _scale(lives, factor)),
			"power bar meets the lives readout at scale %s" % factor)
		assert_false(_overlaps(scaled_bar, _scale(fusion, factor)),
			"power bar meets the fusion hint at scale %s" % factor)
		for i in outers.size():
			var outer := _scale(outers[i], factor)
			var content := _scale(contents[i], factor)
			assert_true(scaled_bar.encloses(outer), "slot %d leaves the bar" % i)
			assert_true(outer.encloses(content), "slot %d content leaves its frame" % i)
			for j in range(i + 1, outers.size()):
				assert_false(_overlaps(outer, _scale(outers[j], factor)),
					"slots %d and %d overlap" % [i, j])


func test_power_bar_labels_stay_inside_the_slot() -> void:
	var layout := _layout()
	var contents := HudSlots.content_rects(layout.power_bar_rect, HudSlots.SLOT_COUNT, true)
	var content: Rect2 = contents[0]
	var font := ThemeDB.fallback_font
	for label in CLASSIC_LABELS:
		var placed := HudSlots.item_layout(content, label, font, true)
		assert_eq(String(placed["shown"]), label, "%s is short enough to stay whole" % label)
		_assert_item_inside(content, placed, label)
	for label in LONG_LABELS:
		var placed := HudSlots.item_layout(content, label, font, true)
		var shown := String(placed["shown"])
		assert_ne(shown, "", "%s still draws something" % label)
		_assert_item_inside(content, placed, label)


func _assert_item_inside(content: Rect2, placed: Dictionary, label: String) -> void:
	var text := placed["text"] as Rect2
	var icon := placed["icon"] as Rect2
	assert_lte(text.size.x, content.size.x + 0.01, "%s is wider than its slot" % label)
	assert_true(content.grow(0.5).encloses(text), "%s text leaves the slot" % label)
	if icon.size.x > 0.0:
		assert_true(content.grow(0.5).encloses(icon), "%s icon leaves the slot" % label)
		assert_false(_overlaps(icon, text), "%s icon covers its label" % label)


func test_top_hud_bands_do_not_overlap() -> void:
	var layout := _layout()
	var feel := Hud.feel_readout_rect(layout)
	var blood := Hud.blood_meter_rect(VIEW.x)
	var feed := _kill_feed_rect(VIEW.x)
	var ticker := TypingTicker.bar_rect(VIEW)
	var caption := CaptionLabel.plate_rect(VIEW, 240.0)
	var wide_caption := CaptionLabel.plate_rect(VIEW, 2000.0)
	for factor in SCALES:
		var boss := _scale(layout.boss_bar_rect, factor)
		var score := _scale(layout.score_rect, factor)
		var sector := _scale(layout.sector_rect, factor)
		var chain := _scale(layout.chain_rect, factor)
		var bar := _scale(layout.power_bar_rect, factor)
		assert_false(_overlaps(_scale(feel, factor), boss), "combo sits on the boss bar")
		assert_false(_overlaps(_scale(feel, factor), score), "combo sits on the score")
		assert_false(_overlaps(_scale(feel, factor), sector), "combo sits on the sector")
		assert_false(_overlaps(_scale(feel, factor), chain), "combo sits on the chain")
		assert_false(_overlaps(_scale(blood, factor), chain), "blood meter sits on the chain")
		assert_false(_overlaps(_scale(blood, factor), _scale(feed, factor)), "blood meter sits on the kill feed")
		assert_false(_overlaps(_scale(ticker, factor), bar), "typing bar sits on the power bar")
		assert_false(_overlaps(_scale(caption, factor), bar), "caption plate sits on the power bar")
		assert_false(_overlaps(_scale(caption, factor), _scale(ticker, factor)), "caption plate sits on the typing bar")
		assert_false(_overlaps(_scale(wide_caption, factor), _scale(FusionHud.PANEL, factor)),
			"caption plate meets the fusion hint")
		assert_false(_overlaps(_scale(wide_caption, factor), bar), "a wide caption meets the power bar")


func test_objectives_hide_while_the_shop_is_open() -> void:
	var arcade := RunArcade.new()
	arcade.begin_run()
	arcade.draw_for_sector(7, 1)
	var panel := add_child_autofree(RunArcadePanel.new()) as RunArcadePanel
	panel.show_objectives(arcade)
	var objectives := panel.get("_objectives") as Label
	assert_true(objectives.visible, "objectives show during a sector")
	assert_true(RunArcadePanel.objectives_visible(true, false, false))
	assert_false(RunArcadePanel.objectives_visible(true, false, true))
	var meta := _shop_meta()
	var shop := add_child_autofree(RunMetaPanel.new()) as RunMetaPanel
	shop.show_prompt(meta, "shop")
	assert_false(objectives.visible, "objectives hide while the shop is open")
	panel.refresh(arcade)
	assert_false(objectives.visible, "a refresh during the shop does not bring them back")
	shop.close_prompt()
	assert_true(objectives.visible, "objectives return when the shop closes")
	panel.show_continue(arcade)
	assert_false(objectives.visible, "the continue prompt hides objectives")
	panel.hide_prompt()
	assert_true(objectives.visible, "objectives return after the continue prompt")


func test_shop_wallet_and_buttons_clear_the_hud() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW)
	add_child_autofree(viewport)
	var panel := RunMetaPanel.new()
	viewport.add_child(panel)
	panel.show_prompt(_shop_meta(), "shop")
	for _frame in 4:
		await get_tree().process_frame
	var layout := _layout()
	var wallet := panel.get("_wallet") as Label
	var title := panel.get("_title") as Label
	var wallet_rect := wallet.get_global_rect()
	assert_false(_overlaps(wallet_rect, layout.sector_rect), "wallet covers the sector line")
	assert_false(_overlaps(wallet_rect, layout.score_rect), "wallet covers the score")
	assert_false(_overlaps(wallet_rect, layout.progress_rect), "wallet covers the progress bar")
	assert_false(_overlaps(wallet_rect, title.get_global_rect()), "wallet covers the shop title")
	var bar := layout.power_bar_rect
	for button_name in ["_reroll", "_continue"]:
		var button := panel.get(button_name) as Button
		assert_gt(button.get_global_rect().size.y, 1.0, "%s laid out" % button_name)
		assert_false(_overlaps(button.get_global_rect(), bar),
			"%s covers the power bar" % button_name)


func test_title_tagline_and_seed_fit() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW)
	add_child_autofree(viewport)
	var title: TitleScreen = preload("res://src/ui/title_screen.tscn").instantiate()
	viewport.add_child(title)
	for _frame in 3:
		await get_tree().process_frame
	title.size = VIEW
	title._fit_tagline()
	var font := title.tagline.get_theme_font("font")
	var font_size := title.tagline.get_theme_font_size("font_size")
	var text_w := font.get_string_size(title.tagline.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var outline := float(title.tagline.get_theme_constant("outline_size"))
	var right := VIEW.x * 0.5 + text_w * 0.5 + outline
	assert_lt(right, VIEW.x - 250.0, "the tagline runs into the menu column")
	var edit := title.seed_edit
	var placeholder_w := edit.get_theme_font("font").get_string_size(
		edit.placeholder_text, HORIZONTAL_ALIGNMENT_LEFT, -1, edit.get_theme_font_size("font_size")).x
	assert_gte(edit.custom_minimum_size.x, placeholder_w + 28.0,
		"the seed field clips its placeholder")


func test_pause_settings_fit_the_view() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW)
	add_child_autofree(viewport)
	var menu := preload("res://src/ui/pause_menu.tscn").instantiate() as PauseMenu
	viewport.add_child(menu)
	menu.visible = true
	for _frame in 2:
		await get_tree().process_frame
	menu.size = VIEW
	menu._show_settings()
	for _frame in 3:
		await get_tree().process_frame
	menu._fit_pause_panel()
	await get_tree().process_frame
	var title := menu.get_node("Center/Panel/VBox/Title") as Control
	_assert_on_screen(title.get_global_rect(), "PAUSED")
	_assert_on_screen(menu.difficulty_option.get_global_rect(), "difficulty")
	_assert_on_screen(menu.back_button.get_global_rect(), "BACK")


func _assert_on_screen(rect: Rect2, what: String) -> void:
	assert_gte(rect.position.y, 0.0, "%s starts above the view (%s)" % [what, rect])
	assert_lte(rect.end.y, VIEW.y, "%s ends below the view (%s)" % [what, rect])
	assert_gte(rect.size.y, 8.0, "%s has no height" % what)


func test_option_rows_keep_their_chips_clear() -> void:
	var sub_w := RunOptionsPanel.pressure_subtitle_width()
	assert_lt(10.0 + sub_w, RunOptionsPanel.DIFF_CHIP.position.x,
		"the pressure subtitle reaches the difficulty chip")
	var slots := RunOptionsPanel.type_row_slots(RunOptionsPanel.TYPE_ROW)
	var label := slots["label"] as Rect2
	var difficulty := slots["difficulty"] as Rect2
	var key := slots["key"] as Rect2
	assert_false(_overlaps(label, difficulty), "TYPE PEW covers the difficulty name")
	assert_false(_overlaps(label, key), "TYPE PEW covers [T]")
	assert_false(_overlaps(difficulty, key), "the difficulty name covers [T]")
	assert_gt(difficulty.size.x, 40.0, "SUPER EASY has room")
	assert_lt(RunOptionsPanel.CODEX_BUTTON.position.y, RunOptionsPanel.PANEL_RECT.end.y)
	assert_lte(RunOptionsPanel.CODEX_BUTTON.end.y, RunOptionsPanel.PANEL_RECT.end.y + 0.01,
		"the codex button leaves the options panel")


func _shop_meta() -> RunMeta:
	var run := RunState.new(4)
	var meta := RunMeta.new()
	meta.begin(run, null, UpgradeRegistry.load_dir())
	meta.prepare_shop()
	return meta
