extends "res://tests/weapons/archetypes/pending_case.gd"

var card: SingularityDriverBehaviour


func before_each() -> void:
	card = SingularityDriverBehaviour.new()


func test_charge_release_and_cap() -> void:
	card.on_charge_stage(99, context())
	card.on_fire(context())
	card.on_fire(context())
	assert_eq(card.outputs().size(), 1)
	assert_eq(card.outputs()[0].damage, 100.0)


func test_thresholds_and_retention() -> void:
	card.set_evolution(&"critical_mass")
	card.set_evolution(&"remnant")
	card.on_charge_stage(4, context())
	card.on_fire(context())
	card.on_fire(context())
	assert_eq(card.outputs()[0].damage, 148.0)
	assert_eq(card.outputs()[1].payload.energy, 25)


func test_replay() -> void:
	replay(card, func(c): c.on_charge_stage(2, context()), func(c, ctx): c.on_fire(ctx))


func test_deferred_work_is_owned_by_budget_only() -> void:
	var ctx := context()
	ctx.budget = EffectBudget.new(3, 0)
	card.on_charge_stage(2, ctx)
	card.on_fire(ctx)
	assert_true(card.outputs().is_empty())
	assert_eq(ctx.budget.pending_count(), 1)
	ctx.budget.per_tick_events = 1
	ctx.budget.begin_tick(1)
	assert_eq(ctx.budget.drain()[0].damage, 25.0)
