extends GutTest

const MASK := CombatSpace.Layer.PLAYER_HURT


func test_detach_retires_both_handles_and_reattach_uses_last_detached_radius() -> void:
	var combat := CombatSpace.new()
	var box := add_child_autofree(Hitbox.new()) as Hitbox
	box.team = Entity.Team.PLAYER
	box.position = Vector2(100, 200)
	box.set_radius(4.0)
	box.attach(combat)
	var old_area := box.area
	var old_shape := box._shape
	var edge := box.position + Vector2(10, 0)
	assert_eq(combat.overlap_circle(box.position, 1.0, MASK).size(), 1)
	assert_true(combat.overlap_circle(edge, 1.0, MASK).is_empty())
	box.detach()
	assert_false(box.area.is_valid())
	assert_false(box._shape.is_valid())
	assert_true(combat.overlap_circle(box.position, 1.0, MASK).is_empty())
	box.detach()
	box.set_radius(6.0)
	box.set_radius(12.0)
	assert_false(box.is_attached())
	assert_true(combat.overlap_circle(edge, 1.0, MASK).is_empty())
	box.attach(combat)
	assert_ne(box.area, old_area)
	assert_ne(box._shape, old_shape)
	var hits := combat.overlap_circle(edge, 1.0, MASK)
	assert_eq(hits.size(), 1)
	assert_eq(hits[0].collider_id, box.get_instance_id())
	assert_eq(hits[0].rid, box.area)
	box.set_radius(3.0)
	assert_true(combat.overlap_circle(edge, 1.0, MASK).is_empty())
	box.detach()
	combat.dispose()
