extends GutTest
## The menu shell is reached from the title, pause menu and a live run.
## These tests drive the real scenes, not the modules on their own.

const DIR := "user://test_meta_wire"
const MAIN := preload("res://src/core/main.tscn")
const TITLE := preload("res://src/ui/title_screen.tscn")

var _auto_fire := true


func before_each() -> void:
	_auto_fire = Settings.instance().auto_fire
	_reset_shared_state()
	DirAccess.make_dir_recursive_absolute(DIR)
	_point_paths()
	_wipe()


func after_each() -> void:
	var shells: Array[MetaShell] = []
	_collect_shells(self, shells)
	for shell in shells:
		if is_instance_valid(shell):
			shell.release_session()
			if shell.get_parent() == self:
				shell.free()
	Settings.instance().auto_fire = _auto_fire
	Engine.time_scale = 1.0
	AccessibilityOptions.live = null
	if InputMap.has_action("fire"):
		Input.action_release("fire")
	if InputMap.has_action("move_right"):
		Input.action_release("move_right")
	_clear_paths()
	_wipe()
	_reset_shared_state()


func test_title_seed_code_weekly_and_focus_chain() -> void:
	var title := _title()
	var shell := _shell_of(title)
	assert_eq(shell.scores_button.text, MetaShell.loc_key("meta.scores"))
	assert_eq(title.start_button.focus_neighbor_right, shell.scores_button.get_path())
	assert_eq(shell.continue_button.focus_mode, Control.FOCUS_NONE)
	assert_eq(shell.replay_button.focus_mode, Control.FOCUS_NONE)
	MetaShell.strings().clear_missing_keys()
	MetaShell.loc_key("meta.scores")
	assert_false(MetaShell.strings().missing_keys().has("meta.scores"))
	var info := shell.weekly_info()
	var date := DailySeed.date_from_unix(int(Time.get_unix_time_from_system()))
	assert_eq(int(info["daily_seed"]), DailySeed.seed_for_date(int(date["year"]), int(date["month"]), int(date["day"])))
	assert_eq(int(info["weekly_seed"]), DailySeed.seed_for_week(int(date["year"]), int(date["month"]), int(date["day"])))
	shell.open_seed()
	assert_string_contains(shell.overlay.body.text, String(info["week"]))
	assert_string_contains(shell.overlay.body.text, "not granted")
	var cancel := InputEventAction.new()
	cancel.action = &"ui_cancel"
	cancel.pressed = true
	shell.overlay._input(cancel)
	assert_false(shell.is_open())
	watch_signals(EventBus)
	title.seed_edit.text = "NOT-A-CODE"
	title._start()
	assert_signal_not_emitted(EventBus, "start_requested")
	assert_eq(title.prompt.text, MetaShell.loc_key("meta.bad_code"))
	var code := SeedCode.encode({"seed": 4242, "mode": "pressure", "pressure": 2, "modifier_ids": []}, {})
	title.seed_edit.text = code
	title.start_button.pressed.emit()
	assert_signal_emitted_with_parameters(EventBus, "start_requested", [4242])
	assert_signal_emitted_with_parameters(EventBus, "run_options_changed", [2, false])
	shell.start_weekly()
	assert_signal_emitted_with_parameters(EventBus, "start_requested", [int(info["weekly_seed"])])


func test_access_options_persist_and_cut_flashes() -> void:
	var hud := Hud.new()
	hud.name = "Hud"
	add_child_autofree(hud)
	var title := _title()
	var shell := _shell_of(title)
	var before := Palette.DANGER
	shell.access.large_hud = true
	assert_gt(hud.scale.x, 1.0)
	shell.access.colorblind_mode = AccessibilityOptions.ColorblindMode.DEUTERANOPIA
	assert_ne(Palette.DANGER, before)
	shell.access.flash_reduction = true
	var loaded := AccessibilityOptions.new()
	assert_eq(loaded.load(MetaShell.access_path), OK)
	assert_true(loaded.large_hud)
	assert_eq(loaded.colorblind_mode, AccessibilityOptions.ColorblindMode.DEUTERANOPIA)
	assert_true(loaded.flash_reduction)
	var stack := PostStack.new()
	add_child_autofree(stack)
	EventBus.post_pulse_requested.emit(0.2, 0.8, 0.2)
	assert_almost_eq(float(stack.get("_flash_peak")), 0.0, 0.001)
	shell.release_session()
	assert_eq(Palette.DANGER, before)


func test_main_scene_reaches_scores_bestiary_hints_replay_and_resume() -> void:
	var main: Node = add_child_autofree(MAIN.instantiate())
	await get_tree().process_frame
	var shell := main.get_node("UI/MetaShell") as MetaShell
	var hud := main.get_node("UI/Hud") as Hud
	var end := main.get_node("UI/EndScreen") as EndScreen
	var pause := main.get_node("UI/PauseMenu") as PauseMenu
	var rc := main.get_node("RunController") as RunController
	assert_not_null(shell)
	var bestiary_btn := pause.menu.get_node("BestiaryButton") as Button
	assert_eq(bestiary_btn.text, MetaShell.loc_key("meta.bestiary"))
	assert_lt(bestiary_btn.get_index(), pause.quit_button.get_index())
	rc.start_run(11)
	assert_eq(rc.state, RunController.State.PLAYING)
	var human := rc.world.controller.intent_source as HumanIntent
	assert_true(human.follow_settings)
	rc.world.running = false
	Settings.instance().auto_fire = false
	shell.access.hold_to_fire_toggle = true
	assert_false(human.read(rc.world.ctx, false).fire)
	Input.action_press("fire")
	assert_true(human.read(rc.world.ctx, false).fire)
	await get_tree().process_frame
	Input.action_release("fire")
	assert_true(human.read(rc.world.ctx, false).fire)
	rc.world.running = true
	EventBus.pickup_collected.emit(&"capsule", Vector2.ZERO)
	assert_eq(shell.last_hint, String(HintScheduler.HINTS[0]["text"]))
	assert_eq(hud.hint_text, shell.last_hint)
	EventBus.enemy_destroyed.emit(&"dart", Vector2.ZERO, 10)
	assert_eq(int(shell.bestiary.entry(&"dart").get("kills", 0)), 1)
	shell._physics_process(1.0 / 60.0)
	assert_gt(shell.minimap.revealed_ratio(), 0.0)
	assert_true(shell.minimap_view.active)
	assert_true(shell.save_snapshot(), str(RunSnapshot.last_errors))
	shell.quit_to_title()
	assert_eq(rc.state, RunController.State.TITLE)
	assert_true(shell.continue_run())
	assert_eq(rc.state, RunController.State.PLAYING)
	assert_eq(rc.run.run_seed, 11)
	assert_null(rc.resume_state)
	var tape := InputRecording.new(11, "normal", 0)
	tape.record(int(InputRecording.BTN["right"]), Vector2.ZERO)
	rc.replay_recording = tape
	rc.start_run(11)
	assert_true(rc.world.controller.intent_source is ReplayIntent)
	var played: PlayerIntent = rc.world.controller.intent_source.read(rc.world.ctx, false)
	assert_gt(played.move.x, 0.0)
	shell.set_telemetry(true)
	EventBus.enemy_destroyed.emit(&"walker", Vector2.ZERO, 10)
	var prior := RunHistory.new()
	prior.load(rc.history_path)
	var prior_n := prior.size()
	rc.run.score = 5000
	rc._end_run(false)
	await get_tree().process_frame
	assert_eq(shell.history.size(), prior_n + 1)
	var last_v: Variant = shell.history.records()[shell.history.size() - 1]
	assert_true(last_v is Dictionary)
	var last: Dictionary = last_v
	assert_eq(int(last.get("score", -1)), 5000)
	assert_eq(shell.leaderboard.top("normal").size(), 1)
	assert_eq(shell.last_rank, 1)
	assert_string_contains(end.stats_label.text, "5000")
	assert_string_contains(end.detail.text, "5,000")
	var history_box := end.find_child("History", true, false) as VBoxContainer
	assert_not_null(history_box)
	assert_gt(history_box.get_child_count(), 0)
	var decoded := SeedCode.decode(end.share.text, {})
	assert_eq(int(decoded.get("seed", -1)), 11)
	shell.open_bestiary()
	assert_string_contains(shell.overlay.body.text, shell.enemy_label("dart"))
	shell.open_scores()
	assert_string_contains(shell.overlay.body.text, "5,000")
	assert_string_contains(shell.overlay.body.text, "PILOT")
	var csv := FileAccess.get_file_as_string(MetaShell.telemetry_path)
	assert_string_contains(csv, RunTelemetry.CSV_HEADER)
	var kills := 0
	for key in shell.telemetry.summary():
		kills += int((shell.telemetry.summary()[key] as Dictionary).get("kills", 0))
	assert_gte(kills, 1)
	assert_false(csv.contains("http"))


func test_history_file_is_reset_between_runs() -> void:
	var history := RunHistory.new()
	for i in RunHistory.MAX_RECORDS:
		history.add({"score": i, "mode": "normal", "seed": i})
	assert_eq(history.size(), RunHistory.MAX_RECORDS)
	assert_eq(history.save(RunController.HISTORY_TEST_PATH), OK)
	_reset_shared_state()
	var loaded := RunHistory.new()
	loaded.load(RunController.HISTORY_TEST_PATH)
	assert_eq(loaded.size(), 0)


func _title() -> TitleScreen:
	return add_child_autofree(TITLE.instantiate()) as TitleScreen


func _shell_of(title: TitleScreen) -> MetaShell:
	return title.get_parent().get_node("MetaShell") as MetaShell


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
	MetaShell.record_in_headless = false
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
	var files: Array[String] = ["history.json", "bestiary.json", "access.cfg", "hints.json", "telemetry.csv", "snapshot.json", "replay.bin", "board.json", "prefs.cfg"]
	for file_name in files:
		var path := DIR + "/" + file_name
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


func _reset_shared_state() -> void:
	_remove_file(RunController.HISTORY_TEST_PATH)
	_remove_dir_contents(MetaShell.SCRATCH_DIR)


func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _remove_dir_contents(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if file_name != "." and file_name != "..":
			var child_path := path.path_join(file_name)
			if dir.current_is_dir():
				_remove_dir_contents(child_path)
				DirAccess.remove_absolute(ProjectSettings.globalize_path(child_path))
			else:
				_remove_file(child_path)
		file_name = dir.get_next()
	dir.list_dir_end()


func _collect_shells(node: Node, out: Array[MetaShell]) -> void:
	if node is MetaShell:
		out.append(node as MetaShell)
	for child in node.get_children():
		_collect_shells(child, out)
