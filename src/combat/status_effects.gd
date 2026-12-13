class_name StatusEffects
extends RefCounted
## Standalone status-effect model for enemies and bosses. Not wired to the
## simulation yet: the owner applies effects, ticks them with elapsed time and
## querie the resulting damage and movement multiplier.
##
## Kinds:
## - BURN: damage over time, source_power is damage per second.
## - SLOW: movement multiplier. Stacks up to MAX_SLOW_STACKS with diminishing
##   returns; re-applying refreshes the longest remaining duration.
## - SHOCK: on application may chain to the CHAIN_COUNT nearest neighbours
##   within CHAIN_RADIUS of the previous hop, damage falling off each hop.
##   Neighbours are supplied by the caller as [{id, pos}]; chain_targets() is a
##   pure deterministic query, so no RNG or global state is involved.
##
## All randomness and time are passed in by the caller so tests stay
## deterministic and headless-safe.

enum Kind { BURN, SLOW, SHOCK }

const MAX_SLOW_STACKS := 5
## Slow added by the first stack at source_power 1.0.
const SLOW_PER_STACK := 0.15
## Each further stack adds this fraction of the previous stack's slow.
const SLOW_STACK_FALLOFF := 0.6
## Never slow an entity below this movement multiplier.
const SLOW_MIN_MULT := 0.25
const CHAIN_COUNT := 3
const CHAIN_RADIUS := 240.0
## Damage multiplier of the first chained neighbour, relative to source_power.
const CHAIN_FIRST_MULT := 0.75
## Each further hop multiplies the previous hop's damage multiplier.
const CHAIN_HOP_FALLOFF := 0.6
const EPSILON := 0.0001

var _burn_left := 0.0
var _burn_dps := 0.0
var _slow_left := 0.0
var _slow_stacks := 0
var _slow_amount := 0.0
var _shock_left := 0.0
var _shock_power := 0.0


## Starts (or refreshes) `kind`. source_power is burn DPS, slow strength and
## shock base damage respectively; duration_s is the effect lifetime.
func apply(kind: Kind, source_power: float, duration_s: float) -> void:
	var power := maxf(source_power, 0.0)
	var duration := maxf(duration_s, 0.0)
	if duration <= 0.0:
		return
	match kind:
		Kind.BURN:
			_burn_dps = maxf(_burn_dps, power)
			_burn_left = maxf(_burn_left, duration)
		Kind.SLOW:
			if _slow_stacks < MAX_SLOW_STACKS:
				_slow_amount += SLOW_PER_STACK * power * pow(SLOW_STACK_FALLOFF, _slow_stacks)
				_slow_stacks += 1
			_slow_left = maxf(_slow_left, duration)
		Kind.SHOCK:
			_shock_power = maxf(_shock_power, power)
			_shock_left = maxf(_shock_left, duration)


func is_active(kind: Kind) -> bool:
	match kind:
		Kind.BURN:
			return _burn_left > 0.0
		Kind.SLOW:
			return _slow_left > 0.0
		Kind.SHOCK:
			return _shock_left > 0.0
	return false


## Advances every effect by dt and reports what it caused this step:
## {damage: float, speed_mult: float, expired: Array of Kind}.
func tick(dt: float) -> Dictionary:
	var damage := 0.0
	var expired: Array = []
	if dt > 0.0:
		if _burn_left > 0.0:
			damage += _burn_dps * minf(dt, _burn_left)
			_burn_left -= dt
			if _burn_left <= EPSILON:
				_burn_left = 0.0
				_burn_dps = 0.0
				expired.append(Kind.BURN)
		if _slow_left > 0.0:
			_slow_left -= dt
			if _slow_left <= EPSILON:
				_slow_left = 0.0
				_slow_stacks = 0
				_slow_amount = 0.0
				expired.append(Kind.SLOW)
		if _shock_left > 0.0:
			_shock_left -= dt
			if _shock_left <= EPSILON:
				_shock_left = 0.0
				_shock_power = 0.0
				expired.append(Kind.SHOCK)
	return {"damage": damage, "speed_mult": _speed_mult(), "expired": expired}


## Multiplier applied to the owner's speed while SLOW is active.
func _speed_mult() -> float:
	if _slow_left <= 0.0:
		return 1.0
	return clampf(1.0 - _slow_amount, SLOW_MIN_MULT, 1.0)


## Deterministic chain from origin_pos through at most CHAIN_COUNT neighbours
## within CHAIN_RADIUS of the previous hop. Each hop picks the nearest unvisited
## neighbour, ties broken by the lower id. Returns [{id, damage_mult}] with the
## multiplier falling off per hop. Empty while SHOCK is not active.
func chain_targets(origin_pos: Vector2, neighbours: Array) -> Array:
	var out: Array = []
	if _shock_left <= 0.0:
		return out
	var pool: Array[Dictionary] = []
	for entry in neighbours:
		var n: Dictionary = entry
		var id: int = int(n.get("id", -1))
		if id < 0:
			continue
		var pos: Vector2 = n.get("pos", Vector2.ZERO)
		pool.append({"id": id, "pos": pos})
	var visited: Array[int] = []
	var cursor := origin_pos
	var mult := CHAIN_FIRST_MULT
	for _hop in CHAIN_COUNT:
		var best_index := -1
		var best_id := 0
		var best_dist := INF
		for i in pool.size():
			var id: int = int(pool[i]["id"])
			if visited.has(id):
				continue
			var dist: float = cursor.distance_to(pool[i]["pos"])
			if dist > CHAIN_RADIUS:
				continue
			var closer := dist < best_dist - EPSILON
			var tie := absf(dist - best_dist) <= EPSILON and best_index >= 0 and id < best_id
			if closer or tie:
				best_index = i
				best_id = id
				best_dist = dist
		if best_index < 0:
			break
		visited.append(best_id)
		cursor = pool[best_index]["pos"]
		out.append({"id": best_id, "damage_mult": mult})
		mult *= CHAIN_HOP_FALLOFF
	return out


## Base shock damage stored by the last application, useful when multiplying
## the chain_targets() multipliers.
func shock_power() -> float:
	return _shock_power


func clear() -> void:
	_burn_left = 0.0
	_burn_dps = 0.0
	_slow_left = 0.0
	_slow_stacks = 0
	_slow_amount = 0.0
	_shock_left = 0.0
	_shock_power = 0.0


func to_dict() -> Dictionary:
	return {
		"burn_left": _burn_left,
		"burn_dps": _burn_dps,
		"slow_left": _slow_left,
		"slow_stacks": _slow_stacks,
		"slow_amount": _slow_amount,
		"shock_left": _shock_left,
		"shock_power": _shock_power,
	}


## Restores state written by to_dict(). Unknown or missing keys become zero.
func from_dict(data: Dictionary) -> void:
	clear()
	_burn_left = maxf(float(data.get("burn_left", 0.0)), 0.0)
	_burn_dps = maxf(float(data.get("burn_dps", 0.0)), 0.0)
	_slow_left = maxf(float(data.get("slow_left", 0.0)), 0.0)
	_slow_stacks = clampi(int(data.get("slow_stacks", 0)), 0, MAX_SLOW_STACKS)
	_slow_amount = maxf(float(data.get("slow_amount", 0.0)), 0.0)
	_shock_left = maxf(float(data.get("shock_left", 0.0)), 0.0)
	_shock_power = maxf(float(data.get("shock_power", 0.0)), 0.0)
