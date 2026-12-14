class_name EnemySizeRoller
extends RefCounted
## Decides, per spawn, whether an enemy is a brute, elite or giant, and
## enforces the lane limits. Deterministic: every call draws exactly three
## values from its own child stream, whatever the outcome, so limits and
## eligibility never shift later rolls or any other RNG.
##
## Limits never delete an enemy. A tier that would break a limit falls back
## to the next smaller tier or to a plain enemy.

const META_RANK := &"size_rank"
const META_RADIUS := &"size_radius"
const META_TIER := &"size_tier"

var table: EnemySizeTable
var _rng := SeededRng.new(1)
var _last_spawn: Dictionary = {}
var _spawned: Dictionary = {}


func _init(p_table: EnemySizeTable = null) -> void:
	table = p_table if p_table != null else EnemySizeTable.default()


func begin(rng: SeededRng) -> void:
	_rng = rng.child("enemy-size")
	_last_spawn.clear()
	_spawned.clear()


func spawned_count(tier_id: StringName) -> int:
	return int(_spawned.get(tier_id, 0))


## Returns null for a normal enemy. A returned pick is committed: the
## roller counts it toward min_gap and force_after.
func pick(def: EnemyDef, at: Vector2, elite: bool, ctx: WorldContext) -> EnemySizePick:
	var u_brute := _rng.randf()
	var u_giant := _rng.randf()
	var u_scale := _rng.randf()
	if table == null or def == null:
		return null
	if elite:
		var et := table.tier(&"elite")
		if et == null:
			return null
		var es := et.scale_for(u_scale)
		return _commit(et, es, _clamp_y(def, et, es, at.y, ctx), ctx.time)
	var cap := table.cap_for(def)
	if cap <= 0:
		return null
	var field := _survey(ctx)
	var order: Array[EnemySizeDef] = []
	var giant := table.tier(&"giant")
	var brute := table.tier(&"brute")
	if giant != null and cap >= giant.cap_level and _wants(giant, u_giant, ctx):
		order.append(giant)
	if brute != null and cap >= brute.cap_level and _wants(brute, u_brute, ctx):
		order.append(brute)
	for t in order:
		var s := t.scale_for(u_scale)
		var y := _clamp_y(def, t, s, at.y, ctx)
		if _allowed(def, t, s, at.x, y, field, ctx):
			return _commit(t, s, y, ctx.time)
	return null


func _wants(t: EnemySizeDef, u: float, ctx: WorldContext) -> bool:
	if ctx.time < t.min_time or ctx.rank < t.min_rank:
		return false
	if t.force_after > 0.0 and ctx.time >= t.force_after and spawned_count(t.id) == 0:
		return true
	return u < t.chance_for(ctx.rank, ctx.time)


func _commit(t: EnemySizeDef, s: float, y: float, time: float) -> EnemySizePick:
	_last_spawn[t.id] = time
	_spawned[t.id] = spawned_count(t.id) + 1
	return EnemySizePick.new(t, s, y)


func _clamp_y(def: EnemyDef, t: EnemySizeDef, s: float, y: float, ctx: WorldContext) -> float:
	var r := table.radius_for(def, t, s)
	var lo := ctx.bounds.position.y + table.edge_margin + r
	var hi := ctx.bounds.end.y - table.edge_margin - r
	if hi < lo:
		return ctx.bounds.get_center().y
	return clampf(y, lo, hi)


## One pass over the field: counts per tier and the big enemies' lane spans.
func _survey(ctx: WorldContext) -> Dictionary:
	var counts: Dictionary = {}
	var bigs: Array[Vector3] = []
	for e in ctx.enemies:
		if e == null or e.dead or not e.has_meta(META_RANK):
			continue
		var id: StringName = e.get_meta(META_TIER)
		counts[id] = int(counts.get(id, 0)) + 1
		bigs.append(Vector3(e.position.x, e.position.y, float(e.get_meta(META_RADIUS))))
	return {"counts": counts, "bigs": bigs}


func _allowed(def: EnemyDef, t: EnemySizeDef, s: float, x: float, y: float,
		field: Dictionary, ctx: WorldContext) -> bool:
	if t.max_total_hp > 0.0 and def.hp * t.hp_mult > t.max_total_hp:
		return false
	var counts: Dictionary = field["counts"]
	if int(counts.get(t.id, 0)) >= t.max_alive:
		return false
	var big_total := 0
	for k in counts:
		big_total += int(counts[k])
	if big_total >= table.max_big_alive:
		return false
	if ctx.time - float(_last_spawn.get(t.id, -1000.0)) < t.min_gap:
		return false
	var r := table.radius_for(def, t, s)
	var span := r * 2.0
	var bigs: Array = field["bigs"]
	for b: Vector3 in bigs:
		if absf(b.x - x) > table.lane_window_x:
			continue
		if absf(b.y - y) < r + b.z + table.lane_clearance:
			return false
		span += b.z * 2.0
	return span <= ctx.bounds.size.y * table.lane_max_block
