extends GutTest


func test_empty_stats_are_zero_and_not_in_budget() -> void:
	var s := FrameStats.new()
	assert_eq(s.percentile(95.0), 0.0)
	assert_eq(s.average(), 0.0)
	assert_false(s.within_budget(16.7))


func test_percentiles_nearest_rank() -> void:
	var s := FrameStats.new()
	for i in range(1, 101):
		s.add_ms(float(i))
	assert_eq(s.percentile(50.0), 50.0)
	assert_eq(s.percentile(95.0), 95.0)
	assert_eq(s.percentile(100.0), 100.0)
	assert_almost_eq(s.average(), 50.5, 0.001)


func test_budget_uses_p95() -> void:
	var s := FrameStats.new()
	for i in 96:
		s.add_ms(10.0)
	for i in 4:
		s.add_ms(40.0)
	assert_true(s.within_budget(16.7), "4% spikes stay under p95")
	s.add_ms(40.0)
	s.add_ms(40.0)
	assert_false(s.within_budget(16.7))


func test_summary_keys() -> void:
	var s := FrameStats.new()
	s.add_ms(5.0)
	var sum := s.summary()
	for k in ["frames", "avg_ms", "p50_ms", "p95_ms", "p99_ms", "max_ms"]:
		assert_true(sum.has(k))
