extends GutTest
## Pause menu exposes the existing gore_intensity setting as a four-step
## Off / Low / Medium / High control and writes changes back to Settings.

const SCENE := preload("res://src/ui/pause_menu.tscn")
const TMP_PATH := "user://test_pause_menu_gore_settings.cfg"

var _original_gore := Settings.DEFAULT_GORE_INTENSITY


func before_each() -> void:
	_original_gore = Settings.instance().gore_intensity
	Settings.instance().path = TMP_PATH


func after_each() -> void:
	Settings.instance().gore_intensity = _original_gore
	get_tree().paused = false
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(TMP_PATH)


func _menu() -> PauseMenu:
	var menu := SCENE.instantiate() as PauseMenu
	add_child_autofree(menu)
	return menu


func _open_settings(menu: PauseMenu) -> void:
	EventBus.pause_toggled.emit(true)
	menu.settings_button.pressed.emit()


func test_pause_menu_has_gore_control() -> void:
	var menu := _menu()
	assert_not_null(menu.gore_option)
	assert_eq(menu.gore_option.get_item_count(), 4)
	assert_eq(menu.gore_option.get_item_text(0), "Off")
	assert_eq(menu.gore_option.get_item_text(1), "Low")
	assert_eq(menu.gore_option.get_item_text(2), "Medium")
	assert_eq(menu.gore_option.get_item_text(3), "High")
	assert_true(menu.settings_panel.is_ancestor_of(menu.gore_option))


func test_gore_control_shows_current_intensity() -> void:
	Settings.instance().gore_intensity = 2
	var menu := _menu()
	_open_settings(menu)
	assert_eq(menu.gore_option.selected, 2)
	assert_eq(menu.gore_option.get_item_text(menu.gore_option.selected), "Medium")


func test_changing_gore_control_updates_settings() -> void:
	var menu := _menu()
	_open_settings(menu)
	menu.gore_option.select(1)
	menu.gore_option.item_selected.emit(1)
	assert_eq(Settings.instance().gore_intensity, 1)
	menu.gore_option.select(0)
	menu.gore_option.item_selected.emit(0)
	assert_eq(Settings.instance().gore_intensity, 0)
