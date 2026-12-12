class_name FusionPayloads
extends RefCounted
## Runs fused essences as on-hit payloads. Weapons report hits; flush()
## turns each report into shards, lances, arcs, blasts, rings, ricochets and
## crits. Payload hits report again one level deeper, and the active
## recipe's `recursion` decides how deep that goes: that is the chain
## reaction behind the broken builds. A per-flush budget keeps even the
## worst cascade bounded.
##
## Deterministic: everything runs inside the fixed step, targets come from
## sorted CombatSpace queries and counters, never from an RNG.

## A depth-0 report procs on the same enemy at most once per this many ticks.
const PROC_GAP_TICKS := 10
## Hard ceiling on payloads per flush, recursion included.
const MAX_PROCS_PER_FLUSH := 40
const MAX_QUEUE := 128
const MAX_RINGS := 24
const RING_SPEED := 420.0
const RING_LIFETIME := 0.42
const RING_START_RADIUS := 12.0


class Report:
	var hitbox_id := 0
	var serial := -1
	var at := Vector2.ZERO
	var damage := 0.0
	var source: StringName = &""
	var depth := 0


class Ring:
	var position := Vector2.ZERO
	var radius := 0.0
	var max_radius := 0.0
	var speed := 0.0
	var age := 0.0
	var damage := 0.0
	var depth := 0
	var source: StringName = &""
	var vfx_handle := 0
	var hit: Dictionary = {}


## Essence id -> copies, and the order they fire in (stable).
var counts: Dictionary = {}
var order: Array[StringName] = []
var potency := 1.0
var recursion := 0
var proc_gap := PROC_GAP_TICKS
var rings: Array[Ring] = []
## Payloads executed and damage events dealt (stats and tests).
var procs := 0
var hits := 0

var _queue: Array[Report] = []
var _last_proc: Dictionary = {}
var _overcharge := 0
var _arc_seed := 0


func configure(essences: Array[StringName], p_potency: float, p_recursion: int, gap_mult: float) -> void:
	counts.clear()
	order.clear()
	for e in essences:
		if not counts.has(e):
			order.append(e)
		counts[e] = int(counts.get(e, 0)) + 1
	potency = p_potency
	recursion = maxi(0, p_recursion)
	proc_gap = maxi(1, int(round(PROC_GAP_TICKS * gap_mult)))


func active() -> bool:
	return not order.is_empty()


## Queues a hit for payloads. `source` is the essence that caused it.
func report(hb: Hitbox, at: Vector2, damage: float, source: StringName, depth: int = 0) -> void:
	if order.is_empty() or depth > recursion or _queue.size() >= MAX_QUEUE or hb == null:
		return
	var r := Report.new()
	r.hitbox_id = hb.get_instance_id()
	var e := hb.entity()
	r.serial = e.serial if e != null else -1
	r.at = at
	r.damage = damage
	r.source = source
	r.depth = depth
	_queue.append(r)


func flush(world: WorldContext) -> void:
	var budget := MAX_PROCS_PER_FLUSH
	var i := 0
	while i < _queue.size() and budget > 0:
		var r := _queue[i]
		i += 1
		if r.depth == 0:
			if world.tick - int(_last_proc.get(r.serial, -9999)) < proc_gap:
				continue
			_last_proc[r.serial] = world.tick
		for id in order:
			var n := int(counts[id]) - (1 if id == r.source else 0)
			if n <= 0 or budget <= 0:
				continue
			var ess := FusionLibrary.essence(id)
			if ess == null:
				continue
			budget -= 1
			procs += 1
			_run(ess, n, r, world)
	_queue.clear()


func clear() -> void:
	_queue.clear()
	_last_proc.clear()
	for ring in rings:
		if ring.vfx_handle > 0:
			VFX.stop(ring.vfx_handle)
	rings.clear()


func _amount(ess: EssenceDef, r: Report, n: int, world: WorldContext) -> float:
	var stack := 1.0 + 0.5 * float(n - 1)
	return r.damage * ess.damage_scale * potency * stack * world.rules.f("fusion_potency")


func _hit(world: WorldContext, hb: Hitbox, amount: float, at: Vector2, source: StringName, depth: int) -> void:
	world.damage(hb, amount * world.rules.f("damage_mult") * hb.damage_mult, at)
	hits += 1
	report(hb, at, amount, source, depth + 1)


func _run(ess: EssenceDef, n: int, r: Report, world: WorldContext) -> void:
	var amount := _amount(ess, r, n, world)
	match ess.payload:
		EssenceDef.Payload.RICOCHET:
			_ricochet(ess, n, r, amount, world)
		EssenceDef.Payload.SHRAPNEL:
			_rays(ess, ess.count + n + 1, ess.spread_deg, r, amount, world)
		EssenceDef.Payload.LANCE:
			_rays(ess, ess.count + n - 1, 8.0 * float(n - 1), r, amount, world)
		EssenceDef.Payload.OVERCHARGE:
			_overcharge_hit(ess, n, r, amount, world)
		EssenceDef.Payload.ARC:
			_arc(ess, ess.count + n - 1, r, amount, world)
		EssenceDef.Payload.BLAST:
			_blast(ess, n, r, amount, world)
		EssenceDef.Payload.RING:
			_spawn_rings(ess, ess.count + n - 1, r, amount)


func _ricochet(ess: EssenceDef, n: int, r: Report, amount: float, world: WorldContext) -> void:
	var left := ess.count + n - 1
	for hb in world.targets_near(r.at, ess.reach):
		if left <= 0:
			break
		if hb.entity() == null or hb.entity().serial == r.serial:
			continue
		left -= 1
		var d := hb.global_position - r.at
		if ess.vfx != &"":
			VFX.play(ess.vfx, r.at, {"rotation": d.angle(), "length": d.length()})
		_hit(world, hb, amount, hb.global_position, ess.id, r.depth)


## Shrapnel and lances: hitscan rays fanned around +X that pierce everything
## except the enemy that was struck.
func _rays(ess: EssenceDef, rays: int, fan_deg: float, r: Report, amount: float, world: WorldContext) -> void:
	rays = maxi(1, rays)
	var done := {r.serial: true}
	for k in rays:
		var t := 0.0 if rays == 1 else float(k) / float(rays - 1) - 0.5
		var angle := deg_to_rad(t * fan_deg)
		var to := r.at + Vector2.from_angle(angle) * ess.reach
		if ess.vfx != &"":
			VFX.play(ess.vfx, r.at, {"rotation": angle, "length": ess.reach})
		if world.combat == null:
			continue
		for hit in world.combat.overlap_segment(r.at, to, ess.width, CombatSpace.Layer.ENEMY_HURT, 16):
			var hb := instance_from_id(hit.collider_id) as Hitbox
			if hb == null or not hb.is_damageable() or hb.entity() == null or done.has(hb.entity().serial):
				continue
			done[hb.entity().serial] = true
			_hit(world, hb, amount, hb.global_position, ess.id, r.depth)


func _overcharge_hit(ess: EssenceDef, n: int, r: Report, amount: float, world: WorldContext) -> void:
	_overcharge += 1
	if _overcharge % maxi(1, ess.every - (n - 1)) != 0:
		return
	if not is_instance_id_valid(r.hitbox_id):
		return
	var hb := instance_from_id(r.hitbox_id) as Hitbox
	if hb == null or not hb.is_damageable():
		return
	if ess.vfx != &"":
		VFX.play(ess.vfx, r.at)
	_hit(world, hb, amount, r.at, ess.id, r.depth)


func _arc(ess: EssenceDef, hops: int, r: Report, amount: float, world: WorldContext) -> void:
	var points := PackedVector2Array([r.at])
	var visited := {r.serial: true}
	var from := r.at
	for _h in maxi(1, hops):
		var next: Hitbox = null
		for hb in world.targets_near(from, ess.reach):
			if hb.entity() != null and not visited.has(hb.entity().serial):
				next = hb
				break
		if next == null:
			break
		visited[next.entity().serial] = true
		points.append(next.global_position)
		_hit(world, next, amount, next.global_position, ess.id, r.depth)
		from = next.global_position
	if points.size() > 1 and ess.vfx != &"":
		_arc_seed += 1
		VFX.play(ess.vfx, r.at, {"points": points, "seed": _arc_seed})


## Explosions include the enemy that was struck, so BLAST still pays off
## against a lone boss.
func _blast(ess: EssenceDef, n: int, r: Report, amount: float, world: WorldContext) -> void:
	var radius := ess.reach * (1.0 + 0.25 * float(n - 1))
	if ess.vfx != &"":
		VFX.play(ess.vfx, r.at, {"intensity": radius / ess.reach})
	var done := {}
	for hb in world.targets_near(r.at, radius):
		if hb.entity() == null or done.has(hb.entity().serial):
			continue
		done[hb.entity().serial] = true
		_hit(world, hb, amount, hb.global_position, ess.id, r.depth)


func _spawn_rings(ess: EssenceDef, n: int, r: Report, amount: float) -> void:
	for k in maxi(1, n):
		if rings.size() >= MAX_RINGS:
			return
		var ring := Ring.new()
		ring.position = r.at
		ring.radius = RING_START_RADIUS
		ring.max_radius = ess.reach
		ring.speed = RING_SPEED * (1.0 - 0.25 * float(k))
		ring.damage = amount
		ring.depth = r.depth
		ring.source = ess.id
		ring.hit[r.serial] = true
		if ess.vfx != &"":
			ring.vfx_handle = VFX.play(ess.vfx, r.at)
		rings.append(ring)


## Rings roll forward and widen, hitting each enemy once.
func tick(dt: float, world: WorldContext) -> void:
	if rings.is_empty():
		return
	var alive: Array[Ring] = []
	for ring in rings:
		ring.age += dt
		ring.position += Vector2.RIGHT * ring.speed * dt
		ring.radius = lerpf(RING_START_RADIUS, ring.max_radius, clampf(ring.age / RING_LIFETIME, 0.0, 1.0))
		if ring.vfx_handle > 0:
			VFX.set_param(ring.vfx_handle, &"position", ring.position)
		if world.combat != null:
			for hit in world.combat.overlap_circle(ring.position, ring.radius, CombatSpace.Layer.ENEMY_HURT, 16):
				var hb := instance_from_id(hit.collider_id) as Hitbox
				if hb == null or not hb.is_damageable() or hb.entity() == null or ring.hit.has(hb.entity().serial):
					continue
				ring.hit[hb.entity().serial] = true
				_hit(world, hb, ring.damage, hb.global_position, ring.source, ring.depth)
		if ring.age < RING_LIFETIME and world.on_screen(ring.position, 40.0):
			alive.append(ring)
		elif ring.vfx_handle > 0:
			VFX.stop(ring.vfx_handle)
	rings = alive
