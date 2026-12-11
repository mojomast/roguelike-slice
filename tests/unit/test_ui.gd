extends GutTest
## UI scenes react to EventBus signals without the rest of the game.


func _scene(path: String) -> Node:
	var n: Node = load(path).instantiate()
	add_child_autofree(n)
	return n


func _defs(count: int) -> Array:
	return ModifierRegistry.load_dir().all().slice(0, count)


func test_hud_shows_round_and_formula() -> void:
	var hud: Hud = _scene("res://src/ui/hud.tscn")
	EventBus.round_started.emit(1, 5, 150, 22.0)
	assert_eq(hud.round_label.text, "2 / 5")
	EventBus.food_eaten.emit(Vector2i.ZERO, 14, 3, 42, 2, false)
	assert_eq(hud.chips_label.text, "14")
	assert_eq(hud.mult_label.text, "3")
	EventBus.timer_changed.emit(3.27, 22.0)
	assert_eq(hud.timer_label.text, "3.3")


func test_hud_lists_modifiers_with_stack_counts() -> void:
	var hud: Hud = _scene("res://src/ui/hud.tscn")
	var defs := _defs(2)
	EventBus.modifiers_changed.emit([defs[0], defs[1], defs[1]])
	await wait_physics_frames(1)
	assert_eq(hud.mod_strip.get_child_count(), 2)


func test_picker_builds_cards_and_emits_choice() -> void:
	var picker: UpgradePicker = _scene("res://src/ui/upgrade_picker.tscn")
	watch_signals(EventBus)
	var defs := _defs(3)
	EventBus.upgrades_offered.emit(defs)
	assert_true(picker.visible)
	assert_eq(picker.cards_box.get_child_count(), 3)
	picker.choose(2)
	assert_signal_emitted_with_parameters(EventBus, "upgrade_chosen", [defs[2].id])


func test_picker_ignores_double_pick() -> void:
	var picker: UpgradePicker = _scene("res://src/ui/upgrade_picker.tscn")
	watch_signals(EventBus)
	EventBus.upgrades_offered.emit(_defs(3))
	picker.choose(0)
	picker.choose(1)
	assert_signal_emit_count(EventBus, "upgrade_chosen", 1)


func test_end_screen_shows_result() -> void:
	var end: EndScreen = _scene("res://src/ui/end_screen.tscn")
	var stats := {"seed": 9, "score": 321, "round": 3, "total_rounds": 5, "foods": 12,
		"max_combo": 2, "kills": 1, "modifiers": ["Wraparound"], "reason": "self"}
	EventBus.run_ended.emit(false, stats)
	assert_true(end.visible)
	assert_eq(end.title.text, "GAME OVER")
	assert_string_contains(end.subtitle.text, "bit your own tail")
	assert_string_contains(end.mods_label.text, "Wraparound")
	EventBus.run_ended.emit(true, stats)
	assert_eq(end.title.text, "OUROBOROS COMPLETE")


func test_title_start_button_requests_run_with_seed() -> void:
	var title: TitleScreen = _scene("res://src/ui/title_screen.tscn")
	watch_signals(EventBus)
	title.seed_edit.text = "4242"
	title.start_button.pressed.emit()
	assert_signal_emitted_with_parameters(EventBus, "start_requested", [4242])
