extends GutTest

const TEMP := "user://test_end_screen_achievements.cfg"
const END_SCREEN := preload("res://src/ui/end_screen.tscn")


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func test_new_unlock_line_appears_and_old_ones_do_not() -> void:
	var screen: EndScreen = add_child_autofree(END_SCREEN.instantiate())
	screen.achievement_tracker = AchievementTracker.new(TEMP)
	screen._on_run_ended(false, _stats(100))
	var label := screen.find_child("Achievements", true, false) as Label
	assert_not_null(label)
	assert_eq(label.text, "ACHIEVEMENT: Centurion")
	assert_true(screen.scroll.is_ancestor_of(label), "the unlock line stays inside the scroll area")
	screen._on_run_ended(false, _stats(500))
	label = screen.find_child("Achievements", true, false) as Label
	assert_not_null(label)
	assert_eq(label.text, "ACHIEVEMENT: Exterminator")
	assert_false(label.text.contains("Centurion"), "an older unlock is not announced again")
	screen._on_run_ended(false, _stats(500))
	assert_null(screen.find_child("Achievements", true, false), "no new unlock means no achievement line")


func _stats(kills: int) -> Dictionary:
	return {
		"seed": 7,
		"score": 10,
		"kills": kills,
		"max_chain": 0,
		"grazes": 0,
		"capsules": 0,
		"deaths": 1,
		"sectors_cleared": 0,
		"sector": 1,
		"total_sectors": 5,
		"upgrades": [],
		"relics": "",
		"endless_waves": 0,
	}


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
