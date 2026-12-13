extends GutTest

var combat: CombatSpace
var field: BulletField


func before_each() -> void:
	combat = CombatSpace.new()
	field = BulletField.new()
	field.setup(combat)


func after_each() -> void:
	field.dispose()
	field.free()
	combat.dispose()


func _pattern(shape: int, count: int) -> PatternDef:
	var p := PatternDef.new()
	p.bullet = preload("res://data/bullets/enemy_round.tres")
	p.shape = shape
	p.count = count
	p.speed = 100.0
	p.angle_deg = 0.0
	return p


func test_wall_spawns_count_bullets_in_a_line() -> void:
	var p := _pattern(PatternDef.Shape.WALL, 5)
	p.wall_width = 240.0
	var spawned := PatternRunner.fire(p, field, BulletField.Team.ENEMY,
		Vector2(200, 300), Vector2.ZERO)
	assert_eq(spawned, 5)
	assert_eq(field.count(BulletField.Team.ENEMY), 5)
	var pool := field.pools[BulletField.Team.ENEMY]
	for i in 5:
		assert_almost_eq(pool.pos[i].x, 200.0, 0.001)
		assert_almost_eq(pool.pos[i].y, 180.0 + 60.0 * i, 0.001)
		assert_almost_eq(pool.vel[i].x, 100.0, 0.001)
		assert_almost_eq(pool.vel[i].y, 0.0, 0.001)


func test_wall_gap_skips_one_bullet() -> void:
	var p := _pattern(PatternDef.Shape.WALL, 5)
	p.wall_width = 240.0
	p.gap_index = 2
	var spawned := PatternRunner.fire(p, field, BulletField.Team.ENEMY,
		Vector2(200, 300), Vector2.ZERO)
	assert_eq(spawned, 4)
	assert_eq(field.count(BulletField.Team.ENEMY), 4)
	var pool := field.pools[BulletField.Team.ENEMY]
	var expected_y := PackedFloat32Array([180.0, 240.0, 360.0, 420.0])
	for i in expected_y.size():
		assert_almost_eq(pool.pos[i].y, expected_y[i], 0.001)


func test_arms_spawn_evenly_spaced_arms() -> void:
	var p := _pattern(PatternDef.Shape.ARMS, 6)
	p.arm_count = 3
	var headings := PatternRunner.headings_for(p, Vector2.ZERO, Vector2.ZERO, 30.0, 0.0, null)
	var expected := PackedFloat32Array([30.0, 150.0, 270.0, 30.0, 150.0, 270.0])
	assert_eq(headings.size(), 6)
	for i in expected.size():
		assert_almost_eq(headings[i], expected[i], 0.001)


func test_existing_shapes_unchanged() -> void:
	var fan := _pattern(PatternDef.Shape.FAN, 3)
	fan.angle_deg = 180.0
	fan.spread_deg = 60.0
	var fan_headings := PatternRunner.headings_for(fan, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, null)
	var expected_fan := PackedFloat32Array([150.0, 180.0, 210.0])
	assert_eq(fan_headings.size(), 3)
	for i in expected_fan.size():
		assert_almost_eq(fan_headings[i], expected_fan[i], 0.001)

	var ring := _pattern(PatternDef.Shape.RING, 4)
	ring.angle_deg = 180.0
	var ring_headings := PatternRunner.headings_for(ring, Vector2.ZERO, Vector2.ZERO, 15.0, 0.0, null)
	var expected_ring := PackedFloat32Array([195.0, 285.0, 375.0, 465.0])
	assert_eq(ring_headings.size(), 4)
	for i in expected_ring.size():
		assert_almost_eq(ring_headings[i], expected_ring[i], 0.001)
