class_name RailCollision
extends RefCounted

const DEFAULT_DEPTH_TOLERANCE: float = 0.25
const CONTACT_EPSILON: float = 0.000001


static func spheres_overlap(a_pos: Vector3, a_radius: float, b_pos: Vector3, b_radius: float,
		depth_tolerance: float = DEFAULT_DEPTH_TOLERANCE) -> bool:
	var combined_radius: float = maxf(0.0, a_radius) + maxf(0.0, b_radius)
	var depth_reach: float = combined_radius + maxf(0.0, depth_tolerance)
	if absf(a_pos.z - b_pos.z) > depth_reach + CONTACT_EPSILON:
		return false
	var lateral_delta := Vector2(a_pos.x - b_pos.x, a_pos.y - b_pos.y)
	return lateral_delta.length_squared() <= combined_radius * combined_radius + CONTACT_EPSILON


static func boxes_overlap(a_pos: Vector3, a_half: Vector3, b_pos: Vector3, b_half: Vector3,
		depth_tolerance: float = DEFAULT_DEPTH_TOLERANCE) -> bool:
	var a_extent := _absolute_half(a_half)
	var b_extent := _absolute_half(b_half)
	var tolerance: float = maxf(0.0, depth_tolerance)
	return absf(a_pos.x - b_pos.x) <= a_extent.x + b_extent.x + CONTACT_EPSILON \
		and absf(a_pos.y - b_pos.y) <= a_extent.y + b_extent.y + CONTACT_EPSILON \
		and absf(a_pos.z - b_pos.z) <= a_extent.z + b_extent.z + tolerance + CONTACT_EPSILON


static func sphere_box_overlap(sphere_pos: Vector3, sphere_radius: float, box_pos: Vector3,
		box_half: Vector3, depth_tolerance: float = DEFAULT_DEPTH_TOLERANCE) -> bool:
	var radius: float = maxf(0.0, sphere_radius)
	var extent: Vector3 = _absolute_half(box_half)
	var depth_reach: float = radius + extent.z + maxf(0.0, depth_tolerance)
	if absf(sphere_pos.z - box_pos.z) > depth_reach + CONTACT_EPSILON:
		return false
	var closest := Vector2(
		clampf(sphere_pos.x, box_pos.x - extent.x, box_pos.x + extent.x),
		clampf(sphere_pos.y, box_pos.y - extent.y, box_pos.y + extent.y)
	)
	var sphere_xy := Vector2(sphere_pos.x, sphere_pos.y)
	return sphere_xy.distance_squared_to(closest) <= radius * radius + CONTACT_EPSILON


static func _absolute_half(half: Vector3) -> Vector3:
	return Vector3(absf(half.x), absf(half.y), absf(half.z))
