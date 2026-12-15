extends "res://tests/weapons/archetypes/pending_case.gd"

var card: PrismaticChoirBehaviour


func before_each() -> void:
	card = PrismaticChoirBehaviour.new()


func _deploy(c: PrismaticChoirBehaviour) -> void:
	var ctx := context()
	ctx.deploy = true
	ctx.position = Vector2(20, 0)
	c.on_fire(ctx)


func test_split_and_expiry() -> void:
	_deploy(card)
	card.on_fire(context(1))
	assert_eq(card.outputs().size(), 2)
	assert_ne(card.outputs()[0].payload.aim, card.outputs()[1].payload.aim)
	card.clear_outputs()
	card.on_fire(context(150))
	assert_true(card.outputs().is_empty())


func test_movement_and_conversion() -> void:
	card.set_evolution(&"drifting_glass")
	card.set_evolution(&"spectrum")
	_deploy(card)
	card.on_fire(context(10))
	assert_eq(card.outputs()[0].payload.pos, [30.0, 0.0])
	assert_eq(card.outputs()[0].damage_kind, &"solar")


func test_cap_and_replay() -> void:
	for i in 10:
		_deploy(card)
	assert_eq(card.snapshot().records.size(), 3)
	replay(card, _deploy, func(c, ctx): c.on_fire(ctx))
