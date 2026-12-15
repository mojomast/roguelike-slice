extends "res://tests/weapons/archetypes/pending_case.gd"

var card: StormHarvesterBehaviour


func before_each() -> void:
	card = StormHarvesterBehaviour.new()


func _skim(c: StormHarvesterBehaviour) -> void:
	var ctx := context()
	ctx.incoming = [{"id": 1, "pos": Vector2(18, 0)}, {"id": 2, "pos": Vector2(18, 0)},
		{"id": 3, "pos": Vector2.ZERO}, {"id": 4, "pos": Vector2(9, 0), "hostile": false}]
	c.on_tick(0, ctx)
	c.on_tick(0, ctx)


func _finish(c: StormHarvesterBehaviour, ctx: Dictionary) -> void:
	ctx.incoming = [{"id": 5, "pos": Vector2(10, 0)}]
	c.on_tick(0, ctx)


func test_distinct_near_misses_and_replay() -> void:
	_skim(card)
	assert_eq(card.snapshot().meter, 2)
	assert_true(card.outputs().is_empty())
	replay(card, _skim, _finish)
	assert_eq(card.outputs()[0].effect_id, &"lightning")


func test_perfect_bonus_and_shockwave() -> void:
	card.set_evolution(&"razor_air")
	card.set_evolution(&"thunderclap")
	_finish(card, context())
	assert_eq(card.outputs().size(), 2)
	assert_eq(card.outputs()[1].payload.radius, 80.0)


func test_tracking_cap() -> void:
	var ctx := context()
	ctx.incoming = []
	for i in 100:
		ctx.incoming.append({"id": i, "pos": Vector2(12, 0)})
	card.on_tick(0, ctx)
	assert_eq(card.snapshot().records.size(), 12)
