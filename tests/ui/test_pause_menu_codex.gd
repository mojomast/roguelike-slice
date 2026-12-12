extends GutTest
## WIRE-5: the pause menu opens SPP-2's CodexPanel (one codex for the game)
## and closing it returns to the pause buttons.

const SCENE := preload("res://src/ui/pause_menu.tscn")


func _menu() -> PauseMenu:
	var menu := SCENE.instantiate() as PauseMenu
	add_child_autofree(menu)
	return menu


func _profile(ids: Array[StringName]) -> Profile:
	var p := Profile.new()
	p.read_only = true
	for id in ids:
		p.discover(id)
	return p


func after_each() -> void:
	get_tree().paused = false


func test_menu_has_a_codex_button_and_hidden_codex_panel() -> void:
	var menu := _menu()
	assert_not_null(menu.codex_button)
	assert_eq(menu.codex_button.text, "FUSION CODEX")
	assert_true(menu.codex is CodexPanel, "pause menu reuses the SPP-2 CodexPanel")
	assert_false(menu.codex.visible, "codex starts hidden")


func test_show_codex_opens_with_the_given_profile_and_close_returns() -> void:
	var menu := _menu()
	EventBus.pause_toggled.emit(true)
	var recipes := FusionLibrary.recipes()
	assert_gt(recipes.size(), 0)
	menu.show_codex(_profile([recipes[0].id]))
	assert_true(menu.codex_open(), "codex is shown")
	assert_false(menu.center.visible, "pause buttons hide behind the codex")
	assert_eq(menu.codex.discovered_count(), 1, "codex reads the profile it was opened with")
	menu.codex.close()
	assert_false(menu.codex_open())
	assert_true(menu.center.visible, "pause buttons come back")
	assert_true(menu.visible, "closing the codex does not resume")


func test_closing_the_pause_menu_hides_the_codex() -> void:
	var menu := _menu()
	EventBus.pause_toggled.emit(true)
	menu.show_codex(_profile([]))
	EventBus.pause_toggled.emit(false)
	assert_false(menu.codex.visible)
	assert_true(menu.center.visible)
