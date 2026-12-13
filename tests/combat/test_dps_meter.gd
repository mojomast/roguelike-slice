extends GutTest
## DPS-1: standalone damage meter used by the debug overlay and stats screen.
## Time and RNG are supplied by the caller, so these checks are deterministic.


func test_rolling_window_dps() -> void:
	var meter := DpsMeter.new()
	meter.record(0.0, "shot", 100.0)
	meter.record(1.0, "shot", 100.0)
	assert_almost_eq(meter.dps(1.0, 2.0), 100.0, 0.001, "two 100 hits over a 2s window")
	assert_almost_eq(meter.dps(1.0, 1.0), 100.0, 0.001, "the oldest hit falls off a 1s window")
	meter.record(2.0, "shot", 10.0)
	assert_almost_eq(meter.dps(2.0, 1.0), 10.0, 0.001, "only the newest hit is inside 1s")
	assert_almost_eq(meter.dps(5.0, 2.0), 0.0, 0.001, "a quiet window reads zero")
	assert_almost_eq(meter.dps(5.0), 0.0, 0.001, "the default window expires too")
	meter.record(20.0, "shot", 60.0)
	assert_almost_eq(meter.dps(20.0), 60.0 / DpsMeter.WINDOW_S, 0.001, "fresh burst uses the default window")


func test_per_source_breakdown_sorted() -> void:
	var meter := DpsMeter.new()
	meter.record(0.0, "shot", 30.0)
	meter.record(0.1, "missile", 10.0)
	meter.record(0.2, "laser", 20.0)
	var rows := meter.breakdown(2.0, 3.0)
	assert_eq(rows.size(), 3, "one row per source")
	assert_eq(String(rows[0]["source_id"]), "shot", "highest dps first")
	assert_eq(String(rows[1]["source_id"]), "laser", "middle dps second")
	assert_eq(String(rows[2]["source_id"]), "missile", "lowest dps last")
	assert_almost_eq(float(rows[0]["dps"]), 10.0, 0.001)
	assert_almost_eq(float(rows[1]["dps"]), 20.0 / 3.0, 0.001)
	assert_almost_eq(float(rows[0]["share"]), 0.5, 0.001)
	assert_almost_eq(float(rows[2]["share"]), 10.0 / 60.0, 0.001)


func test_old_samples_expire() -> void:
	var meter := DpsMeter.new()
	meter.record(1.0, "shot", 100.0)
	var later := 1.0 + DpsMeter.MAX_WINDOW_S + 1.0
	meter.prune(later)
	assert_almost_eq(meter.dps(later, DpsMeter.MAX_WINDOW_S), 0.0, 0.001, "expired damage leaves the window")
	assert_almost_eq(meter.total(), 100.0, 0.001, "lifetime total keeps counted damage")
	for i in DpsMeter.MAX_SAMPLES + 10:
		meter.record(later, "spam", 1.0)
	assert_almost_eq(
		meter.dps(later, 1.0),
		float(DpsMeter.MAX_SAMPLES),
		0.001,
		"the sample buffer caps at MAX_SAMPLES"
	)


func test_shares_sum_to_one() -> void:
	var meter := DpsMeter.new()
	meter.record(0.0, "shot", 25.0)
	meter.record(0.5, "missile", 25.0)
	meter.record(1.0, "laser", 50.0)
	var rows := meter.breakdown(1.5, 3.0)
	assert_eq(rows.size(), 3)
	var share_sum := 0.0
	for row in rows:
		var share := float(row["share"])
		assert_between(share, 0.0, 1.0, "a share is a fraction")
		share_sum += share
	assert_almost_eq(share_sum, 1.0, 0.0001, "shares partition the window damage")
	assert_almost_eq(float(rows[0]["share"]), 0.5, 0.001, "half the damage is the laser")
