extends GutTest


func _effect(trigger: ConditionalEffect.Trigger, deltas: Dictionary, duration: float = 1.0) -> ConditionalEffect:
	var def := ConditionalEffect.new()
	def.id = &"test_effect"
	def.trigger = trigger
	def.rule_deltas = deltas
	def.duration_s = duration
	return def


func test_on_kill_trigger_applies_and_expires() -> void:
	var engine := EffectEngine.new()
	var def := _effect(ConditionalEffect.Trigger.ON_KILL, {"max_options": 2})
	assert_true(engine.add_effect(def))
	assert_eq(engine.notify(ConditionalEffect.Trigger.ON_GRAZE), 0, "another trigger does not activate it")
	assert_eq(engine.notify(ConditionalEffect.Trigger.ON_KILL), 1)
	assert_eq(engine.active().size(), 1)
	assert_almost_eq(float(engine.active()[0]["time_left"]), 1.0, 0.001)
	assert_eq(engine.apply_to_rules({"max_options": 3})["max_options"], 5)
	engine.tick(0.4)
	assert_almost_eq(float(engine.active()[0]["time_left"]), 0.6, 0.001)
	engine.tick(0.61)
	assert_true(engine.active().is_empty(), "the live stack expires on caller-supplied time")
	assert_eq(engine.apply_to_rules({"max_options": 3})["max_options"], 3)


func test_stacking_rules() -> void:
	var refresh_engine := EffectEngine.new()
	var refresh := _effect(ConditionalEffect.Trigger.ON_GRAZE, {"max_options": 1})
	refresh.max_stacks = 3
	refresh.stack_mode = ConditionalEffect.StackMode.REFRESH
	refresh_engine.add_effect(refresh)
	refresh_engine.notify(ConditionalEffect.Trigger.ON_GRAZE)
	refresh_engine.tick(0.6)
	refresh_engine.notify(ConditionalEffect.Trigger.ON_GRAZE)
	assert_eq(refresh_engine.active().size(), 1, "REFRESH keeps one stack")
	assert_almost_eq(float(refresh_engine.active()[0]["time_left"]), 1.0, 0.001)

	var add_engine := EffectEngine.new()
	var add := _effect(ConditionalEffect.Trigger.ON_CAPSULE, {"max_options": 1}, 2.0)
	add.max_stacks = 2
	add.stack_mode = ConditionalEffect.StackMode.ADD
	add_engine.add_effect(add)
	add_engine.notify(ConditionalEffect.Trigger.ON_CAPSULE)
	add_engine.notify(ConditionalEffect.Trigger.ON_CAPSULE)
	add_engine.tick(0.25)
	add_engine.notify(ConditionalEffect.Trigger.ON_CAPSULE)
	assert_eq(add_engine.active().size(), 2, "ADD stops at max_stacks")
	assert_almost_eq(float(add_engine.active()[0]["time_left"]), 2.0, 0.001, "ADD refreshes the shared timer")
	assert_eq(add_engine.apply_to_rules({"max_options": 3})["max_options"], 5)

	var independent_engine := EffectEngine.new()
	var independent := _effect(ConditionalEffect.Trigger.ON_HIT_TAKEN, {"max_options": 1})
	independent.max_stacks = 2
	independent.stack_mode = ConditionalEffect.StackMode.INDEPENDENT
	independent_engine.add_effect(independent)
	independent_engine.notify(ConditionalEffect.Trigger.ON_HIT_TAKEN)
	independent_engine.tick(0.4)
	independent_engine.notify(ConditionalEffect.Trigger.ON_HIT_TAKEN)
	independent_engine.notify(ConditionalEffect.Trigger.ON_HIT_TAKEN)
	assert_eq(independent_engine.active().size(), 2, "INDEPENDENT also respects the cap")
	assert_almost_eq(float(independent_engine.active()[0]["time_left"]), 0.6, 0.001)
	assert_almost_eq(float(independent_engine.active()[1]["time_left"]), 1.0, 0.001)
	independent_engine.tick(0.7)
	assert_eq(independent_engine.active().size(), 1, "each independent stack expires separately")
	assert_almost_eq(float(independent_engine.active()[0]["time_left"]), 0.3, 0.001)


func test_condition_gates_effect() -> void:
	var engine := EffectEngine.new()
	var def := _effect(ConditionalEffect.Trigger.ON_HIT_TAKEN, {"shield_hits": 1})
	def.condition = {
		"min_chain": 3,
		"max_shield_hits": 1,
		"min_lives": 2,
		"below_hp_ratio": 0.5,
	}
	engine.add_effect(def)
	var ctx := {"chain": 2, "shield_hits": 1, "lives": 2, "hp_ratio": 0.25}
	assert_eq(engine.notify(ConditionalEffect.Trigger.ON_HIT_TAKEN, ctx), 0, "min_chain gates")
	ctx["chain"] = 3
	ctx["shield_hits"] = 2
	assert_eq(engine.notify(ConditionalEffect.Trigger.ON_HIT_TAKEN, ctx), 0, "max_shield_hits gates")
	ctx["shield_hits"] = 1
	ctx["lives"] = 1
	assert_eq(engine.notify(ConditionalEffect.Trigger.ON_HIT_TAKEN, ctx), 0, "min_lives gates")
	ctx["lives"] = 2
	ctx["hp_ratio"] = 0.5
	assert_eq(engine.notify(ConditionalEffect.Trigger.ON_HIT_TAKEN, ctx), 0, "below_hp_ratio is strictly below")
	ctx["hp_ratio"] = 0.49
	assert_eq(engine.notify(ConditionalEffect.Trigger.ON_HIT_TAKEN, ctx), 1, "all passing conditions activate")
	assert_eq(engine.active().size(), 1)


func test_apply_to_rules_does_not_mutate_input() -> void:
	var engine := EffectEngine.new()
	var def := _effect(ConditionalEffect.Trigger.ON_CAPSULE, {
		"max_options": 2,
		"damage_mult": 1.5,
		"options_block": true,
		"option_mode": "orbit",
	})
	engine.add_effect(def)
	engine.notify(ConditionalEffect.Trigger.ON_CAPSULE)
	var rules := {"max_options": 3, "damage_mult": 2.0, "options_block": false, "option_mode": "trail"}
	var original: Dictionary = rules.duplicate(true)
	var result := engine.apply_to_rules(rules)
	assert_eq(rules, original, "the caller's dictionary is unchanged")
	assert_eq(result["max_options"], 5, "integer deltas add")
	assert_almost_eq(float(result["damage_mult"]), 3.0, 0.001, "multiplier deltas multiply")
	assert_true(bool(result["options_block"]), "boolean deltas OR")
	assert_eq(result["option_mode"], "orbit", "string deltas replace")
	result["max_options"] = 99
	assert_eq(rules["max_options"], 3, "editing the result cannot edit the input")


func test_unknown_rule_key_is_rejected() -> void:
	var engine := EffectEngine.new()
	var def := _effect(ConditionalEffect.Trigger.ON_KILL, {"max_options": 1, "not_a_real_rule": 4})
	assert_false(engine.add_effect(def), "a definition with any unknown rule key is rejected")
	assert_eq(engine.notify(ConditionalEffect.Trigger.ON_KILL), 0)
	assert_true(engine.active().is_empty())
	var rules := {"max_options": 3}
	assert_eq(engine.apply_to_rules(rules), rules, "rejected deltas never reach the rules")
	var warned := false
	for warning: String in engine.warnings:
		if warning.contains("not_a_real_rule"):
			warned = true
	assert_true(warned, "the warning list names the unknown key")
