extends GutTest

const TEMP := "user://test_achievement_tracker.cfg"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func test_unlocks_once_and_persists() -> void:
	var tracker := AchievementTracker.new(TEMP)
	assert_eq(tracker.evaluate({"kills": 100}), ["kills_100"])
	assert_eq(tracker.evaluate({"kills": 100}), [], "the same run stat never unlocks twice")
	assert_true(FileAccess.file_exists(TEMP))
	var restored := AchievementTracker.new(TEMP)
	assert_eq(restored.unlocked_ids(), ["kills_100"])
	assert_eq(restored.evaluate({"kills": 100}), [], "a restored unlock is not awarded again")
	assert_eq(restored.unlocked_ids(), ["kills_100"])


func test_unknown_or_missing_stat_never_unlocks() -> void:
	var tracker := AchievementTracker.new(TEMP)
	assert_eq(tracker.evaluate({}), [])
	assert_eq(tracker.evaluate({"not_a_run_stat": 1000000}), [])
	var custom := AchievementTracker.new(TEMP, [
		{"id": "mystery", "stat": "not_recorded", "op": ">=", "value": 1},
	])
	assert_eq(custom.evaluate({"kills": 1000000}), [])
	assert_eq(custom.unlocked_ids(), [])
	assert_false(FileAccess.file_exists(TEMP), "no unlock means no save file")


func test_every_defined_rule_is_valid() -> void:
	var rules := AchievementRules.new()
	rules.define(AchievementDefs.RULES)
	assert_eq(rules.invalid_rules(), [])
	assert_eq(AchievementDefs.RULES.size(), 12)
	var ids: Dictionary = {}
	for rule: Dictionary in AchievementDefs.RULES:
		var id := String(rule.get("id", ""))
		assert_false(ids.has(id), "duplicate achievement id: %s" % id)
		ids[id] = true


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))
