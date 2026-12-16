class_name RailWeaponSpace
extends RefCounted
## Logical side-view pixels become rail units. A 920 px/s shot travels 23 u/s.
const UNITS := 0.025
const EPSILON := 0.000001

var mode: RearViewMode
var ids: Array[int] = []
var previous: Dictionary = {}
var empty: Dictionary = {}
var _query := {"id": -1, "t": INF}


func refresh() -> void:
	ids.clear()
	for i in mode.rail_space.count:
		var id: int = mode.rail_space.ids[i]
		if mode.entity_kinds.get(id, &"") in [&"drone", &"guardian"]:
			ids.append(id)
	ids.sort()
	for id: int in previous.keys():
		if mode.rail_space.find_id(id) < 0:
			previous.erase(id)


func remember() -> void:
	for id in ids:
		if exists(id):
			previous[id] = position(id)


func exists(id: int) -> bool:
	return mode != null and mode.rail_space.find_id(id) >= 0


func damageable(id: int) -> bool:
	if not exists(id):
		return false
	if mode.entity_kinds.get(id, &"") == &"guardian":
		return mode.flight.sprites.get(id, "") == "miniboss_weakpoint"
	return mode.entity_kinds.get(id, &"") == &"drone"


func position(id: int) -> Vector3:
	var slot := mode.rail_space.find_id(id)
	return mode.rail_space.positions[slot] if slot >= 0 else Vector3.ZERO


func radius(id: int) -> float:
	var slot := mode.rail_space.find_id(id)
	return mode.rail_space.radii[slot] if slot >= 0 else 0.0


func overlaps(id: int, at: Vector3, reach: float) -> bool:
	return exists(id) and at.distance_squared_to(position(id)) <= pow(reach + radius(id), 2)


func direction(origin: Vector3) -> Vector3:
	return (mode.reticle_position() - origin).normalized()


static func side(direction_vector: Vector3) -> Vector3:
	var result := Vector3.UP.cross(direction_vector)
	return result.normalized() if result.length_squared() > EPSILON else Vector3.RIGHT


static func lift(vector: Vector2, forward: Vector3, lateral: Vector3) -> Vector3:
	return forward * vector.x + lateral * vector.y


## Swept sphere intersection, including moving targets. Result is segment t.
func crossing(id: int, start: Vector3, end: Vector3, width: float, swept: bool = false) -> float:
	if not exists(id):
		return INF
	var at := position(id)
	var old: Vector3 = previous.get(id, at) if swept else at
	var a := start - old
	var v := (end - at) - a
	var r := radius(id) + maxf(0.0, width)
	var c := a.length_squared() - r * r
	if c <= 0.0:
		return 0.0
	var length_sq := v.length_squared()
	if length_sq <= EPSILON:
		return INF
	var b := a.dot(v)
	var discriminant := b * b - length_sq * c
	if discriminant < 0.0:
		return INF
	var t := (-b - sqrt(discriminant)) / length_sq
	return t if t >= 0.0 and t <= 1.0 else INF


func first(start: Vector3, end: Vector3, width: float, skipped: Dictionary,
		swept: bool = false, armor: bool = true) -> Dictionary:
	var best := INF
	var selected := -1
	for id in ids:
		if skipped.has(id) or (not armor and not damageable(id)):
			continue
		var t := crossing(id, start, end, width, swept)
		if t < best:
			best = t
			selected = id
	_query.id = selected
	_query.t = best
	return _query


func nearest(at: Vector3, reach: float, skipped: Dictionary, min_z: float = -INF,
		hull_overlap: bool = false) -> int:
	var best := INF if hull_overlap else reach * reach
	var selected := -1
	for id in ids:
		if skipped.has(id) or not damageable(id):
			continue
		if hull_overlap and not overlaps(id, at, reach):
			continue
		var p := position(id)
		if p.z < min_z:
			continue
		var distance_sq := at.distance_squared_to(p)
		if distance_sq < best:
			best = distance_sq
			selected = id
	return selected
