extends GutTest


func _kill_n(tracker: KillStreakTracker, count: int, start_s: float, step_s: float) -> void:
	for i in count:
		tracker.on_kill(start_s + float(i) * step_s)


func test_streak_grows_within_gap() -> void:
	var t := KillStreakTracker.new()
	assert_eq(t.current(), 0)
	assert_eq(t.best(), 0)

	var now := 0.0
	for i in 4:
		var reached := t.on_kill(now)
		assert_eq(reached.size(), 0, "no milestone below the first threshold")
		assert_eq(t.current(), i + 1)
		now += KillStreakTracker.GAP_S

	assert_eq(t.current(), 4, "a kill exactly GAP_S later still chains")
	assert_eq(t.best(), 4)


func test_streak_breaks_after_gap_or_hit() -> void:
	var t := KillStreakTracker.new()
	watch_signals(t)
	t.on_kill(0.0)
	t.on_kill(0.4)
	t.on_kill(0.9)
	assert_eq(t.current(), 3)

	# Let the gap expire without another kill: tick alone ends the streak.
	t.tick(0.9 + KillStreakTracker.GAP_S + 0.01)
	assert_eq(t.current(), 0, "an expired gap breaks the streak")
	assert_signal_emitted_with_parameters(t, "streak_broken", [3])

	# A kill arriving after the gap starts a fresh streak at one.
	t.on_kill(10.0)
	assert_eq(t.current(), 1)

	# A hit ends a live streak at once.
	t.on_kill(10.2)
	assert_eq(t.current(), 2)
	t.on_hit_taken()
	assert_eq(t.current(), 0, "taking a hit breaks the streak")
	assert_signal_emit_count(t, "streak_broken", 2)

	# A lone kill is not a streak worth reporting.
	var lone := KillStreakTracker.new()
	watch_signals(lone)
	lone.on_kill(0.0)
	lone.on_hit_taken()
	assert_eq(lone.current(), 0)
	assert_signal_not_emitted(lone, "streak_broken")


func test_milestones_fire_once() -> void:
	var t := KillStreakTracker.new()
	var now := 0.0

	var to_ten: Array[StringName] = []
	for i in 10:
		to_ten.append_array(t.on_kill(now))
		now += 0.25
	assert_eq(to_ten.size(), 1)
	assert_eq(to_ten[0], &"streak_10")

	var same_streak: Array[StringName] = []
	for i in 9:
		same_streak.append_array(t.on_kill(now))
		now += 0.25
	assert_eq(t.current(), 19)
	assert_eq(same_streak.size(), 0, "streak_10 does not fire twice in one streak")

	for i in 6:
		same_streak.append_array(t.on_kill(now))
		now += 0.25
	assert_eq(t.current(), 25)
	assert_eq(same_streak.size(), 1)
	assert_eq(same_streak[0], &"streak_25")

	# A new streak may award the same milestone id again, once.
	t.on_hit_taken()
	var again: Array[StringName] = []
	for i in 10:
		again.append_array(t.on_kill(now))
		now += 0.25
	assert_eq(again.size(), 1)
	assert_eq(again[0], &"streak_10")


func test_best_is_kept_after_reset_streak() -> void:
	var t := KillStreakTracker.new()
	_kill_n(t, 5, 0.0, 0.1)
	assert_eq(t.best(), 5)

	t.on_hit_taken()
	assert_eq(t.current(), 0)
	assert_eq(t.best(), 5, "best survives a broken streak")

	_kill_n(t, 3, 10.0, 0.1)
	assert_eq(t.best(), 5, "a shorter streak does not lower best")

	t.reset_run()
	assert_eq(t.current(), 0)
	assert_eq(t.best(), 0, "a new run clears best")
	assert_eq(t.on_kill(20.0).size(), 0)
	assert_eq(t.current(), 1)
