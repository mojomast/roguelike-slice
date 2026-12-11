extends GutTest


func test_draft_picker_shows_cards_and_reports_choice() -> void:
	var picker: DraftPicker = add_child_autofree(preload("res://src/ui/draft_picker.tscn").instantiate())
	var reg := UpgradeRegistry.load_dir()
	var offer: Array = [reg.get_def(&"rail_driver"), reg.get_def(&"twin_cursor"), reg.get_def(&"extra_ship")]
	watch_signals(EventBus)
	EventBus.upgrades_offered.emit(offer)
	assert_true(picker.visible)
	assert_eq(picker.get("_cards").size(), 3)
	picker.choose(1)
	assert_signal_emitted_with_parameters(EventBus, "upgrade_chosen", [&"twin_cursor"])


func test_end_screen_summarises_the_run() -> void:
	var end: EndScreen = add_child_autofree(preload("res://src/ui/end_screen.tscn").instantiate())
	EventBus.run_ended.emit(true, {"seed": 77, "score": 123456, "kills": 150, "max_chain": 22, "grazes": 40,
		"capsules": 30, "sector": 3, "total_sectors": 3, "upgrades": ["Rail Driver", "Twin Cursor"]})
	assert_eq(end.title.text, "MISSION COMPLETE")
	assert_string_contains(end.stats_label.text, "123456")
	assert_string_contains(end.mods_label.text, "Rail Driver")


func test_title_screen_starts_a_run() -> void:
	var title: TitleScreen = add_child_autofree(preload("res://src/ui/title_screen.tscn").instantiate())
	watch_signals(EventBus)
	title.seed_edit.text = "4242"
	title.start_button.pressed.emit()
	assert_signal_emitted_with_parameters(EventBus, "start_requested", [4242])
