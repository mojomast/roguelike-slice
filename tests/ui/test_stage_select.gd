extends GutTest
## STAGE-SELECT: locked finale, real dossier facts, and a layout that fits.


const VIEWS: Array[Vector2] = [Vector2(1600, 900), Vector2(1280, 720), Vector2(1920, 1080)]


func after_each() -> void:
	StageCampaign.disarm()


func test_finale_is_not_selectable_and_hides_intel() -> void:
	var roster := StageDossier.roster()
	assert_eq(roster.size(), 5)
	for i in 4:
		assert_true(roster[i].selectable, roster[i].region_name)
		var shown: Dictionary = roster[i].presented()
		assert_string_contains(String(shown["boss"]), roster[i].boss_name)
		assert_ne(String(shown["launch"]), "LOCKED")
	var finale := roster[4]
	assert_false(finale.selectable)
	assert_eq(finale.level_id, &"level_5")
	var hidden: Dictionary = finale.presented()
	for key in ["region", "tagline", "briefing", "flavor", "threat", "hazards", "boss", "weak", "enemies", "launch"]:
		var text := String(hidden[key])
		assert_false(text.contains(finale.boss_name), "locked %s leaked %s" % [key, finale.boss_name])
		assert_false(text.contains(finale.region_name), "locked %s leaked the region" % key)
		assert_false(text.contains(finale.tagline), "locked %s leaked the tagline" % key)
		assert_false(text.contains(finale.briefing), "locked %s leaked the briefing" % key)
	assert_string_contains(String(hidden["flavor"]), StageDossier.LOCK_LINE)
	assert_string_contains(String(hidden["boss"]), "???")
	assert_eq(String(hidden["launch"]), "LOCKED")


func test_dossier_facts_come_from_the_level() -> void:
	for number in 4:
		var card := StageDossier.for_number(number)
		var level := LevelLibrary.by_id(card.level_id)
		assert_not_null(level)
		assert_eq(card.region_name, level.display_name)
		assert_eq(card.boss_name, level.stage.boss.display_name)
		assert_eq(card.threat_pips, level.order)
		if level.stage.mid_boss != null:
			assert_string_contains(card.hazards, level.stage.mid_boss.display_name)
		var spawned := _spawned_names(level)
		assert_gt(card.enemy_names.size(), 0, card.region_name)
		for enemy_name in card.enemy_names:
			assert_true(spawned.has(enemy_name), "%s is not spawned in %s" % [enemy_name, card.region_name])
		assert_string_contains(card.briefing, card.boss_name)
		assert_gte(card.recon.size(), 3, card.region_name)
		assert_lte(card.recon.size(), 4, card.region_name)
		for note in card.recon:
			assert_true(spawned.has(note.title), "%s recon is not a real spawn" % card.region_name)
			assert_gt(note.note.length(), 0, note.title)
		assert_gt(card.hazard_notes.size(), 0, card.region_name)
		assert_lte(card.hazard_notes.size(), 3, card.region_name)


func test_screen_refuses_to_launch_the_finale() -> void:
	var screen := _mount(Vector2(1600, 900))
	var launched: Array = []
	screen.launch_requested.connect(func(number: int) -> void: launched.append(number))
	screen.select_index(4)
	assert_false(screen.can_launch())
	screen.confirm_selection()
	assert_eq(launched.size(), 0)
	assert_true(screen.is_open(), "a locked confirm stays on the screen")
	screen.select_index(2)
	assert_true(screen.can_launch())
	screen.confirm_selection()
	assert_eq(launched, [3])
	assert_false(screen.is_open())


func test_layout_fits_every_requested_viewport() -> void:
	for view in VIEWS:
		var layout := StageSelectLayout.rects(view)
		var bounds := Rect2(Vector2.ZERO, view)
		var detail: Rect2 = layout["detail"]
		var cards: Array = layout["cards"]
		assert_eq(cards.size(), 5)
		for key in layout.keys():
			var value: Variant = layout[key]
			if value is Array:
				var previous := Rect2()
				for item in value:
					var rect: Rect2 = item
					_assert_inside(bounds, rect, "%s %s" % [view, key])
					if key == "cards":
						assert_gt(rect.size.y, 48.0, "card is tall enough for a name")
						assert_false(rect.intersects(detail.grow(-1.0)), "cards overlap the dossier")
						if previous.size.y > 0.0:
							assert_false(rect.intersects(previous), "cards overlap each other")
						previous = rect
					else:
						assert_true(detail.grow(1.0).encloses(rect), "%s %s sits in the detail panel" % [view, key])
			else:
				var rect: Rect2 = value
				_assert_inside(bounds, rect, "%s %s" % [view, key])


func test_select_screen_content_fits_1600x900() -> void:
	await _assert_screen_fits(Vector2(1600, 900))


func test_select_screen_content_fits_1280_and_1080() -> void:
	await _assert_screen_fits(Vector2(1280, 720))
	await _assert_screen_fits(Vector2(1920, 1080))


func test_title_stages_button_and_s_key() -> void:
	var title: TitleScreen = add_child_autofree(preload("res://src/ui/title_screen.tscn").instantiate())
	assert_not_null(title.stages_button)
	assert_eq(title.stages_button.text, "STAGES")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_S
	key.physical_keycode = KEY_S
	title._unhandled_input(key)
	assert_true(title.stage_select.is_open())
	title.stage_select.close()
	assert_false(StageSelectScreen.is_blocking())


func test_stage_previews_are_small_webps() -> void:
	for number in range(1, 6):
		var card := StageDossier.for_number(number)
		assert_true(card.preview_path.ends_with(".webp"), card.preview_path)
		assert_true(FileAccess.file_exists(card.preview_path), card.preview_path)
		var raw := FileAccess.get_file_as_bytes(card.preview_path)
		var image := Image.new()
		assert_eq(image.load_webp_from_buffer(raw), OK, card.preview_path)
		assert_eq(image.get_width(), 480)
		assert_eq(image.get_height(), 270)
		assert_lt(raw.size(), 80000, "%s is %d bytes" % [card.preview_path, raw.size()])


func test_locked_labels_hide_the_finale() -> void:
	var screen := _mount(Vector2(1600, 900))
	var finale := StageDossier.for_number(5)
	screen.select_index(4)
	for tab in 3:
		screen.set_tab(tab)
		for node in screen.find_children("*", "Label", true, false):
			var label := node as Label
			if label == null or not label.visible or label.text == "":
				continue
			assert_false(label.text.contains(finale.boss_name), label.text)
			assert_false(label.text.contains(finale.region_name), label.text)
			assert_false(label.text.contains(finale.briefing), label.name)


func _assert_screen_fits(view: Vector2) -> void:
	var screen := _mount(view)
	var bounds := Rect2(screen.get_global_rect().position, view).grow(1.0)
	for index in 5:
		screen.select_index(index)
		for tab in 3:
			screen.set_tab(tab)
			for node in screen.find_children("*", "Control", true, false):
				var child := node as Control
				if child == null or child.name == "PreviewImage" or not child.visible:
					continue
				var rect := child.get_global_rect()
				_assert_inside(bounds, rect, "%s %s tab %s stage %s" % [view, child.name, tab, index + 1])
				var label := child as Label
				if label == null or label.text == "":
					continue
				var font := label.get_theme_font("font")
				var px := label.get_theme_font_size("font_size")
				var measured := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, label.size.x, px)
				assert_lte(measured.y, label.size.y + 1.0,
					"%s %s text is %.1fpx in a %.1fpx box (%s)" % [view, label.name, measured.y, label.size.y, label.text.substr(0, 48)])
				if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
					var wide := font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
					assert_lte(wide, label.size.x + 1.0,
						"%s %s text is %.1fpx wide in a %.1fpx box" % [view, label.name, wide, label.size.x])


func _mount(view: Vector2) -> StageSelectScreen:
	var screen := StageSelectScreen.new()
	screen.position = Vector2.ZERO
	screen.size = view
	add_child_autofree(screen)
	screen.open()
	return screen


func _assert_inside(bounds: Rect2, rect: Rect2, label: String) -> void:
	assert_gt(rect.size.x, 1.0, label)
	assert_gt(rect.size.y, 1.0, label)
	assert_true(bounds.encloses(rect), "%s rect %s is outside %s" % [label, rect, bounds])


func _spawned_names(level: LevelDef) -> PackedStringArray:
	var names := PackedStringArray()
	var waves: Array[WaveDef] = []
	if level.stage != null:
		waves.append_array(level.stage.waves)
	if level.track != null:
		for seg in level.track.segments:
			waves.append_array(seg.waves)
	for wave in waves:
		if wave == null or wave.enemy == null:
			continue
		var enemy_name := wave.enemy.display_name if wave.enemy.display_name != "" else String(wave.enemy.id)
		if not names.has(enemy_name):
			names.append(enemy_name)
	return names
