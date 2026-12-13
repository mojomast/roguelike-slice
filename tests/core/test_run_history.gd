extends GutTest
## RunHistory contract: the bounded oldest-first ring, JSON round-trip, summary
## stats and tolerant loading. Every test uses a temp file, never the player's
## user://run_history.json.

const TEMP := "user://test_run_history.json"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func _record(i: int) -> Dictionary:
	return {
		"score": i,
		"mode": "normal",
		"seed": i,
		"sector_reached": i % 5,
		"duration_s": float(i),
		"won": i % 2 == 0,
		"lives_lost": i % 3,
		"at_unix": 1000 + i,
	}


func _run(score: int, mode: String, won: bool, duration: float) -> Dictionary:
	return {
		"score": score,
		"mode": mode,
		"seed": score,
		"sector_reached": 1,
		"duration_s": duration,
		"won": won,
		"lives_lost": 1,
		"at_unix": 2000 + score,
	}


func test_ring_buffer_drops_oldest() -> void:
	var history := RunHistory.new()
	var extra := 10
	for i in RunHistory.MAX_RECORDS + extra:
		history.add(_record(i))
	assert_eq(history.size(), RunHistory.MAX_RECORDS)
	var kept := history.records()
	assert_eq(int(kept[0]["score"]), extra, "the oldest records drop first")
	assert_eq(int(kept[kept.size() - 1]["score"]), RunHistory.MAX_RECORDS + extra - 1,
		"the newest record stays at the end")


func test_json_round_trip() -> void:
	var history := RunHistory.new()
	history.add(_record(1))
	history.add(_record(2))
	assert_eq(history.save(TEMP), OK)
	var loaded := RunHistory.new()
	assert_eq(loaded.load(TEMP), OK)
	assert_eq(loaded.size(), 2)
	assert_eq(loaded.records(), history.records())
	assert_eq(int(loaded.to_dict()["version"]), RunHistory.VERSION)


func test_summary_stats() -> void:
	var history := RunHistory.new()
	history.add(_run(100, "normal", false, 10.0))
	history.add(_run(200, "normal", true, 20.0))
	history.add(_run(300, "pressure_1", false, 30.0))
	history.add(_run(400, "pressure_1", true, 40.0))
	var stats := history.summary()
	assert_eq(int(stats["best_score"]), 400)
	assert_almost_eq(float(stats["average_score"]), 250.0, 0.001)
	assert_almost_eq(float(stats["win_rate"]), 0.5, 0.001)
	assert_eq(int(stats["runs"]), 4)
	assert_almost_eq(float(stats["average_duration_s"]), 25.0, 0.001)
	var best: Dictionary = stats["best_by_mode"]
	assert_eq(int(best.get("normal", -1)), 200)
	assert_eq(int(best.get("pressure_1", -1)), 400)
	var window := history.summary(2)
	assert_eq(int(window["runs"]), 2)
	assert_eq(int(window["best_score"]), 400)
	assert_almost_eq(float(window["win_rate"]), 0.5, 0.001)
	var empty := RunHistory.new().summary()
	assert_eq(int(empty["runs"]), 0)
	assert_eq(int(empty["best_score"]), 0)


func test_load_missing_file_is_empty() -> void:
	var history := RunHistory.new()
	history.add(_record(1))
	assert_ne(history.load(TEMP), OK)
	assert_eq(history.size(), 0)
	assert_eq(history.records(), [])


func test_from_dict_ignores_garbage() -> void:
	var history := RunHistory.new()
	history.from_dict("not a dictionary")
	assert_eq(history.size(), 0)
	history.from_dict({
		"version": 999,
		"records": [
			"nope",
			42,
			{
				"score": "high",
				"mode": 7,
				"seed": [],
				"sector_reached": {},
				"duration_s": "fast",
				"won": 1,
				"lives_lost": null,
				"at_unix": "soon",
				"extra": true,
			},
			{"score": 55, "mode": "daily"},
		],
		"unknown": "ignored",
	})
	assert_eq(history.size(), 2, "non-dictionary entries are skipped")
	var first := history.records()[0]
	assert_eq(int(first["score"]), 0)
	assert_eq(String(first["mode"]), "")
	assert_eq(int(first["seed"]), 0)
	assert_eq(int(first["sector_reached"]), 0)
	assert_almost_eq(float(first["duration_s"]), 0.0, 0.001)
	assert_false(bool(first["won"]))
	assert_eq(int(first["lives_lost"]), 0)
	assert_eq(int(first["at_unix"]), 0)
	assert_false(first.has("extra"), "unknown keys are dropped")
	var second := history.records()[1]
	assert_eq(int(second["score"]), 55)
	assert_eq(String(second["mode"]), "daily")
	assert_eq(int(second["seed"]), 0, "missing keys fall back to defaults")
	assert_false(bool(second["won"]))
