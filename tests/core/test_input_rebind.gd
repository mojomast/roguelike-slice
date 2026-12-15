extends GutTest
## Rebinding rejects conflicts, round-trips through plain save data, and keeps
## modal / typing-mode actions from being unbound.


func _key(code: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	return ev


func _has_save_type(value: Variant) -> bool:
	if value is Dictionary:
		for key: Variant in value:
			if not (key is String):
				return false
			if not _has_save_type(value[key]):
				return false
		return true
	if value is Array:
		for item: Variant in value:
			if not _has_save_type(item):
				return false
		return true
	return value is String or value is int or value is float or value is bool


func test_rebind_detects_conflicts_and_round_trips_overrides() -> void:
	# KEY_Z is already fire.
	var conflict := InputRebind.rebind({}, "dash", _key(KEY_Z))
	assert_false(bool(conflict["ok"]))
	var conflicts: Array = conflict["conflicts"]
	assert_true(conflicts.has("fire"))
	assert_eq((conflict["overrides"] as Dictionary).size(), 0, "rejected rebind leaves overrides alone")

	var ok_result := InputRebind.rebind({}, "dash", _key(KEY_G))
	assert_true(bool(ok_result["ok"]))
	assert_eq((ok_result["conflicts"] as Array).size(), 0)
	var overrides: Dictionary = ok_result["overrides"]
	assert_true(overrides.has("dash"))

	# A second rebind against existing overrides sees the updated binding.
	var second := InputRebind.rebind(overrides, "parry", _key(KEY_G))
	assert_false(bool(second["ok"]))
	assert_true((second["conflicts"] as Array).has("dash"))

	# Pad conflicts are detected too.
	var pad_event := InputEventJoypadButton.new()
	pad_event.button_index = JOY_BUTTON_A
	var pad_conflict := InputRebind.rebind(overrides, "bomb", pad_event)
	assert_false(bool(pad_conflict["ok"]))
	assert_true((pad_conflict["conflicts"] as Array).has("fire"))

	var saved := InputRebind.to_save(overrides)
	assert_true(_has_save_type(saved), "save data only holds plain types")
	assert_true(saved.has("dash"))
	var restored := InputRebind.from_save(saved)
	assert_eq(InputRebind.to_save(restored), saved, "round trip preserves overrides")

	var with_unknown: Dictionary = saved.duplicate(true)
	with_unknown["not_a_real_action"] = [{InputRebind.SAVE_TYPE: InputRebind.TYPE_KEY, InputRebind.SAVE_CODE: int(KEY_G)}]
	var filtered := InputRebind.from_save(with_unknown)
	assert_false(filtered.has("not_a_real_action"))
	assert_true(filtered.has("dash"))
	assert_eq(InputRebind.to_save(filtered), saved)

	# Unbinding an ordinary action is allowed.
	var unbind := InputRebind.rebind(overrides, "dash", null)
	assert_true(bool(unbind["ok"]))
	assert_false((unbind["overrides"] as Dictionary).has("dash"))


func test_typing_and_modal_actions_are_protected() -> void:
	var modal_actions: Array[String] = ["pause", "confirm", "restart", "pick_1", "pick_2", "pick_3", "weapon_swap"]
	for action: String in modal_actions:
		assert_true(InputRebind.is_protected(action), action)
		var result := InputRebind.rebind({}, action, null)
		assert_false(bool(result["ok"]), "%s cannot be unbound" % action)
		assert_false((result["overrides"] as Dictionary).has(action))
		var empty_key := InputEventKey.new()
		var empty_result := InputRebind.rebind({}, action, empty_key)
		assert_false(bool(empty_result["ok"]), "%s cannot be cleared with an empty key" % action)

	assert_false(InputRebind.is_protected("dash"))
	assert_false(InputRebind.is_protected("fire"))
	var moved := InputRebind.rebind({}, "pause", _key(KEY_F9))
	assert_true(bool(moved["ok"]), "protected actions can still be rebound")
