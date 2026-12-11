extends GutTest


func _pattern(shape: int, count: int, spread: float) -> PatternDef:
	var p := PatternDef.new()
	p.bullet = preload("res://data/bullets/enemy_round.tres")
	p.shape = shape
	p.count = count
	p.spread_deg = spread
	p.speed = 100.0
	return p


func test_ring_is_evenly_spaced() -> void:
	var heads := PatternRunner.headings_for(_pattern(PatternDef.Shape.RING, 8, 0.0), Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_eq(heads.size(), 8)
	assert_almost_eq(absf(heads[1] - heads[0]), 45.0, 0.001)


func test_aimed_single_points_at_target() -> void:
	var p := _pattern(PatternDef.Shape.SINGLE, 1, 0.0)
	p.aimed = true
	var heads := PatternRunner.headings_for(p, Vector2(500, 300), Vector2(100, 300), 0.0, 0.0, null)
	assert_almost_eq(Vector2.from_angle(deg_to_rad(heads[0])).x, -1.0, 0.001)


func test_fan_spans_spread() -> void:
	var p := _pattern(PatternDef.Shape.FAN, 3, 60.0)
	var heads := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	assert_almost_eq(heads[2] - heads[0], 60.0, 0.01)


func test_rank_adds_bullets() -> void:
	var p := _pattern(PatternDef.Shape.RING, 10, 0.0)
	p.rank_count = 2.0
	assert_eq(p.bullets_at_rank(0.0), 10)
	assert_eq(p.bullets_at_rank(2.0), 14)


func test_fire_spawns_into_field() -> void:
	var combat := CombatSpace.new()
	var field := BulletField.new()
	field.setup(combat)
	var n := PatternRunner.fire(_pattern(PatternDef.Shape.RING, 12, 0.0), field, BulletField.Team.ENEMY,
		Vector2(600, 300), Vector2(100, 300))
	assert_eq(n, 12)
	assert_eq(field.count(BulletField.Team.ENEMY), 12)
	field.dispose()
	field.free()
	combat.dispose()
