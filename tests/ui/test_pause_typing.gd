extends GutTest
## TYP-15: the pause / settings menu exposes the typing-mode difficulty ladder,
## the typing-segment toggle, and the speed / text-scale sliders, reading from
## and writing back to Settings.

const SCENE := preload("res://src/ui/pause_menu.tscn")
const TMP_PATH := "user://test_pause_typing_settings.cfg"

var _original_path := ""
var _original_difficulty := Settings.DEFAULT_TYPING_DIFFICULTY
var _original_segments := Settings.DEFAULT_TYPING_SEGMENTS
var _original_speed := Settings.DEFAULT_TYPING_SPEED
var _original_text_scale := Settings.DEFAULT_TYPING_TEXT_SCALE


func before_each() -> void:
	var settings := Settings.instance()
	_original_path = settings.path
	_original_difficulty = settings.typing_difficulty
	_original_segments = settings.typing_segments_enabled
	_original_speed = settings.typing_speed_scale
	_original_text_scale = settings.typing_text_scale
	settings.path = TMP_PATH


func after_each() -> void:
	var settings := Settings.instance()
	settings.typing_difficulty = _original_difficulty
	settings.typing_segments_enabled = _original_segments
	settings.typing_speed_scale = _original_speed
	settings.typing_text_scale = _original_text_scale
	settings.path = _original_path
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


func test_typing_controls_exist() -> void:
	var menu := _menu()
	assert_not_null(menu.typing_difficulty_option)
	assert_not_null(menu.typing_segments_toggle)
	assert_not_null(menu.typing_speed_slider)
	assert_not_null(menu.typing_text_slider)
	assert_eq(menu.typing_difficulty_option.get_item_count(), 4)
	assert_true(menu.settings_panel.is_ancestor_of(menu.typing_difficulty_option))
	assert_true(menu.settings_panel.is_ancestor_of(menu.typing_segments_toggle))
	assert_true(menu.settings_panel.is_ancestor_of(menu.typing_speed_slider))
	assert_true(menu.settings_panel.is_ancestor_of(menu.typing_text_slider))
	assert_not_null(menu.settings_panel.get_node_or_null("TypingHeading"))
	assert_almost_eq(menu.typing_speed_slider.min_value, 0.5, 0.001)
	assert_almost_eq(menu.typing_speed_slider.max_value, 1.5, 0.001)
	assert_almost_eq(menu.typing_speed_slider.step, 0.05, 0.001)
	assert_almost_eq(menu.typing_text_slider.min_value, 1.0, 0.001)
	assert_almost_eq(menu.typing_text_slider.max_value, 1.5, 0.001)
	assert_almost_eq(menu.typing_text_slider.step, 0.05, 0.001)


func test_typing_controls_reflect_settings() -> void:
	var settings := Settings.instance()
	settings.typing_difficulty = 1
	settings.typing_segments_enabled = false
	settings.typing_speed_scale = 0.75
	settings.typing_text_scale = 1.25

	var menu := _menu()
	_open_settings(menu)
	assert_eq(menu.typing_difficulty_option.selected, 1)
	assert_false(menu.typing_segments_toggle.button_pressed)
	assert_almost_eq(menu.typing_speed_slider.value, 0.75, 0.001)
	assert_almost_eq(menu.typing_text_slider.value, 1.25, 0.001)
	assert_eq(menu.typing_speed_value.text, "75%")
	assert_eq(menu.typing_text_value.text, "125%")


func test_difficulty_option_writes_setting() -> void:
	var menu := _menu()
	_open_settings(menu)
	menu.typing_difficulty_option.select(3)
	menu.typing_difficulty_option.item_selected.emit(3)
	assert_eq(Settings.instance().typing_difficulty, 3)
	menu.typing_difficulty_option.select(0)
	menu.typing_difficulty_option.item_selected.emit(0)
	assert_eq(Settings.instance().typing_difficulty, 0)


func test_segments_toggle_writes_setting() -> void:
	var menu := _menu()
	_open_settings(menu)
	menu.typing_segments_toggle.button_pressed = false
	assert_false(Settings.instance().typing_segments_enabled)
	menu.typing_segments_toggle.button_pressed = true
	assert_true(Settings.instance().typing_segments_enabled)


func test_speed_and_text_sliders_write_settings() -> void:
	var menu := _menu()
	_open_settings(menu)
	menu.typing_speed_slider.value = 1.25
	assert_almost_eq(Settings.instance().typing_speed_scale, 1.25, 0.001)
	assert_eq(menu.typing_speed_value.text, "125%")
	menu.typing_text_slider.value = 1.2
	assert_almost_eq(Settings.instance().typing_text_scale, 1.2, 0.001)
	assert_eq(menu.typing_text_value.text, "120%")


func test_difficulty_labels_match_the_design() -> void:
	var expected: Array[String] = ["Super Easy", "Easy", "Medium", "Hard"]
	assert_eq(PauseMenu.TYPING_LABELS, expected)
	assert_eq(TypingSettings.DIFFICULTY_NAMES, expected)
	var menu := _menu()
	assert_eq(menu.typing_difficulty_option.get_item_count(), expected.size())
	for index in expected.size():
		assert_eq(menu.typing_difficulty_option.get_item_text(index), expected[index])
