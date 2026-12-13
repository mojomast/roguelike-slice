extends GutTest
## EVENT-1 contract tests: data-only random run events, deterministic weighted
## picks filtered by sector window, and normalised outcomes that reuse existing
## RuleSet keys.

const OUTCOME_KEYS := ["rule_deltas", "scrap", "lives", "score", "text"]


func test_pick_is_deterministic_and_filters_by_sector() -> void:
	var events := EventLibrary.all()
	assert_gte(events.size(), EventLibrary.MIN_EVENTS,
		"the library ships at least %d events" % EventLibrary.MIN_EVENTS)
	for seed in range(1, 31):
		for sector in RunState.TOTAL_SECTORS:
			var first: RunEvent = EventLibrary.pick(seed, sector, [])
			var second: RunEvent = EventLibrary.pick(seed, sector, [])
			assert_not_null(first, "seed %d offers an event in sector %d" % [seed, sector])
			if first == null:
				continue
			assert_eq(first.id, second.id,
				"seed %d sector %d always picks the same event" % [seed, sector])
			assert_true(first.in_sector(sector),
				"seed %d pick %s fits the sector %d window" % [seed, first.id, sector])
			assert_between(first.min_sector, 0, RunState.TOTAL_SECTORS - 1,
				"%s has a valid min_sector" % first.id)
			assert_between(first.max_sector, first.min_sector, RunState.TOTAL_SECTORS - 1,
				"%s has a valid max_sector" % first.id)
	# Events outside a sector window must never appear in it.
	for event in events:
		if event.min_sector > 0:
			for seed in range(1, 61):
				var early: RunEvent = EventLibrary.pick(seed, 0, [])
				assert_ne(early.id, event.id,
					"seed %d never offers late event %s in sector 0" % [seed, event.id])
		if event.max_sector < RunState.TOTAL_SECTORS - 1:
			for seed in range(1, 61):
				var late: RunEvent = EventLibrary.pick(seed, RunState.TOTAL_SECTORS - 1, [])
				assert_ne(late.id, event.id,
					"seed %d never offers early event %s in the final sector" % [seed, event.id])
	# The seed still drives the choice.
	var distinct := {}
	for seed in range(1, 61):
		var picked: RunEvent = EventLibrary.pick(seed, 1, [])
		distinct[picked.id] = true
	assert_gt(distinct.size(), 1, "different seeds can pick different events")


func test_choice_outcomes_apply_rule_deltas() -> void:
	var event := RunEvent.new()
	event.id = &"probe_event"
	event.title = "Probe"
	event.body = "Test probe."
	var probe_choices: Array[Dictionary] = [
		{
			"label": "Take everything",
			"outcome": {
				"rule_deltas": {
					"damage_mult": 2.0,
					"score_mult": 0.5,
					"shield_hits": 2,
					"speed_bonus": -1,
					"options_block": true,
					"not_a_rule": 5,
				},
				"scrap": 9999,
				"score": 99999,
				"lives": 99,
				"text": "probe",
			},
		},
	]
	event.choices = probe_choices
	var outcome := EventLibrary.resolve(event, 0)
	var deltas: Dictionary = outcome.get("rule_deltas", {})
	var ignored: Array = outcome.get("ignored", [])
	assert_eq(ignored, ["not_a_rule"], "unknown rule keys are reported under ignored")
	assert_false(deltas.has("not_a_rule"), "unknown rule keys are not applied")
	assert_eq(outcome.get("scrap"), EventLibrary.MAX_SCRAP, "scrap is clamped")
	assert_eq(outcome.get("score"), EventLibrary.MAX_SCORE, "score is clamped")
	assert_eq(outcome.get("lives"), EventLibrary.MAX_LIVES, "lives are clamped")
	assert_eq(outcome.get("text"), "probe", "outcome text is preserved")

	var rules := RuleSet.new()
	var patch := UpgradeDef.new()
	patch.id = event.id
	patch.effects = deltas
	rules.apply(patch)
	assert_almost_eq(rules.f("damage_mult"), 2.0, 0.0001, "multiply delta applies")
	assert_almost_eq(rules.f("score_mult"), 0.5, 0.0001, "multiply delta applies")
	assert_eq(rules.i("shield_hits"), int(RuleSet.DEFAULTS["shield_hits"]) + 2,
		"integer delta applies")
	assert_eq(rules.i("speed_bonus"), int(RuleSet.DEFAULTS["speed_bonus"]) - 1,
		"negative integer delta applies")
	assert_true(rules.b("options_block"), "boolean delta applies")
	assert_eq(EventLibrary.resolve(event, 99).get("choice_index"), 0,
		"out-of-range choice index clamps to the last valid choice")

	# Every shipped outcome resolves cleanly and stacks like an UpgradeDef.
	for shipped in EventLibrary.all():
		for i in shipped.choices.size():
			var resolved := EventLibrary.resolve(shipped, i)
			var shipped_ignored: Array = resolved.get("ignored", [])
			assert_true(shipped_ignored.is_empty(),
				"%s choice %d only uses known rule keys" % [shipped.id, i])
			var shipped_rules := RuleSet.new()
			var shipped_patch := UpgradeDef.new()
			shipped_patch.id = shipped.id
			shipped_patch.effects = resolved.get("rule_deltas", {})
			shipped_rules.apply(shipped_patch)
			var shipped_deltas: Dictionary = shipped_patch.effects
			for key_any in shipped_deltas.keys():
				var key := String(key_any)
				_assert_rule_applied(shipped_rules, key, shipped_deltas[key_any],
					"%s choice %d" % [shipped.id, i])


func test_every_event_has_valid_choices() -> void:
	var seen_ids := {}
	for event in EventLibrary.all():
		assert_ne(event.id, &"", "event has an id")
		assert_false(seen_ids.has(event.id), "event id %s is unique" % event.id)
		seen_ids[event.id] = true
		assert_false(event.title.is_empty(), "%s has a title" % event.id)
		assert_false(event.body.is_empty(), "%s has a body" % event.id)
		assert_gt(event.weight, 0, "%s has a positive weight" % event.id)
		assert_between(event.min_sector, 0, RunState.TOTAL_SECTORS - 1,
			"%s has a valid min_sector" % event.id)
		assert_between(event.max_sector, event.min_sector, RunState.TOTAL_SECTORS - 1,
			"%s has a valid max_sector" % event.id)
		assert_true(event.is_valid(), "%s passes the RunEvent validity gate" % event.id)
		assert_gt(event.choices.size(), 0, "%s offers at least one choice" % event.id)
		for i in event.choices.size():
			var choice: Dictionary = event.choices[i]
			assert_false(String(choice.get("label", "")).is_empty(),
				"%s choice %d has a label" % [event.id, i])
			var outcome: Dictionary = choice.get("outcome", {})
			assert_false(outcome.is_empty(), "%s choice %d has an outcome" % [event.id, i])
			for key_any in outcome.keys():
				var key := String(key_any)
				assert_true(key in OUTCOME_KEYS,
					"%s choice %d uses outcome key %s" % [event.id, i, key])
			var rule_deltas: Dictionary = outcome.get("rule_deltas", {})
			for rule_any in rule_deltas.keys():
				var rule := String(rule_any)
				assert_true(RuleSet.DEFAULTS.has(rule),
					"%s choice %d uses existing rule key %s" % [event.id, i, rule])


func test_seen_events_are_not_repeated() -> void:
	var sector := 1
	var eligible_ids: Array[StringName] = []
	for event in EventLibrary.all():
		if event.in_sector(sector):
			eligible_ids.append(event.id)
	assert_gt(eligible_ids.size(), 0, "the middle sector has eligible events")
	var seen: Array[StringName] = []
	for i in eligible_ids.size():
		var picked: RunEvent = EventLibrary.pick(777, sector, seen)
		assert_not_null(picked, "pick %d still offers an unseen event" % i)
		if picked == null:
			break
		assert_false(seen.has(picked.id), "event %s is not offered twice" % picked.id)
		seen.append(picked.id)
	assert_eq(seen.size(), eligible_ids.size(),
		"every eligible event is offered exactly once")
	var exhausted: RunEvent = EventLibrary.pick(777, sector, seen)
	assert_null(exhausted, "no event repeats once every eligible id is seen")


func _assert_rule_applied(rules: RuleSet, key: String, delta: Variant, label: String) -> void:
	var base: Variant = RuleSet.DEFAULTS[key]
	match typeof(base):
		TYPE_BOOL:
			assert_eq(rules.b(key), bool(base) or bool(delta), "%s applies bool %s" % [label, key])
		TYPE_STRING:
			assert_eq(rules.s(key), String(delta), "%s applies string %s" % [label, key])
		TYPE_FLOAT:
			var expected := float(base) + float(delta)
			if key in RuleSet.MULTIPLY_KEYS:
				expected = float(base) * float(delta)
			assert_almost_eq(rules.f(key), expected, 0.0001,
				"%s applies float %s" % [label, key])
		_:
			assert_eq(rules.i(key), int(base) + int(delta), "%s applies int %s" % [label, key])
