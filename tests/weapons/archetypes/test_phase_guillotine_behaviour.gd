extends "res://tests/weapons/archetypes/pending_case.gd"

var card: PhaseGuillotineBehaviour


func before_each() -> void:
	card = PhaseGuillotineBehaviour.new()


func _move(c: PhaseGuillotineBehaviour) -> void:
	var ctx := context()
	ctx.previous_position = Vector2(30, 12)
	ctx.dashing = true
	c.on_tick(0, ctx)


func test_delayed_movement() -> void:
	_move(card)
	card.on_tick(0, context(11))
	assert_true(card.outputs().is_empty())
	card.on_tick(0, context(12))
	assert_eq(card.outputs()[0].payload.width, 12.0)
	assert_eq(card.outputs()[0].payload.start, [30.0, 12.0])


func test_return_and_dash() -> void:
	card.set_evolution(&"aftercut")
	card.set_evolution(&"dash_edge")
	_move(card)
	card.on_tick(0, context(12))
	card.on_tick(0, context(24))
	assert_eq(card.outputs()[0].payload.width, 44.0)
	assert_eq(card.outputs()[1].payload.end, card.outputs()[0].payload.start)


func test_cap_and_replay() -> void:
	for i in 50:
		var ctx := context(i * 3)
		ctx.previous_position = Vector2.RIGHT
		card.on_tick(0, ctx)
	assert_eq(card.outputs().size(), 32)
	replay(card, _move, func(c, ctx): c.on_tick(0, ctx))
