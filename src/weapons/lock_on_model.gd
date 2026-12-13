class_name LockOnModel
extends RefCounted
## R-Type / Rez style lock-on charge, standalone and headless-safe.
##
## Call [method hold] every step with the reticle rectangle and the current
## targets (`{id, pos}` dictionaries). Every target whose position is inside
## the reticle charges its own timer and gains one lock per
## [constant LOCK_INTERVAL_S], up to [constant LOCKS_PER_TARGET] per target
## and [constant MAX_LOCKS] across the reticle. [method release] turns the
## accumulated locks into one shot per lock and clears them.
##
## Locks persist while a target stays alive even if it leaves the reticle;
## only the partial charge towards the next lock is lost when it leaves.
## Time is passed in by the caller (fixed step) and no RNG, clock or node
## tree is used, so tests are deterministic.

## Seconds of dwell time inside the reticle that buy one lock on a target.
const LOCK_INTERVAL_S := 0.12
## Most locks the whole reticle may hold at once.
const MAX_LOCKS := 8
## Most locks a single target may hold at once.
const LOCKS_PER_TARGET := 3

## id -> accumulated lock count.
var _locks: Dictionary = {}
## id -> partial progress towards the next lock, in seconds.
var _charge: Dictionary = {}
## Ids in the order they first locked, so output order is stable.
var _order: Array = []
var _total := 0


## Charges targets inside [param reticle_rect] by [param dt] seconds and
## returns the ids that gained a lock this step (one entry per new lock).
func hold(dt: float, reticle_rect: Rect2, targets: Array) -> Array:
	var newly: Array = []
	var present: Dictionary = {}
	var step := maxf(dt, 0.0)
	for entry in targets:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var id: Variant = (entry as Dictionary).get("id")
		var pos: Variant = (entry as Dictionary).get("pos")
		if id == null or not (pos is Vector2):
			continue
		if not reticle_rect.has_point(pos as Vector2):
			continue
		present[id] = true
		var count: int = int(_locks.get(id, 0))
		if count >= LOCKS_PER_TARGET or _total >= MAX_LOCKS:
			_charge[id] = 0.0
			continue
		var charge: float = float(_charge.get(id, 0.0)) + step
		var gained := 0
		while charge >= LOCK_INTERVAL_S and count < LOCKS_PER_TARGET and _total < MAX_LOCKS:
			charge -= LOCK_INTERVAL_S
			count += 1
			_total += 1
			gained += 1
			newly.append(id)
		if gained > 0:
			if not _locks.has(id):
				_order.append(id)
			_locks[id] = count
		if count >= LOCKS_PER_TARGET or _total >= MAX_LOCKS:
			_charge[id] = 0.0
		else:
			_charge[id] = charge
	# Targets that left the reticle lose only their partial charge.
	for key in _charge.keys():
		if not present.has(key):
			_charge[key] = 0.0
	return newly


## Current locks as `{id, count}` dictionaries in first-locked order.
func locked() -> Array:
	var out: Array = []
	for id in _order:
		var count: int = int(_locks.get(id, 0))
		if count > 0:
			out.append({"id": id, "count": count})
	return out


## Consumes every lock: returns one `{target_id}` shot dictionary per lock
## and clears both the locks and the partial charge timers.
func release() -> Array:
	var shots: Array = []
	for id in _order:
		var count: int = int(_locks.get(id, 0))
		for _i in count:
			shots.append({"target_id": id})
	_locks.clear()
	_charge.clear()
	_order.clear()
	_total = 0
	return shots


## Drops every lock and pending charge on [param id], for a dead target.
func forget(id: Variant) -> void:
	if _locks.has(id):
		_total -= int(_locks.get(id, 0))
		_locks.erase(id)
		_order.erase(id)
	_charge.erase(id)
	if _total < 0:
		_total = 0
