extends "res://tests/weapons/archetypes/pending_case.gd"

var card: OrbitalFoundryBehaviour


func before_each() -> void:
	card = OrbitalFoundryBehaviour.new()


func _forge(c: OrbitalFoundryBehaviour) -> void:
	for i in 3:
		c.on_hit(hit(i))


func test_orbit_attacks_and_expires() -> void:
	_forge(card)
	assert_ne(card.positions(0, Vector2.ZERO), card.positions(1, Vector2.ZERO))
	card.on_tick(0, context())
	assert_eq(card.outputs()[0].effect_id, &"orbit_strike")
	card.on_tick(0, context(300))
	assert_true(card.positions(300, Vector2.ZERO).is_empty())


func test_forward_guard() -> void:
	_forge(card)
	card.set_evolution(&"vanguard")
	assert_eq(card.positions(0, Vector2.ZERO)[0], Vector2(96, 0))
	card.set_evolution(&"bulwark")
	var ctx := context()
	ctx.incoming = [{"id": 8, "pos": Vector2(99, 0)}]
	card.on_tick(0, ctx)
	assert_eq(card.outputs()[0].effect_id, &"intercept")
	assert_eq(card.outputs()[0].target_id, 8)


func test_cap_and_replay() -> void:
	for i in 10:
		_forge(card)
	assert_eq(card.snapshot().records.size(), 4)
	replay(card, _forge, func(c, ctx): c.on_tick(0, ctx))
