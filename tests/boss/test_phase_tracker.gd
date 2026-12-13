extends GutTest
## PHASETRK-1: standalone boss phase bookkeeping.

var tracker: PhaseTracker


func before_each() -> void:
	tracker = PhaseTracker.new()
	tracker.configure([0.66, 0.33])


func test_phase_changes_at_hp_thresholds() -> void:
	assert_eq(tracker.update(1.0, 0.0), -1, "full HP keeps phase 0")
	assert_eq(tracker.current_phase(), 0)

	assert_eq(tracker.update(0.66, 1.0), 1, "crossing 0.66 starts phase 1")
	assert_eq(tracker.current_phase(), 1)
	assert_almost_eq(tracker.time_in_phase(1.5), 0.5, 0.0001)

	assert_eq(tracker.update(0.65, 1.5), -1, "same phase reports no change")
	assert_eq(tracker.update(0.33, 2.0), 2, "crossing 0.33 starts phase 2")
	assert_eq(tracker.current_phase(), 2)
	assert_almost_eq(tracker.time_in_phase(3.0), 1.0, 0.0001)


func test_phase_never_goes_backwards() -> void:
	tracker.update(0.2, 0.0)
	assert_eq(tracker.current_phase(), 1, "first drop advances one phase")
	tracker.update(0.2, 0.1)
	assert_eq(tracker.current_phase(), 2, "second drop reaches phase 2")

	assert_eq(tracker.update(1.0, 5.0), -1, "healing changes no phase")
	assert_eq(tracker.current_phase(), 2, "healed boss stays in phase 2")
	assert_almost_eq(tracker.time_in_phase(5.0), 4.9, 0.0001,
		"healing does not restart the phase clock")


func test_enrage_after_time_limit() -> void:
	tracker.enrage_at(30.0)
	assert_false(tracker.is_enraged(0.0), "not enraged at the start")
	assert_false(tracker.is_enraged(29.999), "not enraged just before the limit")
	assert_true(tracker.is_enraged(30.0), "enraged exactly at the limit")
	assert_true(tracker.is_enraged(45.0), "stays enraged afterwards")


func test_skipped_thresholds_advance_one_per_update() -> void:
	assert_eq(tracker.update(0.1, 0.0), 1, "a big hit advances only one phase")
	assert_eq(tracker.current_phase(), 1)

	assert_eq(tracker.update(0.1, 1.0 / 60.0), 2,
		"the next update finishes the skipped threshold")
	assert_eq(tracker.current_phase(), 2)

	assert_eq(tracker.update(0.0, 2.0), -1, "no phases left to advance")
	assert_eq(tracker.current_phase(), 2)
