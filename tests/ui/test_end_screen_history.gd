extends GutTest
## WIRE-RH: a finished human run lands in RunHistory, bot runs never write,
## and the results screen lists the three most recent runs (nothing at all
## when the log is empty). Every test uses a temp history file, never the
## player's user://run_history.json.

const TEMP := "user://test_end_screen_history.json"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func _record(score: int, at_unix: int, won: bool = false) -> Dictionary:
	return {
		"score": score,
		"mode": "normal",
		"seed": score,
		"sector_reached": 2,
		"duration_s": float(at_unix),
		"won": won,
		"lives_lost": 1,
		"at_unix": at_unix,
	}


func _main() -> Node:
	return add_child_autofree(preload("res://src/core/main.tscn").instantiate())


func _run_stats() -> Dictionary:
	return {"seed": 7, "score": 999, "kills": 3, "max_chain": 1, "grazes": 0,
		"capsules": 0, "sector": 2, "total_sectors": 3, "upgrades": []}


func _history_labels(screen: Node) -> Array[Label]:
	var out: Array[Label] = []
	var box := screen.find_child("History", true, false)
	if box == null:
		return out
	for child in box.get_children():
		if child is Label:
			out.append(child as Label)
	return out


func test_run_end_appends_history_when_not_read_only() -> void:
	var main := _main()
	var rc: RunController = main.get_node("RunController")
	rc.autoplay = false
	rc.profile.read_only = false
	rc.history_path = TEMP
	EventBus.start_requested.emit(9)
	rc.world.score.score = 4321
	rc.world.stats["deaths"] = 2
	rc._on_sector_finished(false)
	var history := RunHistory.new()
	assert_eq(history.load(TEMP), OK, "the run end writes the history file")
	var records := history.records()
	assert_eq(records.size(), 1)
	assert_eq(int(records[0]["score"]), 4321)
	assert_eq(String(records[0]["mode"]), "normal")
	assert_eq(int(records[0]["seed"]), 9)
	assert_eq(int(records[0]["sector_reached"]), rc.run.sector + 1)
	assert_almost_eq(float(records[0]["duration_s"]), 0.0, 0.001)
	assert_false(bool(records[0]["won"]))
	assert_eq(int(records[0]["lives_lost"]), 2)
	assert_true(int(records[0]["at_unix"]) > 0, "the caller stamps the record")
	main.get_tree().paused = false


func test_autoplay_run_does_not_write_history() -> void:
	var main := _main()
	var rc: RunController = main.get_node("RunController")
	rc.autoplay = true
	rc.profile.read_only = true
	rc.history_path = TEMP
	EventBus.start_requested.emit(5)
	rc._end_run(true)
	assert_false(FileAccess.file_exists(TEMP), "bot runs never write the history")
	main.get_tree().paused = false


func test_end_screen_shows_recent_rows() -> void:
	var screen: EndScreen = add_child_autofree(preload("res://src/ui/end_screen.tscn").instantiate())
	var history := RunHistory.new()
	history.add(_record(1000, 10, false))
	history.add(_record(1100, 20, true))
	history.add(_record(1200, 30, false))
	history.add(_record(1300, 40, true))
	screen.history = history
	EventBus.run_ended.emit(false, _run_stats())
	var labels := _history_labels(screen)
	assert_eq(labels.size(), EndScreen.HISTORY_LIMIT, "up to three past runs")
	assert_string_contains(labels[0].text, "1,300")
	assert_string_contains(labels[0].text, "WIN")
	assert_string_contains(labels[1].text, "1,200")
	assert_string_contains(labels[2].text, "1,100")
	assert_false(labels[2].text.contains("1,000"), "the oldest run drops off")


func test_end_screen_unchanged_with_empty_history() -> void:
	var screen: EndScreen = add_child_autofree(preload("res://src/ui/end_screen.tscn").instantiate())
	screen.history = RunHistory.new()
	var column: Node = screen.stats_label.get_parent()
	var before := column.get_child_count()
	EventBus.run_ended.emit(false, _run_stats())
	assert_eq(screen.title.text, "GAME OVER")
	assert_eq(column.get_child_count(), before, "no history container for an empty log")
	assert_eq(_history_labels(screen).size(), 0)
	assert_null(screen.find_child("History", true, false))
