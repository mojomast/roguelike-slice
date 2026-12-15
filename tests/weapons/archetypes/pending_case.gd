extends GutTest


func context(tick: int = 0) -> Dictionary:
	var budget := EffectBudget.new()
	budget.begin_tick(tick)
	return {"position": Vector2.ZERO, "source_id": 17, "budget": budget, "tick": tick,
		"targets": [{"id": 1, "pos": Vector2.ZERO}, {"id": 2, "pos": Vector2(50, 0)}]}


func hit(id: int) -> EffectEvent:
	var event := EffectEvent.new()
	event.source_id = 17
	event.target_id = id
	event.tick = 0
	event.damage = 10
	event.damage_kind = &"electric"
	event.archetype_id = &"test"
	event.effect_id = &"hit"
	event.payload = {"position": Vector2.ZERO}
	return event


## Replay the same pending action both directly and through a JSON checkpoint.
func replay(card: PendingBehaviour, prime: Callable, resolve: Callable) -> void:
	assert_true(card.definition().validate().is_empty())
	assert_false(card.set_evolution(&"unknown"))
	var runs: Array[String] = []
	for i in 3:
		card.on_swap(false)
		prime.call(card)
		if i == 2:
			var saved: Dictionary = JSON.parse_string(JSON.stringify(card.snapshot()))
			card.on_swap(false)
			card.restore(saved)
		var ctx := context(12)
		resolve.call(card, ctx)
		var events: Array[EffectEvent] = ctx.budget.drain()
		assert_gt(events.size(), 0)
		assert_eq(events.size(), card.outputs().size())
		for event in events:
			assert_eq(event.source_id, 17)
			assert_eq(event.archetype_id, card.archetype_id())
			assert_eq(event.tick, 12)
			assert_gt(event.generation, 0)
		runs.append(JSON.stringify(card.outputs()))
	assert_eq(runs[0], runs[1])
	assert_eq(runs[0], runs[2])
