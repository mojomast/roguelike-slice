class_name GrazeTracker
extends RefCounted
## Standalone bullet-graze scoring model for Shotty Pew Pew 2.
##
## Pure geometry: no physics nodes, no scene tree. The caller passes the
## player's position plus a flat list of bullets ({id: int, pos: Vector2}) and
## gets back the ids that just entered the graze band. A bullet grazes at most
## once until forget(id), so a near miss is never double-counted. Anything
## inside hit_radius is a hit, never a graze.
##
## The meter is a 0..1 reserve: each new graze adds GRAZE_FILL and tick(dt)
## drains it by DRAIN_PER_S. try_spend() only succeeds when the meter is full.

const GRAZE_MARGIN := 14.0
const GRAZE_FILL := 0.1
const DRAIN_PER_S := 0.25
const FULL_EPSILON := 0.0001

var _meter := 0.0
var _grazed := {}


## Newly grazed bullet ids for this check, sorted for determinism. Bullets in
## the band (hit_radius <= distance <= hit_radius + GRAZE_MARGIN) that have not
## grazed yet each add GRAZE_FILL to the meter. Bullet ids already remembered
## and bullets inside hit_radius are ignored.
func check(player_pos: Vector2, hit_radius: float, bullets: Array) -> Array:
	var found: Array[int] = []
	var inner := maxf(hit_radius, 0.0)
	var inner_sq := inner * inner
	var outer := inner + GRAZE_MARGIN
	var outer_sq := outer * outer
	for i in bullets.size():
		var entry: Variant = bullets[i]
		if not (entry is Dictionary):
			continue
		var b: Dictionary = entry
		var id: int = int(b.get("id", 0))
		if _grazed.has(id):
			continue
		var pos: Vector2 = b.get("pos", Vector2.ZERO)
		var d_sq := player_pos.distance_squared_to(pos)
		if d_sq < inner_sq or d_sq > outer_sq:
			continue
		_grazed[id] = true
		_meter = minf(_meter + GRAZE_FILL, 1.0)
		found.append(id)
	found.sort()
	return found


## Advances the drain clock and returns the clamped meter.
func tick(dt: float) -> float:
	if dt > 0.0:
		_meter = maxf(_meter - DRAIN_PER_S * dt, 0.0)
	return _meter


func meter() -> float:
	return _meter


func is_full() -> bool:
	return _meter >= 1.0 - FULL_EPSILON


## Spends a full meter. Returns false and changes nothing when not full.
func try_spend() -> bool:
	if not is_full():
		return false
	_meter = 0.0
	return true


## Allows `id` to graze again, e.g. when a bullet leaves play and is recycled.
func forget(id: int) -> void:
	_grazed.erase(id)


## Serializable snapshot; `grazed` is sorted so saves are deterministic.
func to_dict() -> Dictionary:
	var ids: Array[int] = []
	for id in _grazed:
		ids.append(int(id))
	ids.sort()
	return {"meter": _meter, "grazed": ids}


## Restores a snapshot produced by to_dict().
func from_dict(data: Dictionary) -> void:
	_meter = clampf(float(data.get("meter", 0.0)), 0.0, 1.0)
	_grazed.clear()
	var ids: Array = data.get("grazed", [])
	for id in ids:
		_grazed[int(id)] = true
