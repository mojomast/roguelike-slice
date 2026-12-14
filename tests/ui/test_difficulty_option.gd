extends GutTest
## DIFF-MODES: the title run-options control and the pause-menu option both
## write the persisted difficulty setting.

const SCENE := preload("res://src/ui/pause_menu.tscn")
const TEMP := "user://test_difficulty_option.cfg"

var _settings: Settings
var _old_path: String
var _old_difficulty: int


func before_each() -> void:
	_wipe()
	_settings = Settings.instance()
	_old_path = _settings.path
	_old_difficulty = _settings.difficulty
	_settings.path = TEMP
	_settings.difficulty = DifficultyLevel.Id.NORMAL


func after_each() -> void:
	get_tree().paused = false
	_settings.difficulty = _old_difficulty
	_settings.path = _old_path
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func test_run_options_set_difficulty_updates_the_setting() -> void:
	var panel := RunOptionsPanel.new()
	panel.set_difficulty(DifficultyLevel.Id.EASY)
	assert_eq(_settings.difficulty, DifficultyLevel.Id.EASY)
	var loaded := Settings.new()
	loaded.path = TEMP
	assert_eq(loaded.load(), OK)
	assert_eq(loaded.difficulty, DifficultyLevel.Id.EASY, "the title control saves the choice")
	panel.cycle_difficulty(1)
	assert_eq(_settings.difficulty, DifficultyLevel.Id.NORMAL)
	panel.cycle_difficulty(-1)
	assert_eq(_settings.difficulty, DifficultyLevel.Id.EASY)
	panel.set_difficulty(DifficultyLevel.Id.STORY)
	panel.cycle_difficulty(-1)
	assert_eq(_settings.difficulty, DifficultyLevel.Id.HARD, "[ wraps from Story back to Hard")
	panel.free()


func test_pause_menu_difficulty_option_updates_the_setting() -> void:
	var menu := SCENE.instantiate() as PauseMenu
	add_child_autofree(menu)
	assert_not_null(menu.difficulty_option)
	assert_eq(menu.difficulty_option.selected, DifficultyLevel.Id.NORMAL)
	assert_eq(menu.difficulty_option.item_count, DifficultyLevel.COUNT)
	menu.difficulty_option.item_selected.emit(DifficultyLevel.Id.HARD)
	assert_eq(_settings.difficulty, DifficultyLevel.Id.HARD)
	var loaded := Settings.new()
	loaded.path = TEMP
	assert_eq(loaded.load(), OK)
	assert_eq(loaded.difficulty, DifficultyLevel.Id.HARD, "the pause option saves the choice")
	_settings.difficulty = DifficultyLevel.Id.STORY
	assert_eq(menu.difficulty_option.selected, DifficultyLevel.Id.STORY,
		"the option follows the setting")
