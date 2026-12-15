class_name RailSpace
extends RefCounted

const FIXED_DT: float = 1.0 / 60.0
const FIXED_DT_EPSILON: float = 0.0000001
const DEFAULT_CAPACITY: int = 256
const DEFAULT_MAX_AGE: float = 60.0
const DEFAULT_DEPTH_BOUNDS := Vector2(-64.0, 2048.0)
const DEFAULT_LATERAL_LIMIT: float = 1024.0
const DEFAULT_VERTICAL_LIMIT: float = 1024.0

var capacity: int
var count: int = 0
var tick_count: int = 0
var time: float = 0.0
var max_age: float = DEFAULT_MAX_AGE
var depth_bounds: Vector2 = DEFAULT_DEPTH_BOUNDS
var lateral_limit: float = DEFAULT_LATERAL_LIMIT
var vertical_limit: float = DEFAULT_VERTICAL_LIMIT

var ids := PackedInt64Array()
var positions := PackedVector3Array()
var velocities := PackedVector3Array()
var radii := PackedFloat32Array()
var ages := PackedFloat32Array()
var wander := PackedFloat32Array()


func _init(p_capacity: int = DEFAULT_CAPACITY) -> void:
	capacity = maxi(1, p_capacity)
	ids.resize(capacity)
	positions.resize(capacity)
	velocities.resize(capacity)
	radii.resize(capacity)
	ages.resize(capacity)
	wander.resize(capacity)


func spawn(entity_id: int, position: Vector3, velocity: Vector3, radius: float, lateral_wander: float = 0.0) -> int:
	if entity_id <= 0 or radius < 0.0 or lateral_wander < 0.0:
		return -1
	if count >= capacity or find_id(entity_id) >= 0:
		return -1
	var slot: int = count
	count += 1
	ids[slot] = entity_id
	positions[slot] = position
	velocities[slot] = velocity
	radii[slot] = radius
	ages[slot] = 0.0
	wander[slot] = lateral_wander
	return slot


func find_id(entity_id: int) -> int:
	for slot in count:
		if ids[slot] == entity_id:
			return slot
	return -1


func despawn(entity_id: int) -> bool:
	var slot: int = find_id(entity_id)
	if slot < 0:
		return false
	_remove_slot(slot)
	return true


func clear() -> void:
	count = 0


func reset() -> void:
	clear()
	tick_count = 0
	time = 0.0


func step(dt: float, step_time: float, rng: RandomNumberGenerator) -> bool:
	if rng == null or absf(dt - FIXED_DT) > FIXED_DT_EPSILON:
		return false
	tick_count += 1
	time = step_time
	var slot: int = 0
	while slot < count:
		var velocity: Vector3 = velocities[slot]
		var steer: float = wander[slot]
		if steer > 0.0:
			velocity.x += rng.randf_range(-steer, steer) * dt
			velocity.y += rng.randf_range(-steer, steer) * dt
		velocities[slot] = velocity
		positions[slot] = positions[slot] + velocity * dt
		ages[slot] = ages[slot] + dt
		if _outside(slot):
			_remove_slot(slot)
			continue
		slot += 1
	return true


func snapshot() -> Dictionary:
	return {
		"capacity": capacity,
		"count": count,
		"tick": tick_count,
		"time": time,
		"ids": ids.slice(0, count),
		"positions": positions.slice(0, count),
		"velocities": velocities.slice(0, count),
		"radii": radii.slice(0, count),
		"ages": ages.slice(0, count),
		"wander": wander.slice(0, count),
	}


func _outside(slot: int) -> bool:
	var position: Vector3 = positions[slot]
	if max_age > 0.0 and ages[slot] >= max_age:
		return true
	return position.z < depth_bounds.x or position.z > depth_bounds.y \
		or absf(position.x) > lateral_limit or absf(position.y) > vertical_limit


func _remove_slot(slot: int) -> void:
	var last: int = count - 1
	if slot != last:
		ids[slot] = ids[last]
		positions[slot] = positions[last]
		velocities[slot] = velocities[last]
		radii[slot] = radii[last]
		ages[slot] = ages[last]
		wander[slot] = wander[last]
	count -= 1
