extends GutTest
## TST-COVER-C: DifficultyBridge owns one DifficultyDirector for a run. It
## stays off unless accessibility opts into dynamic difficulty, and a steady
## lock forces the identity multipliers even when dynamic difficulty is asked for.

func test_off_by_default() -> void:
	var bridge := DifficultyBridge.new()
	assert_false(bridge.director.enabled, "a fresh bridge leaves dynamic difficulty off")
	assert_eq(bridge.spawn_rate(), 1.0, "the identity spawn rate")
	assert_eq(bridge.bullet_speed(), 1.0, "the identity bullet speed")
	assert_eq(bridge.drop_bonus(), 0.0, "no drop bonus")


func test_steady_locks_dynamic_off() -> void:
	var bridge := DifficultyBridge.new()
	bridge.configure(true, true)
	assert_false(bridge.director.enabled, "steady difficulty wins over dynamic difficulty")
	assert_eq(bridge.spawn_rate(), 1.0, "the identity multiplier holds")
	assert_eq(bridge.bullet_speed(), 1.0)
	assert_eq(bridge.drop_bonus(), 0.0)

	bridge.configure(true, false)
	assert_true(bridge.director.enabled, "dynamic difficulty without the lock is enabled")
	bridge.configure(false, false)
	assert_false(bridge.director.enabled, "dynamic difficulty off leaves it disabled")


func test_begin_sector_keeps_enabled_flag_and_resets_director() -> void:
	var bridge := DifficultyBridge.new()
	bridge.configure(true, false)
	bridge.note_kill()
	bridge.tick(0.1)
	var previous := bridge.director
	assert_gt(previous.intensity(), DifficultyDirector.MIN_INTENSITY,
		"a kill registers while dynamic difficulty is on")

	bridge.begin_sector()
	assert_ne(bridge.director, previous, "a new sector gets a fresh director")
	assert_true(bridge.director.enabled, "the enabled flag survives the reset")
	assert_eq(bridge.director.intensity(), DifficultyDirector.MIN_INTENSITY,
		"intensity starts over for the new sector")

	bridge.configure(false, false)
	bridge.begin_sector()
	assert_false(bridge.director.enabled, "the disabled flag also survives the reset")
