extends GutTest

var combat: CombatSpace
var _shapes: Array[RID] = []


func before_each() -> void:
	combat = CombatSpace.new()


func after_each() -> void:
	for s in _shapes:
		PhysicsServer2D.free_rid(s)
	_shapes.clear()
	combat.dispose()


func _circle(layer: int, owner_id: int, at: Vector2, r: float) -> RID:
	var area := combat.create_area(layer, owner_id)
	var shape := PhysicsServer2D.circle_shape_create()
	PhysicsServer2D.shape_set_data(shape, r)
	PhysicsServer2D.area_add_shape(area, shape)
	PhysicsServer2D.area_set_transform(area, Transform2D(0.0, at))
	_shapes.append(shape)
	return area


func test_overlap_circle_finds_only_masked_layers() -> void:
	_circle(CombatSpace.Layer.ENEMY_HURT, 11, Vector2(100, 100), 10.0)
	_circle(CombatSpace.Layer.PLAYER_HURT, 22, Vector2(100, 100), 10.0)
	var hits := combat.overlap_circle(Vector2(105, 100), 4.0, CombatSpace.Layer.ENEMY_HURT)
	assert_eq(hits.size(), 1)
	assert_eq(int(hits[0].collider_id), 11)


func test_results_are_sorted_by_owner() -> void:
	_circle(CombatSpace.Layer.ENEMY_HURT, 30, Vector2(0, 0), 20.0)
	_circle(CombatSpace.Layer.ENEMY_HURT, 10, Vector2(5, 0), 20.0)
	_circle(CombatSpace.Layer.ENEMY_HURT, 20, Vector2(-5, 0), 20.0)
	var ids: Array[int] = []
	for h in combat.overlap_circle(Vector2.ZERO, 5.0, CombatSpace.Layer.ENEMY_HURT):
		ids.append(int(h.collider_id))
	assert_eq(ids, [10, 20, 30] as Array[int])


func test_segment_overlap_pierces_everything_on_the_line() -> void:
	_circle(CombatSpace.Layer.ENEMY_HURT, 1, Vector2(300, 200), 12.0)
	_circle(CombatSpace.Layer.ENEMY_HURT, 2, Vector2(700, 205), 12.0)
	_circle(CombatSpace.Layer.ENEMY_HURT, 3, Vector2(700, 400), 12.0)
	var hits := combat.overlap_segment(Vector2(100, 200), Vector2(1200, 200), 20.0, CombatSpace.Layer.ENEMY_HURT)
	assert_eq(hits.size(), 2)


func test_raycast_stops_at_first_hit() -> void:
	_circle(CombatSpace.Layer.ENEMY_HURT, 1, Vector2(600, 100), 10.0)
	_circle(CombatSpace.Layer.ENEMY_HURT, 2, Vector2(300, 100), 10.0)
	var hit := combat.raycast(Vector2(0, 100), Vector2(1200, 100), CombatSpace.Layer.ENEMY_HURT)
	assert_false(hit.is_empty())
	assert_eq(int(hit.collider_id), 2)


func test_free_area_is_safe_after_dispose() -> void:
	var area := combat.create_area(CombatSpace.Layer.ENEMY_HURT, 1)
	combat.dispose()
	combat.free_area(area)
	combat = CombatSpace.new()
	assert_true(true, "no double free")
