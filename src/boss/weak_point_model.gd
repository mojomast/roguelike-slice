class_name WeakPointModel
extends RefCounted
## Boss weak-point bookkeeping, standalone (no Node tree, no scene).
##
## Each point runs its own exposure cycle: it is hittable for `open_s`
## seconds, then sealed for `closed_s` seconds, repeating forever. A point is
## invulnerable while sealed and after its hp is gone. Armour holds at
## `ARMORED_MULT` damage until every point is destroyed, then opens to 1.0.
##
## Time is always passed in by the caller (`now_s`), never read from the
## engine, so tests and replays stay deterministic.

## Damage scale applied while at least one weak point is still alive.
const ARMORED_MULT := 0.25


class WeakPoint:
	extends RefCounted

	var id: String = ""
	var max_hp: float = 0.0
	var hp: float = 0.0
	var open_s: float = 0.0
	var closed_s: float = 0.0
	var phase_offset_s: float = 0.0
	var exposed: bool = false
	var destroyed: bool = false


var _points: Dictionary = {}
var _order: Array[String] = []
var _destroyed: Array[String] = []


## Registers one point. A duplicate or empty id is ignored. A point added with
## non-positive hp starts destroyed (and still counts for armour).
func add_point(id: String, hp: float, open_s: float, closed_s: float,
		phase_offset_s: float = 0.0) -> void:
	if id.is_empty() or _points.has(id):
		return
	var p := WeakPoint.new()
	p.id = id
	p.max_hp = maxf(hp, 0.0)
	p.hp = p.max_hp
	p.open_s = maxf(open_s, 0.0)
	p.closed_s = maxf(closed_s, 0.0)
	p.phase_offset_s = phase_offset_s
	p.destroyed = p.hp <= 0.0
	p.exposed = not p.destroyed and _exposed_at(p, 0.0)
	_points[id] = p
	_order.append(id)
	if p.destroyed:
		_destroyed.append(id)


## Refreshes each point's cached exposure at `now_s`. Exposure itself is
## derived from the cycle, so this is bookkeeping for callers that want the
## state snapshotted once per fixed step; it is safe to call every frame.
func tick(now_s: float) -> void:
	for id: String in _order:
		var p: WeakPoint = _points[id] as WeakPoint
		p.exposed = _exposed_at(p, now_s)


func is_exposed(id: String, now_s: float) -> bool:
	var p: WeakPoint = _points.get(id) as WeakPoint
	if p == null:
		return false
	return _exposed_at(p, now_s)


## Applies damage only while the point is exposed and alive. Returns the
## damage actually dealt (clamped to the remaining hp); 0 otherwise.
func hit(id: String, damage: float, now_s: float) -> float:
	var p: WeakPoint = _points.get(id) as WeakPoint
	if p == null or p.destroyed:
		return 0.0
	if not _exposed_at(p, now_s):
		return 0.0
	var applied := minf(maxf(damage, 0.0), p.hp)
	p.hp -= applied
	if p.hp <= 0.0:
		p.hp = 0.0
		p.destroyed = true
		p.exposed = false
		_destroyed.append(p.id)
	return applied


## Ids in the order they were destroyed. Returns a copy.
func destroyed() -> Array:
	return _destroyed.duplicate()


## True once every registered point is destroyed. An empty model is broken:
## there is no armour left to hold, so `damage_multiplier` reads 1.0.
func armor_broken() -> bool:
	for id: String in _order:
		var p: WeakPoint = _points[id] as WeakPoint
		if not p.destroyed:
			return false
	return true


func damage_multiplier() -> float:
	return 1.0 if armor_broken() else ARMORED_MULT


## Plain-data snapshot for save/restore. `destroyed` keeps hit order so
## `destroyed()` round-trips exactly.
func to_dict() -> Dictionary:
	var points: Array[Dictionary] = []
	for id: String in _order:
		var p: WeakPoint = _points[id] as WeakPoint
		points.append({
			"id": p.id,
			"max_hp": p.max_hp,
			"hp": p.hp,
			"open_s": p.open_s,
			"closed_s": p.closed_s,
			"phase_offset_s": p.phase_offset_s,
			"destroyed": p.destroyed,
		})
	return {"points": points, "destroyed": _destroyed.duplicate()}


## Replaces this model's state with a snapshot from `to_dict`. Unknown or
## malformed rows are skipped rather than failing the load.
func from_dict(data: Dictionary) -> void:
	_points.clear()
	_order.clear()
	_destroyed.clear()
	var raw: Variant = data.get("points", [])
	if not raw is Array:
		return
	for row_v: Variant in raw as Array:
		if not row_v is Dictionary:
			continue
		var row: Dictionary = row_v as Dictionary
		var id: String = String(row.get("id", ""))
		if id.is_empty() or _points.has(id):
			continue
		var p := WeakPoint.new()
		p.id = id
		p.max_hp = maxf(float(row.get("max_hp", 0.0)), 0.0)
		p.hp = clampf(float(row.get("hp", p.max_hp)), 0.0, p.max_hp)
		p.open_s = maxf(float(row.get("open_s", 0.0)), 0.0)
		p.closed_s = maxf(float(row.get("closed_s", 0.0)), 0.0)
		p.phase_offset_s = float(row.get("phase_offset_s", 0.0))
		p.destroyed = bool(row.get("destroyed", false)) or p.hp <= 0.0
		if p.destroyed:
			p.hp = 0.0
		p.exposed = not p.destroyed and _exposed_at(p, 0.0)
		_points[id] = p
		_order.append(id)

	var saved: Array[String] = []
	var raw_destroyed: Variant = data.get("destroyed", [])
	if raw_destroyed is Array:
		for id_v: Variant in raw_destroyed as Array:
			var id: String = String(id_v)
			if saved.has(id):
				continue
			var p: WeakPoint = _points.get(id) as WeakPoint
			if p != null and p.destroyed:
				saved.append(id)
	for id: String in _order:
		var p: WeakPoint = _points[id] as WeakPoint
		if p.destroyed and not saved.has(id):
			saved.append(id)
	_destroyed = saved


func _exposed_at(p: WeakPoint, now_s: float) -> bool:
	if p.destroyed:
		return false
	if p.open_s <= 0.0:
		return false
	if p.closed_s <= 0.0:
		return true
	var cycle := p.open_s + p.closed_s
	var phase := fposmod(now_s + p.phase_offset_s, cycle)
	return phase < p.open_s
