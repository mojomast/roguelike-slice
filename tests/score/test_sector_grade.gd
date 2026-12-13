extends GutTest
## GRADE-1 contract tests: SectorGrade is a pure, standalone sector grader.


func test_perfect_sector_is_s() -> void:
	var result := SectorGrade.grade({
		"kills": 100,
		"spawned": 100,
		"hits_taken": 0,
		"time_s": 60.0,
		"par_time_s": 60.0,
		"medals": 5,
		"medals_spawned": 5,
	})
	assert_almost_eq(float(result["score"]), 1.0, 0.001, "a flawless sector scores a full 1.0")
	assert_eq(String(result["letter"]), "S", "a flawless sector is an S")
	var parts: Dictionary = result["parts"]
	for part in SectorGrade.PARTS:
		assert_almost_eq(float(parts[part]), 1.0, 0.001, "%s part is full" % part)


func test_grade_thresholds() -> void:
	var cases: Array[Dictionary] = [
		{"ratio": 1.0, "letter": "S"},
		{"ratio": 0.9, "letter": "S"},
		{"ratio": 0.899, "letter": "A"},
		{"ratio": 0.75, "letter": "A"},
		{"ratio": 0.749, "letter": "B"},
		{"ratio": 0.6, "letter": "B"},
		{"ratio": 0.599, "letter": "C"},
		{"ratio": 0.4, "letter": "C"},
		{"ratio": 0.399, "letter": "D"},
		{"ratio": 0.0, "letter": "D"},
	]
	for case: Dictionary in cases:
		var ratio := float(case["ratio"])
		var result := SectorGrade.grade(_kill_stats(ratio), {"kills": 1.0})
		assert_eq(String(result["letter"]), String(case["letter"]),
			"score %.3f grades %s" % [ratio, String(case["letter"])])


func test_weights_are_data_driven() -> void:
	var stats := {
		"kills": 50,
		"spawned": 100,
		"hits_taken": 2,
		"time_s": 90.0,
		"par_time_s": 60.0,
		"medals": 3,
		"medals_spawned": 10,
	}
	assert_almost_eq(float(SectorGrade.grade(stats, {"kills": 1.0})["score"]), 0.5, 0.001,
		"kills-only grading is the kill ratio")
	assert_almost_eq(float(SectorGrade.grade(stats, {"no_damage": 1.0})["score"]), 0.5, 0.001,
		"two hits cost two HIT_PENALTY steps")
	assert_almost_eq(float(SectorGrade.grade(stats, {"time": 1.0})["score"]), 0.5, 0.001,
		"90s on a 60s par is half the time part")
	assert_almost_eq(float(SectorGrade.grade(stats, {"medals": 1.0})["score"]), 0.3, 0.001,
		"medals-only grading is the medal ratio")
	assert_almost_eq(float(SectorGrade.grade(stats, {"kills": 2.0, "medals": 2.0})["score"]),
		0.4, 0.001, "weights are normalised by their sum")

	var default_result := SectorGrade.grade(stats)
	var parts: Dictionary = default_result["parts"]
	var expected := 0.0
	for part in SectorGrade.PARTS:
		assert_true(SectorGrade.DEFAULT_WEIGHTS.has(part), "every part has a default weight")
		expected += float(SectorGrade.DEFAULT_WEIGHTS[part]) * float(parts[part])
	assert_almost_eq(float(default_result["score"]), expected, 0.001,
		"the default score is the weighted mix of the reported parts")
	assert_almost_eq(float(parts["kills"]), 0.5, 0.001)
	assert_almost_eq(float(parts["no_damage"]), 0.5, 0.001)
	assert_almost_eq(float(parts["time"]), 0.5, 0.001)
	assert_almost_eq(float(parts["medals"]), 0.3, 0.001)


func test_zero_spawns_are_safe() -> void:
	var empty := SectorGrade.grade({})
	assert_true(is_finite(float(empty["score"])), "all-zero stats still produce a finite score")
	assert_true(float(empty["score"]) >= 0.0 and float(empty["score"]) <= 1.0,
		"the score stays inside 0..1")
	assert_true(SectorGrade.THRESHOLDS.has(String(empty["letter"])),
		"an empty sector still gets a real letter")
	var empty_parts: Dictionary = empty["parts"]
	assert_almost_eq(float(empty_parts["kills"]), 1.0, 0.001,
		"nothing spawned means nothing was missed")
	assert_almost_eq(float(empty_parts["medals"]), 1.0, 0.001,
		"no medals spawned means no medals were missed")

	var no_medals := SectorGrade.grade({
		"kills": 0,
		"spawned": 10,
		"hits_taken": 99,
		"time_s": 999.0,
		"par_time_s": 10.0,
		"medals": 4,
		"medals_spawned": 0,
	})
	var parts: Dictionary = no_medals["parts"]
	assert_almost_eq(float(parts["medals"]), 1.0, 0.001, "zero medals spawned must not divide by zero")
	assert_almost_eq(float(parts["kills"]), 0.0, 0.001)
	assert_almost_eq(float(parts["no_damage"]), 0.0, 0.001, "the damage part floors at zero")
	assert_almost_eq(float(parts["time"]), 0.0, 0.001, "the time part floors at zero")
	assert_true(is_finite(float(no_medals["score"])))
	assert_eq(String(no_medals["letter"]), "D", "the worst safe sector grades D")

	var no_weights := SectorGrade.grade({"kills": 1, "spawned": 1}, {})
	assert_almost_eq(float(no_weights["score"]), 0.0, 0.001, "an empty weight table falls back to 0.0")
	assert_true(no_weights["parts"] is Dictionary, "parts are still reported")


func _kill_stats(kill_ratio: float) -> Dictionary:
	return {
		"kills": int(round(kill_ratio * 1000.0)),
		"spawned": 1000,
		"hits_taken": 0,
		"time_s": 10.0,
		"par_time_s": 10.0,
		"medals": 0,
		"medals_spawned": 0,
	}
