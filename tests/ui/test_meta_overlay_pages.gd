extends GutTest
## TST-COVER-C: MetaOverlay renders the scores and bestiary pages and closes.
## Paths are pointed at a temp folder the same way tests/ui/test_meta_shell.gd
## isolates the real shell.

const DIR := "user://test_meta_overlay_pages"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_point_paths()
	_wipe()


func after_each() -> void:
	MetaShell.record_in_headless = false
	_clear_paths()
	Engine.time_scale = 1.0
	AccessibilityOptions.live = null
	_wipe()


func test_open_scores_and_bestiary_pages_show_text() -> void:
	var shell := add_child_autofree(MetaShell.new()) as MetaShell
	assert_not_null(shell.overlay, "the shell builds its overlay")
	assert_not_null(shell.overlay.body, "the overlay builds its body label")

	shell.open_scores()
	assert_true(shell.overlay.visible, "the scores page opens")
	assert_eq(shell.overlay.title_label.text, MetaShell.loc_key("meta.scores"))
	assert_ne(shell.overlay.body.text, "", "the scores page has body text")
	assert_string_contains(shell.overlay.body.text, MetaShell.loc_key("meta.board"))
	shell.overlay.hide_page()
	assert_false(shell.overlay.visible, "closing hides the page")

	shell.open_bestiary()
	assert_true(shell.overlay.visible, "the bestiary page opens")
	assert_eq(shell.overlay.title_label.text, MetaShell.loc_key("meta.bestiary"))
	assert_ne(shell.overlay.body.text, "", "the bestiary page has body text")
	assert_string_contains(shell.overlay.body.text,
		MetaShell.loc_key("meta.bestiary_count", {
			"seen": shell.bestiary.discovered_count(),
			"total": shell.enemy_total(),
		}))
	shell.overlay.hide_page()
	assert_false(shell.is_open(), "the overlay closes")

	shell.free()
	await get_tree().process_frame
	assert_false(is_instance_valid(shell), "freeing the shell cleans up")


func _point_paths() -> void:
	MetaShell.record_in_headless = true
	MetaShell.history_path = DIR + "/history.json"
	MetaShell.bestiary_path = DIR + "/bestiary.json"
	MetaShell.access_path = DIR + "/access.cfg"
	MetaShell.hint_path = DIR + "/hints.json"
	MetaShell.telemetry_path = DIR + "/telemetry.csv"
	MetaShell.snapshot_path = DIR + "/snapshot.json"
	MetaShell.replay_path = DIR + "/replay.bin"
	MetaShell.board_path = DIR + "/board.json"
	MetaShell.prefs_path = DIR + "/prefs.cfg"


func _clear_paths() -> void:
	MetaShell.history_path = ""
	MetaShell.bestiary_path = ""
	MetaShell.access_path = ""
	MetaShell.hint_path = ""
	MetaShell.telemetry_path = ""
	MetaShell.snapshot_path = ""
	MetaShell.replay_path = ""
	MetaShell.board_path = ""
	MetaShell.prefs_path = ""


func _wipe() -> void:
	var files: Array[String] = [
		"history.json", "bestiary.json", "access.cfg", "hints.json", "telemetry.csv",
		"snapshot.json", "replay.bin", "board.json", "prefs.cfg",
	]
	for file_name in files:
		var path := DIR + "/" + file_name
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
