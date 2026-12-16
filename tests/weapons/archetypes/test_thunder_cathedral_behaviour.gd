extends "res://tests/weapons/archetypes/pending_case.gd"

var card: ThunderCathedralBehaviour


func before_each() -> void:
	card = ThunderCathedralBehaviour.new()


func _link(c: ThunderCathedralBehaviour) -> void:
	c.on_hit(hit(1))
	c.on_hit(hit(2))


func test_links_and_density() -> void:
	_link(card)
	var ctx := context()
	ctx.targets.append({"id": 3, "pos": Vector2(80, 0)})
	card.on_hit(hit(3))
	card.on_tick(0, ctx)
	assert_eq(card.outputs().size(), 6)
	assert_almost_eq(float(card.outputs()[0].damage), 6.0, 0.01)
	card.clear_outputs()
	card.on_hit(hit(1))
	ctx.targets[0].pos = Vector2(900, 0)
	card.on_tick(0, ctx)
	assert_true(card.outputs().is_empty())


func test_duration_and_reflection() -> void:
	card.set_evolution(&"long_hymn")
	_link(card)
	card.on_tick(0, context(100))
	assert_eq(card.outputs().size(), 2)
	card.set_evolution(&"reprise")
	card.on_reflect(hit(2))
	card.on_tick(0, context(101))
	assert_eq(card.outputs().back().effect_id, &"reprise")
	card.on_tick(0, context(180))
	assert_eq(card.snapshot().records.size(), 0)


func test_cap_and_replay() -> void:
	for i in 40:
		card.on_hit(hit(i))
	assert_eq(card.snapshot().records.size(), 8)
	replay(card, _link, func(c, ctx): c.on_tick(0, ctx))
