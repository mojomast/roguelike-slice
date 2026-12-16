class_name RailGrazeModel
extends RefCounted
## Called only on the non-contact branch of the authoritative hull test.
## Don't mark the incoming rim of a shot which is still closing on the hull.

const MAX_ROWS := 64
const UNITS := RailWeaponSpace.UNITS
var _marked: Dictionary = {}
var _facts: Array[Dictionary] = []


func observe(mode: RearViewMode, slot: int, tick: int) -> void:
	var pool := mode.rail_space
	var id := pool.ids[slot]
	var interaction := mode.flight.projectile_class(mode, id)
	if interaction < 0 or _marked.has(id) or _facts.size() >= MAX_ROWS:
		return
	var offset := pool.positions[slot] - mode.player_position
	if offset.dot(pool.velocities[slot]) < -RailWeaponSpace.EPSILON:
		return
	var gap := (offset.length() - mode.PLAYER_RADIUS - pool.radii[slot]) / UNITS
	if gap <= 0.0 or gap > 16.0:
		return
	_marked[id] = true
	_facts.append({"id": id, "rail_pos": pool.positions[slot], "hostile": true,
		"radius": pool.radii[slot] / UNITS, "interaction": interaction,
		"gap": gap, "perfect": gap <= 3.00001, "tick": tick})


func forget(id: int) -> void:
	_marked.erase(id)


func drain() -> Array[Dictionary]:
	var rows := _facts
	_facts = []
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
	return rows


func clear() -> void:
	_marked.clear()
	_facts.clear()
