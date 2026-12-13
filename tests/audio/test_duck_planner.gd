extends GutTest
## AUDMIX-1: DuckPlanner ducks the music under high-priority cues and caps
## simultaneous SFX voices per channel. Pure logic, no AudioServer or Node tree.

const STEP_S := 1.0 / 60.0


func _planner() -> DuckPlanner:
	return DuckPlanner.new()


## Advance the planner by `seconds` from `start_s` and report the smoothed dB.
func _run_for(planner: DuckPlanner, start_s: float, seconds: float) -> float:
	var now := start_s
	var left := seconds
	while left > 0.0:
		var dt := minf(left, STEP_S)
		planner.step(dt)
		now += dt
		left -= dt
	return planner.target_music_db(now)


func test_music_ducks_under_voice_and_boss_stingers() -> void:
	var voice := _planner()
	assert_almost_eq(voice.target_music_db(0.0), DuckPlanner.UNITY_DB, 0.001, "starts at unity")
	assert_true(voice.request("voice", DuckPlanner.DUCK_MIN_PRIORITY, 0.0, 0.5))
	var ducked := _run_for(voice, 0.0, DuckPlanner.ATTACK_S * 2.0)
	assert_almost_eq(ducked, DuckPlanner.DUCK_DB, 0.001, "voice cue ducks the music")

	var stinger := _planner()
	assert_true(stinger.request("boss_stinger", DuckPlanner.DUCK_MIN_PRIORITY + 10, 0.0, 0.5))
	var stinger_db := _run_for(stinger, 0.0, DuckPlanner.ATTACK_S * 2.0)
	assert_almost_eq(stinger_db, DuckPlanner.DUCK_DB, 0.001, "boss stinger ducks the music")


func test_release_returns_to_unity() -> void:
	var planner := _planner()
	assert_true(planner.request("voice", DuckPlanner.DUCK_MIN_PRIORITY, 0.0, 0.1))
	_run_for(planner, 0.0, 0.1)
	assert_almost_eq(planner.target_music_db(0.1), DuckPlanner.DUCK_DB, 0.001, "ducked while live")
	var released := _run_for(planner, 0.1, DuckPlanner.RELEASE_S + 0.1)
	assert_almost_eq(released, DuckPlanner.UNITY_DB, 0.001, "release returns to unity")
	assert_almost_eq(planner.target_music_db(10.0), DuckPlanner.UNITY_DB, 0.001, "stays at unity")


func test_priorities_and_overlap_cap() -> void:
	var planner := _planner()
	var cap := DuckPlanner.max_voices("voice")
	assert_eq(cap, 3, "voice channel ships a 3-voice cap")
	for i in cap:
		assert_true(planner.request("voice", 10, 0.0, 5.0), "voice %d fits" % i)
	assert_eq(planner.active_count("voice", 0.0), cap)
	assert_false(planner.request("voice", 1, 0.0, 5.0), "lower priority is refused at the cap")
	assert_eq(planner.active_count("voice", 0.0), cap, "a refused request changes nothing")

	assert_true(planner.request("voice", 10, 0.0, 5.0), "equal priority steals a slot")
	assert_eq(planner.active_count("voice", 0.0), cap)
	assert_true(planner.request("voice", 20, 0.0, 5.0), "higher priority steals a slot")
	assert_eq(planner.active_count("voice", 0.0), cap)

	assert_true(planner.request("boss_stinger", 1, 0.0, 5.0), "other channels have their own cap")
	assert_eq(planner.active_count("boss_stinger", 0.0), 1)
	assert_eq(planner.active_count("voice", 0.0), cap, "other channels do not steal voice slots")


func test_expired_voices_are_pruned() -> void:
	var planner := _planner()
	assert_true(planner.request("voice", DuckPlanner.DUCK_MIN_PRIORITY, 0.0, 0.2))
	assert_true(planner.request("boss_stinger", DuckPlanner.DUCK_MIN_PRIORITY, 0.0, 0.1))
	assert_eq(planner.active_count("voice", 0.0), 1)
	assert_eq(planner.active_count("boss_stinger", 0.15), 0, "stinger expired")
	assert_eq(planner.active_count("voice", 0.19), 1, "voice still live")
	assert_eq(planner.active_count("voice", 0.25), 0, "voice expired and pruned")
	_run_for(planner, 0.0, 0.25 + DuckPlanner.RELEASE_S + 0.1)
	assert_eq(planner.active_count("voice", 0.8), 0, "no voices remain after the run")
	assert_almost_eq(planner.target_music_db(0.8), DuckPlanner.UNITY_DB, 0.001, "music recovered")
