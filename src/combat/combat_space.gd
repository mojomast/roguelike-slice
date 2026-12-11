class_name CombatSpace
extends RefCounted
## A private PhysicsServer2D space used only to resolve hits. Hitboxes and
## bullet pools register server areas here (no nodes, no scene tree), and
## gameplay asks it overlap and ray questions. Results are sorted so the
## simulation stays deterministic regardless of broadphase order.

enum Layer {
	PLAYER_HURT = 1,
	ENEMY_HURT = 2,
	PLAYER_SHOT = 4,
	ENEMY_SHOT = 8,
}

var space: RID
var _query := PhysicsShapeQueryParameters2D.new()
var _ray := PhysicsRayQueryParameters2D.new()
var _probe: RID
var _rect: RID
var _rect_query := PhysicsShapeQueryParameters2D.new()
var _areas: Array[RID] = []


func _init() -> void:
	space = PhysicsServer2D.space_create()
	PhysicsServer2D.space_set_active(space, true)
	_probe = PhysicsServer2D.circle_shape_create()
	PhysicsServer2D.shape_set_data(_probe, 1.0)
	_query.shape_rid = _probe
	_rect = PhysicsServer2D.rectangle_shape_create()
	PhysicsServer2D.shape_set_data(_rect, Vector2.ONE)
	_rect_query.shape_rid = _rect
	_rect_query.collide_with_areas = true
	_rect_query.collide_with_bodies = false
	_query.collide_with_areas = true
	_query.collide_with_bodies = false
	_ray.collide_with_areas = true
	_ray.collide_with_bodies = false
	_ray.hit_from_inside = true


## Creates an area on `layer`, tagged with `owner_id` so queries can map back.
func create_area(layer: int, owner_id: int) -> RID:
	var area := PhysicsServer2D.area_create()
	PhysicsServer2D.area_set_space(area, space)
	PhysicsServer2D.area_set_collision_layer(area, layer)
	PhysicsServer2D.area_set_collision_mask(area, 0)
	PhysicsServer2D.area_set_monitorable(area, true)
	PhysicsServer2D.area_attach_object_instance_id(area, owner_id)
	_areas.append(area)
	return area


## Safe to call after dispose(): areas it no longer tracks are ignored.
func free_area(area: RID) -> void:
	if _areas.has(area):
		_areas.erase(area)
		PhysicsServer2D.free_rid(area)


## Overlaps of a circle with areas on `mask`. Each result is
## {rid, shape, collider_id}, sorted by (collider_id, shape) for determinism.
func overlap_circle(center: Vector2, radius: float, mask: int, max_results: int = 64) -> Array:
	var state := PhysicsServer2D.space_get_direct_state(space)
	if state == null:
		return []
	PhysicsServer2D.shape_set_data(_probe, maxf(radius, 0.01))
	_query.transform = Transform2D(0.0, center)
	_query.collision_mask = mask
	var hits := state.intersect_shape(_query, max_results)
	hits.sort_custom(_by_owner_then_shape)
	return hits


## Overlaps of a thick segment (from -> to, full width) with areas on `mask`.
func overlap_segment(from: Vector2, to: Vector2, width: float, mask: int, max_results: int = 64) -> Array:
	var state := PhysicsServer2D.space_get_direct_state(space)
	if state == null:
		return []
	var d := to - from
	PhysicsServer2D.shape_set_data(_rect, Vector2(maxf(d.length() * 0.5, 0.5), maxf(width * 0.5, 0.5)))
	_rect_query.transform = Transform2D(d.angle(), (from + to) * 0.5)
	_rect_query.collision_mask = mask
	var hits := state.intersect_shape(_rect_query, max_results)
	hits.sort_custom(_by_owner_then_shape)
	return hits


## First area on `mask` crossed by the segment, or {} if none.
func raycast(from: Vector2, to: Vector2, mask: int) -> Dictionary:
	var state := PhysicsServer2D.space_get_direct_state(space)
	if state == null:
		return {}
	_ray.from = from
	_ray.to = to
	_ray.collision_mask = mask
	return state.intersect_ray(_ray)


func dispose() -> void:
	for area in _areas.duplicate():
		free_area(area)
	PhysicsServer2D.free_rid(_probe)
	PhysicsServer2D.free_rid(_rect)
	PhysicsServer2D.free_rid(space)


static func _by_owner_then_shape(a: Dictionary, b: Dictionary) -> bool:
	if a.collider_id != b.collider_id:
		return a.collider_id < b.collider_id
	return a.shape < b.shape
