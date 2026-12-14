extends GutTest

const Detail = preload("res://tools/balance_detail_lib.gd")


func test_density_buckets_group_by_ten_seconds() -> void:
	var samples: Array[Dictionary] = [
		{"time_s": 1.0, "enemies": 2},
		{"time_s": 9.0, "enemies": 4},
		{"time_s": 10.0, "enemies": 8},
		{"time_s": 19.0, "enemies": 6},
		{"time_s": 20.0, "enemies": 1},
	]
	var buckets := Detail.density_buckets(samples)
	assert_eq(buckets.size(), 3)
	assert_eq(int(buckets[0].get("start_s", -1)), 0)
	assert_almost_eq(float(buckets[0].get("mean_enemies", 0.0)), 3.0, 0.0001)
	assert_eq(int(buckets[0].get("max_enemies", 0)), 4)
	assert_eq(int(buckets[1].get("start_s", -1)), 10)
	assert_almost_eq(float(buckets[1].get("mean_enemies", 0.0)), 7.0, 0.0001)
	assert_eq(int(buckets[1].get("max_enemies", 0)), 8)
	assert_almost_eq(float(buckets[2].get("mean_enemies", 0.0)), 1.0, 0.0001)


func test_empty_stretch_needs_four_seconds_and_no_boss() -> void:
	var samples: Array[Dictionary] = [
		{"time_s": 0.0, "enemies": 0, "boss_alive": false},
		{"time_s": 1.0, "enemies": 0, "boss_alive": false},
		{"time_s": 2.0, "enemies": 0, "boss_alive": false},
		{"time_s": 3.0, "enemies": 0, "boss_alive": false},
		{"time_s": 4.0, "enemies": 2, "boss_alive": false},
		{"time_s": 5.0, "enemies": 0, "boss_alive": false},
		{"time_s": 6.0, "enemies": 0, "boss_alive": false},
		{"time_s": 7.0, "enemies": 0, "boss_alive": false},
		{"time_s": 8.0, "enemies": 1, "boss_alive": false},
		{"time_s": 9.0, "enemies": 0, "boss_alive": true},
		{"time_s": 10.0, "enemies": 0, "boss_alive": true},
		{"time_s": 11.0, "enemies": 0, "boss_alive": true},
		{"time_s": 12.0, "enemies": 0, "boss_alive": true},
		{"time_s": 13.0, "enemies": 0, "boss_alive": true},
		{"time_s": 14.0, "enemies": 0, "boss_alive": false},
	]
	var stretches := Detail.empty_stretches(samples, 14.0)
	assert_eq(stretches.size(), 1)
	assert_almost_eq(float(stretches[0].get("start_s", -1.0)), 0.0, 0.0001)
	assert_almost_eq(float(stretches[0].get("length_s", 0.0)), 4.0, 0.0001)


func test_deaths_group_by_cause() -> void:
	var summary := Detail.summarize_seed({
		"deaths": [
			{"cause": "bullet:enemy_round"},
			{"cause": "enemy:dart"},
			{"cause": "bullet:enemy_round"},
			{"cause": ""},
		],
		"shield_hits": [{"cause": "bullet:enemy_needle"}],
	})
	assert_eq(int(summary.get("lives_lost", 0)), 4)
	assert_eq(summary.get("deaths_by_cause"), {"bullet:enemy_round": 2, "enemy:dart": 1, "unknown": 1})
	assert_eq(summary.get("shield_hits_by_cause"), {"bullet:enemy_needle": 1})


func test_summary_handles_zero_kills() -> void:
	var records: Array[Dictionary] = [
		{"seed": 0, "kills": 0, "score": 0, "deaths": [], "shield_hits": [], "density": [], "bosses": []},
		{"seed": 1, "kills": 0, "score": 0, "deaths": [], "shield_hits": [], "density": [], "bosses": []},
	]
	var summary := Detail.summarize_runs(records)
	assert_eq(int(summary.get("runs", 0)), 2)
	assert_eq(int(summary.get("total_kills", -1)), 0)
	assert_almost_eq(float(summary.get("mean_kills", -1.0)), 0.0, 0.0001)
	assert_eq(int(summary.get("total_score", -1)), 0)
	assert_string_contains(Detail.format_summary(records), "Total kills: 0")
