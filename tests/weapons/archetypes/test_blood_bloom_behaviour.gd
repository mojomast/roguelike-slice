extends "res://tests/weapons/archetypes/pending_case.gd"

var card: BloodBloomBehaviour


func before_each() -> void:
	card = BloodBloomBehaviour.new()


func _seed(c: BloodBloomBehaviour) -> void:
	c.on_hit(hit(1))
	c.on_hit(hit(1))
	c.on_kill(hit(1))


func test_marks_spread_with_safe_default() -> void:
	_seed(card)
	card.on_tick(0, context())
	assert_eq(card.outputs()[0].damage, 8.0)
	assert_eq(card.outputs()[0].payload.style, "petals")
	assert_eq(card.snapshot().records[0].id, 2)


func test_radius_heal_and_gore_opt_in() -> void:
	var ctx := context()
	ctx.targets[1].pos = Vector2(150, 0)
	ctx.gore_enabled = true
	_seed(card)
	card.on_tick(0, ctx)
	assert_true(card.outputs().is_empty())
	card.set_evolution(&"pollen_front")
	card.set_evolution(&"nectar")
	_seed(card)
	card.on_tick(0, ctx)
	assert_eq(card.outputs()[0].payload.heal, 2.0)
	assert_eq(card.outputs()[1].payload.style, "blood")


func test_cap_and_replay() -> void:
	for i in 40:
		card.on_hit(hit(i))
	assert_eq(card.snapshot().records.size(), 12)
	replay(card, _seed, func(c, ctx): c.on_tick(0, ctx))
