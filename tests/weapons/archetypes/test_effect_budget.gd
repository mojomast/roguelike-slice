extends GutTest
## EVO-ARCH-1: deterministic admission, recursion and secondary bounds.


func _event(effect_id: StringName, secondaries: int = 0, cosmetic: bool = false) -> EffectEvent:
	var event := EffectEvent.new()
	event.source_id = 17
	event.archetype_id = &"test_archetype"
	event.effect_id = effect_id
	event.damage = 3.0
	event.damage_kind = &"test"
	event.secondary_count = secondaries
	event.cosmetic_only = cosmetic
	return event


func test_trigger_depth_is_capped() -> void:
	var budget := EffectBudget.new()
	budget.begin_tick(0)
	var at_cap := _event(&"pulse")
	at_cap.generation = EffectBudget.MAX_TRIGGER_DEPTH
	assert_eq(budget.submit(at_cap), EffectBudget.ACCEPTED, "the configured depth is inclusive")
	var beyond := at_cap.derive(&"aftershock")
	assert_eq(beyond.generation, EffectBudget.MAX_TRIGGER_DEPTH + 1)
	assert_eq(budget.submit(beyond), EffectBudget.REFUSED, "one more generation is refused")
	assert_eq(budget.depth_refusal_count, 1)
	assert_eq(budget.max_depth_seen, EffectBudget.MAX_TRIGGER_DEPTH)
	assert_eq(budget.pending_count(), 0, "depth refusal never leaves deferred work")


func test_per_tick_event_budget_defers_in_stable_order() -> void:
	var budget := EffectBudget.new(EffectBudget.MAX_TRIGGER_DEPTH, 2)
	budget.begin_tick(0)
	var first := _event(&"first")
	var second := _event(&"second")
	var late := _event(&"late")
	late.sequence = 9
	var early := _event(&"early")
	early.sequence = 2
	assert_eq(budget.submit(first), EffectBudget.ACCEPTED)
	assert_eq(budget.submit(second), EffectBudget.ACCEPTED)
	assert_eq(budget.submit(late), EffectBudget.DEFERRED)
	assert_eq(budget.submit(early), EffectBudget.DEFERRED)
	assert_eq(budget.pending_count(), 2)
	var immediate := budget.drain()
	assert_eq(immediate.size(), 2)
	assert_eq(immediate[0].effect_id, &"first")
	assert_eq(immediate[1].effect_id, &"second")
	budget.begin_tick(1)
	var resumed := budget.drain()
	assert_eq(resumed.size(), 2, "both deferred events drain on the next tick")
	assert_eq(resumed[0].effect_id, &"early", "sequence order wins over submission order")
	assert_eq(resumed[1].effect_id, &"late")
	assert_eq(budget.pending_count(), 0)


func test_self_trigger_cycle_is_refused() -> void:
	var budget := EffectBudget.new()
	budget.begin_tick(0)
	var root := _event(&"capture")
	assert_eq(budget.submit(root), EffectBudget.ACCEPTED)
	var direct_cycle := root.derive(&"capture")
	assert_eq(budget.submit(direct_cycle), EffectBudget.REFUSED)
	var indirect_cycle := root.derive(&"release").derive(&"capture")
	assert_eq(budget.submit(indirect_cycle), EffectBudget.REFUSED,
		"the whole ancestry is checked, not only the parent")
	assert_eq(budget.cycle_refusal_count, 2)
	assert_eq(budget.accepted_count, 1)
	assert_eq(budget.pending_count(), 0)


func test_secondary_entity_cap_degrades_cosmetics_first() -> void:
	var budget := EffectBudget.new(EffectBudget.MAX_TRIGGER_DEPTH, 8, 2, 3)
	budget.begin_tick(0)
	assert_eq(budget.submit(_event(&"body_a", 1)), EffectBudget.ACCEPTED)
	assert_eq(budget.submit(_event(&"body_b", 1)), EffectBudget.ACCEPTED)
	assert_eq(budget.secondary_count, 2)
	assert_eq(budget.drain().size(), 2)
	assert_eq(budget.submit(_event(&"sparkles", 1, true)), EffectBudget.REFUSED,
		"a cosmetic secondary is dropped at the cap")
	assert_eq(budget.submit(_event(&"damage_pulse", 1)), EffectBudget.DEFERRED,
		"gameplay work survives the same cap as deferred work")
	assert_eq(budget.cosmetic_drop_count, 1)
	assert_eq(budget.pending_count(), 1)
	assert_eq(budget.history().size(), 3, "history remains a bounded ring")
	budget.release_secondaries(1)
	budget.begin_tick(1)
	var resumed := budget.drain()
	assert_eq(resumed.size(), 1)
	assert_eq(resumed[0].effect_id, &"damage_pulse")
	assert_eq(budget.secondary_count, 2, "the drained gameplay event reserves its entity")
	assert_eq(budget.pending_count(), 0)
