extends "res://tests/weapons/archetypes/pending_case.gd"

var card: VoidAnchorsBehaviour


func before_each() -> void:
	card = VoidAnchorsBehaviour.new()


func _deploy(c: VoidAnchorsBehaviour) -> void:
	var ctx := context()
	for point in [Vector2.ZERO, Vector2(100, 0), Vector2(100, 100)]:
		ctx.position = point
		c.on_fire(ctx)


func test_links_and_expiry() -> void:
	_deploy(card)
	card.on_tick(0, context())
	assert_eq(card.outputs().size(), 2)
	card.clear_outputs()
	card.on_tick(0, context(180))
	assert_true(card.outputs().is_empty())


func test_triangle_and_collapse() -> void:
	_deploy(card)
	var ctx := context()
	ctx.targets = [{"id": 7, "pos": Vector2(50, 50)}]
	card.on_tick(0, ctx)
	assert_true(card.outputs().is_empty())
	card.set_evolution(&"triangulation")
	ctx.tick = 15
	ctx.budget.begin_tick(15)
	card.on_tick(0, ctx)
	assert_eq(card.outputs()[0].target_id, 7)
	card.set_evolution(&"implosion")
	ctx.collapse = true
	card.on_fire(ctx)
	assert_eq(card.outputs().size(), 4)
	assert_true(card.snapshot().records.is_empty())


func test_cap_and_replay() -> void:
	_deploy(card)
	_deploy(card)
	assert_eq(card.snapshot().records.size(), 3)
	replay(card, _deploy, func(c, ctx): c.on_tick(0, ctx))
