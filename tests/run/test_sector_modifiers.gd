extends GutTest
## RUN-3 contract tests: data-driven sector modifiers, their one-sector rule
## stacking, and their optional deterministic assignment to route options.


const EXPECTED_EFFECTS := {
	&"bullet_storm": {"bullet_speed_mult": 1.2, "score_mult": 1.3},
	&"gold_rush": {"capsule_drop_bonus": 0.15, "score_mult": 0.8},
	&"heavy_armor": {"damage_mult": 0.85, "rank_rate": 0.8, "score_mult": 1.2},
}


func test_modifier_defs_load_and_validate() -> void:
	var defs := ModifierDef.load_all()
	assert_true(defs.size() >= EXPECTED_EFFECTS.size(), "the three original modifier resources load (RUN-6 adds more)")
	var by_id := {}
	for def in defs:
		assert_ne(def.id, &"", "modifier has an id")
		assert_false(def.display_name.is_empty(), "%s has a display name" % def.id)
		assert_false(def.description.is_empty(), "%s has a description" % def.id)
		assert_true(by_id.get(def.id, null) == null, "modifier id %s is unique" % def.id)
		by_id[def.id] = def
		for key_any in def.effects.keys():
			var key := String(key_any)
			assert_true(RuleSet.DEFAULTS.has(key), "%s uses existing rule key %s" % [def.id, key])
	for id_any in EXPECTED_EFFECTS.keys():
		var id: StringName = id_any
		assert_true(by_id.has(id), "shipped modifier %s exists" % id)
		var def: ModifierDef = by_id[id]
		var expected: Dictionary = EXPECTED_EFFECTS[id]
		for key_any in expected.keys():
			var key := String(key_any)
			assert_almost_eq(float(def.effects.get(key, 0.0)), float(expected[key]), 0.0001,
				"%s.%s has the specified value" % [id, key])


func test_modifier_effects_stack_on_sector_rules() -> void:
	var run := RunState.new(123)
	var base := run.rules()
	for def in ModifierDef.load_all():
		var stacked := RunController.rules_with_modifier(base, def)
		assert_ne(stacked, base, "%s returns a patched rules copy" % def.id)
		for key_any in def.effects.keys():
			var key := String(key_any)
			var delta := float(def.effects[key])
			var expected := base.f(key) * delta if key in RuleSet.MULTIPLY_KEYS else base.f(key) + delta
			assert_almost_eq(stacked.f(key), expected, 0.0001,
				"%s applies %s on top of run rules" % [def.id, key])
		assert_almost_eq(base.f("damage_mult"), RuleSet.DEFAULTS["damage_mult"], 0.0001,
			"the base rules are not mutated")
		assert_almost_eq(base.f("score_mult"), RuleSet.DEFAULTS["score_mult"], 0.0001,
			"modifier patches never persist on the run")
	var heavy: ModifierDef = null
	for def in ModifierDef.load_all():
		if def.id == &"heavy_armor":
			heavy = def
	var routed := RunState.new(42)
	var offer := routed.offered_routes()
	assert_gt(offer.size(), 0, "a run offers routes")
	routed.choose_route(offer[0].id)
	var route_rules := routed.rules()
	var stacked_route := RunController.rules_with_modifier(route_rules, heavy)
	assert_almost_eq(stacked_route.f("score_mult"), route_rules.f("score_mult") * 1.2, 0.0001,
		"modifier multiplies on top of the chosen route's rules")


func test_modifier_choice_is_seeded_and_optional() -> void:
	var assigned_total := 0
	var eligible_total := 0
	for seed in range(1, 41):
		var a := RunState.new(seed)
		var signature_before := a.map_signature()
		var first := ModifierDef.assign_to_map(a.sector_map, a.run_seed)
		assert_eq(a.map_signature(), signature_before,
			"seed %d map draws are unchanged by modifier rolls" % seed)
		var b := RunState.new(seed)
		var second := ModifierDef.assign_to_map(b.sector_map, b.run_seed)
		assert_eq(_assignment_signature(first), _assignment_signature(second),
			"seed %d assigns the same modifiers on both maps" % seed)
		for col_any in a.sector_map:
			var col: Array = col_any
			for node_any in col:
				var node: RunState.RouteNode = node_any
				if node.column < ModifierDef.FIRST_MODIFIER_COLUMN:
					assert_eq(ModifierDef.of_route(node), null, "sector 1 routes never carry a modifier")
					continue
				eligible_total += 1
				var mod := ModifierDef.of_route(node)
				if mod != null:
					assigned_total += 1
					assert_true(first.has(node.id), "assigned map records %s" % node.id)
					assert_eq((first[node.id] as ModifierDef).id, mod.id,
						"node meta and the assignment map agree")
	assert_gt(assigned_total, 0, "some route options carry a modifier from sector 2 on")
	assert_lt(assigned_total, eligible_total, "modifiers stay optional, not guaranteed")
	var ratio := float(assigned_total) / float(maxi(1, eligible_total))
	assert_between(ratio, 0.35, 0.65, "about half of eligible options carry a modifier")


func _assignment_signature(assigned: Dictionary) -> Array[String]:
	var keys: Array = assigned.keys()
	keys.sort()
	var out: Array[String] = []
	for key_any in keys:
		var def: ModifierDef = assigned[key_any] as ModifierDef
		out.append("%s:%s" % [String(key_any), String(def.id)])
	return out
