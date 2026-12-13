extends GutTest
## Title-screen run options panel and the Fusion Codex. Uses a temp profile.

const TEMP := "user://test_profile_run_options.cfg"

var _saved_default := ""


func before_each() -> void:
	_saved_default = Profile.default_path
	Profile.default_path = TEMP
	_wipe()


func after_each() -> void:
	_wipe()
	Profile.default_path = _saved_default


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func _profile(highest_cleared: int, discovered: Array[StringName] = []) -> Profile:
	var p := Profile.new()
	p.path = TEMP
	p.highest_pressure_cleared = highest_cleared
	for id in discovered:
		p.discover(id)
	return p


func _panel(p: Profile) -> RunOptionsPanel:
	var panel := RunOptionsPanel.new()
	panel.profile = p
	add_child_autofree(panel)
	return panel


func test_panel_emits_run_options_changed() -> void:
	var panel := _panel(_profile(3))
	watch_signals(EventBus)
	assert_true(panel.step_pressure(1))
	assert_signal_emitted_with_parameters(EventBus, "run_options_changed", [1, false])
	panel.toggle_daily()
	assert_signal_emitted_with_parameters(EventBus, "run_options_changed", [1, true])
	panel.toggle_daily()
	assert_true(panel.set_pressure(4))
	assert_signal_emitted_with_parameters(EventBus, "run_options_changed", [4, false])


func test_panel_emits_once_on_ready() -> void:
	watch_signals(EventBus)
	_panel(_profile(-1))
	await wait_process_frames(2)
	assert_signal_emitted_with_parameters(EventBus, "run_options_changed", [0, false])


func test_locked_levels_cannot_be_selected() -> void:
	var panel := _panel(_profile(1))
	assert_eq(panel.max_selectable(), 2)
	assert_true(panel.set_pressure(2))
	assert_true(panel.is_locked(3))
	watch_signals(EventBus)
	assert_false(panel.set_pressure(3))
	assert_false(panel.step_pressure(1))
	assert_eq(panel.pressure, 2)
	assert_signal_not_emitted(EventBus, "run_options_changed")


func test_fresh_profile_only_offers_pressure_zero() -> void:
	var panel := _panel(_profile(-1))
	assert_false(panel.step_pressure(1))
	assert_eq(panel.pressure, 0)


func test_cli_override_unlocks_everything() -> void:
	var panel := _panel(_profile(-1))
	panel.unlock_override = true
	assert_true(panel.set_pressure(8))


func test_keyboard_changes_options() -> void:
	var panel := _panel(_profile(5))
	var right := InputEventAction.new()
	right.action = "ui_right"
	right.pressed = true
	panel._input(right)
	assert_eq(panel.pressure, 1)
	var d := InputEventKey.new()
	d.keycode = KEY_D
	d.pressed = true
	panel._input(d)
	assert_true(panel.daily)


func test_daily_shows_gift_for_today() -> void:
	var panel := _panel(_profile(-1))
	assert_eq(panel.date, RunOptions.today())
	assert_not_null(panel.gift)
	assert_eq(panel.gift, RunOptions.daily_gift(panel.registry, RunOptions.today()))


func test_codex_shows_discovered_count() -> void:
	var p := _profile(-1, [&"boomstick", &"supernova", &"prism_cannon"])
	var panel := _panel(p)
	var total := FusionLibrary.recipes().size()
	assert_eq(panel.codex_label(), "CODEX  3/%d" % total)
	var codex: CodexPanel = add_child_autofree(CodexPanel.new())
	codex.open(p)
	assert_true(codex.visible)
	assert_eq(codex.discovered_count(), 3)
	assert_string_contains(codex.header_text(), "3 / %d" % total)
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	codex._input(esc)
	assert_false(codex.visible)


func test_codex_fits_every_recipe_on_screen() -> void:
	var codex: CodexPanel = add_child_autofree(CodexPanel.new())
	var rows := ceili(float(FusionLibrary.recipes().size()) / CodexPanel.columns_for(FusionLibrary.recipes().size()))
	var card_h := (CodexPanel.VIEW.y - CodexPanel.TOP - CodexPanel.BOTTOM - CodexPanel.GAP * (rows - 1)) / rows
	assert_gt(card_h, 100.0, "cards stay readable at 1280x720")
	codex.open(_profile(-1))
	codex.queue_redraw()
	await wait_process_frames(1)
	assert_true(codex.visible)


func test_title_screen_builds_the_meta_ui_and_still_starts() -> void:
	var title: TitleScreen = add_child_autofree(preload("res://src/ui/title_screen.tscn").instantiate())
	assert_not_null(title.options_panel)
	assert_not_null(title.codex)
	title.options_panel.codex_requested.emit()
	assert_true(title.codex.visible)
	title.codex.close()
	watch_signals(EventBus)
	title.start_button.pressed.emit()
	assert_signal_emitted(EventBus, "start_requested")
