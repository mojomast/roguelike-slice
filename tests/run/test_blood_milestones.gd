extends GutTest
## ACH-2 contract tests: BloodMilestones is a pure per-run threshold tracker.


func test_milestones_unlock_at_their_thresholds() -> void:
	var milestones := BloodMilestones.new()
	assert_true(milestones.update({"blood_litres": 0.99, "gibs": 249}).is_empty(),
		"values just below every threshold unlock nothing")

	var first := milestones.update({"blood_litres": 1.0, "gibs": 249})
	assert_eq(_signature(first), "First Blood", "First Blood unlocks at one litre")
	assert_true(milestones.update({"blood_litres": 1.0, "gibs": 249}).is_empty(),
		"an unlocked milestone is not reported twice")

	var red_tide := milestones.update({"blood_litres": 25.0, "gibs": 249})
	assert_eq(_signature(red_tide), "Red Tide", "Red Tide unlocks at twenty-five litres")

	var flood_and_gibs := milestones.update({"blood_litres": 100.0, "gibs": 250})
	assert_eq(_signature(flood_and_gibs), "Crimson Flood|Gib Collector",
		"higher blood and gib thresholds unlock together")
	assert_eq(_signature(milestones.unlocked()), "First Blood|Red Tide|Crimson Flood|Gib Collector",
		"unlocked() reports every milestone in milestone order")
	assert_true(milestones.update({"blood_litres": 500.0, "gibs": 1000}).is_empty(),
		"later updates never re-report unlocked milestones")


func test_milestones_reset_each_run() -> void:
	var milestones := BloodMilestones.new()
	assert_eq(_signature(milestones.update({"blood_litres": 100.0, "gibs": 250})),
		"First Blood|Red Tide|Crimson Flood|Gib Collector",
		"a large summary unlocks every blood and gib milestone")
	assert_eq(milestones.unlocked().size(), 4, "all milestones are unlocked before reset")

	milestones.reset()
	assert_true(milestones.unlocked().is_empty(), "reset clears the unlocked list")
	assert_eq(_signature(milestones.update({"blood_litres": 1.0, "gibs": 0})),
		"First Blood", "the next run can unlock the same milestone again")
	assert_true(milestones.update({"blood_litres": 2.0, "gibs": 0}).is_empty(),
		"the repeated unlock still happens only once in the new run")


func test_milestones_do_not_touch_gameplay() -> void:
	var summary := {"blood_litres": 100.0, "gibs": 250}
	var snapshot: Dictionary = summary.duplicate()
	var first := BloodMilestones.new()
	var second := BloodMilestones.new()

	var first_result := first.update(summary)
	var second_result := second.update(summary)
	assert_eq(_signature(first_result), _signature(second_result),
		"fresh instances produce the same result without outside state")
	assert_eq(summary, snapshot, "update() does not mutate the summary it is given")
	assert_eq(_signature(first_result), "First Blood|Red Tide|Crimson Flood|Gib Collector",
		"the pure tracker needs no gameplay objects to evaluate a summary")


func _signature(names: Array[String]) -> String:
	return "|".join(names)
