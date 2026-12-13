extends GutTest


func _def(id: String, stat: String, op: String, threshold: float) -> UnlockDef:
	var def := UnlockDef.new()
	def.id = id
	def.title = id.capitalize()
	def.description = "Test unlock"
	def.stat = stat
	def.op = op
	def.threshold = threshold
	return def


func test_unlock_fires_once() -> void:
	var tracker := UnlockTracker.new(false)
	tracker.register(_def("first_win", "runs_won", ">=", 1.0))
	assert_eq(tracker.evaluate({"runs_won": 0}), [])
	assert_eq(tracker.evaluate({"runs_won": 1}), ["first_win"])
	assert_eq(tracker.evaluate({"runs_won": 2}), [])
	assert_true(tracker.is_unlocked("first_win"))
	assert_eq(tracker.unlocked_ids(), ["first_win"])


func test_condition_kinds() -> void:
	var tracker := UnlockTracker.new(false)
	tracker.register(_def("at_least", "runs_played", ">=", 2.0))
	tracker.register(_def("above", "best_score", ">", 2.0))
	tracker.register(_def("exact", "fusions_ignited", "==", 2.0))
	assert_eq(
		tracker.evaluate({"runs_played": 2, "best_score": 2, "fusions_ignited": 2}),
		["at_least", "exact"]
	)
	assert_eq(
		tracker.evaluate({"runs_played": 1, "best_score": 3, "fusions_ignited": 1}),
		["above"]
	)


func test_state_round_trip() -> void:
	var tracker := UnlockTracker.new(false)
	tracker.register(_def("first_win", "runs_won", ">=", 1.0))
	tracker.register(_def("five_wins", "runs_won", ">=", 5.0))
	tracker.evaluate({"runs_won": 1})
	var restored := UnlockTracker.new(false)
	restored.register(_def("first_win", "runs_won", ">=", 1.0))
	restored.register(_def("five_wins", "runs_won", ">=", 5.0))
	restored.from_dict(tracker.to_dict())
	assert_eq(restored.unlocked_ids(), ["first_win"])
	assert_true(restored.is_unlocked("first_win"))
	assert_false(restored.is_unlocked("five_wins"))
	assert_eq(restored.evaluate({"runs_won": 5}), ["five_wins"])
	assert_eq(restored.to_dict(), {"unlocked": ["first_win", "five_wins"]})


func test_progress_is_clamped() -> void:
	var tracker := UnlockTracker.new(false)
	tracker.register(_def("ten_runs", "runs_played", ">=", 10.0))
	assert_eq(tracker.progress("ten_runs", {"runs_played": -5}), 0.0)
	assert_eq(tracker.progress("ten_runs", {"runs_played": 5}), 0.5)
	assert_eq(tracker.progress("ten_runs", {"runs_played": 50}), 1.0)
	assert_eq(tracker.progress("missing", {"runs_played": 5}), 0.0)
	tracker.evaluate({"runs_played": 10})
	assert_eq(tracker.progress("ten_runs", {"runs_played": 0}), 1.0)
