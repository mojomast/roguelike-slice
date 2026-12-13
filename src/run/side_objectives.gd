class_name SideObjectives
extends RefCounted
## OBJ-1: optional per-sector side objectives (for example "kill 30 enemies
## without taking a hit", "collect 5 medals", "beat the boss in under 90s").
##
## Standalone and headless-safe: no Node tree, no EventBus hookup and no RNG of
## its own. The caller owns the pool (Dictionaries with `id`, `kind`, `target`
## and `reward`), hands in a seeded RandomNumberGenerator for the draw, and
## pumps facts into on_event()/on_hit_taken(). Nothing here touches gameplay.
##
## Objective kinds:
##   count  - on_event(id) adds amount to progress until it reaches target.
##   no_hit - stays active until on_hit_taken(); any matching event completes
##            it once target progress is reached.
##   timer  - must see its matching event on or before `target` seconds; once a
##            supplied now_s passes target it fails (expires).
##
## on_event() matches an objective when the event key equals its `id` or its
## `kind`, so callers can use either a specific channel ("medal") or the generic
## kind ("count"). Timers additionally expire on any event whose now_s is past
## their target, because now_s is the run clock.

const STATUS_ACTIVE := "active"
const STATUS_COMPLETED := "completed"
const STATUS_FAILED := "failed"
const STATUS_PAID := "paid"

const KIND_COUNT := "count"
const KIND_NO_HIT := "no_hit"
const KIND_TIMER := "timer"

const FORMAT_VERSION := 1

## The drawn objectives, in draw order. Each is a state Dictionary:
## {id, kind, target, reward, progress, status}.
var _objectives: Array[Dictionary] = []


## Draws up to `count` distinct objectives from `pool` and replaces the current
## set. The pool is not modified. Same rng seed + same pool -> same order.
func draw(rng: RandomNumberGenerator, pool: Array, count: int) -> Array:
	_objectives.clear()
	if rng == null or count <= 0 or pool.is_empty():
		return []
	var candidates: Array = pool.duplicate()
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: Variant = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = swap
	var seen: Dictionary = {}
	for entry: Variant in candidates:
		if _objectives.size() >= count:
			break
		if not (entry is Dictionary):
			continue
		var source: Dictionary = entry
		var id := String(source.get("id", ""))
		if id.is_empty() or seen.has(id):
			continue
		seen[id] = true
		_objectives.append(_make_instance(source))
	return _objectives.duplicate(true)


## Advances every active objective matching this event. `amount` is progress for
## count/no_hit objectives; `now_s` is the run clock used to expire timers.
func on_event(kind: String, amount: int = 1, now_s: float = 0.0) -> void:
	_expire_timers(now_s)
	for objective: Dictionary in _objectives:
		if String(objective["status"]) != STATUS_ACTIVE:
			continue
		if not _matches(objective, kind):
			continue
		if String(objective["kind"]) == KIND_TIMER:
			objective["status"] = STATUS_COMPLETED
		else:
			objective["progress"] = float(objective["progress"]) + float(amount)
			if float(objective["progress"]) >= float(objective["target"]):
				objective["status"] = STATUS_COMPLETED


## A hit was taken: every active no_hit objective fails and stays failed.
func on_hit_taken() -> void:
	for objective: Dictionary in _objectives:
		if String(objective["status"]) != STATUS_ACTIVE:
			continue
		if String(objective["kind"]) == KIND_NO_HIT:
			objective["status"] = STATUS_FAILED


## Objectives that succeeded and have not been paid yet, in draw order.
func completed() -> Array:
	var out: Array = []
	for objective: Dictionary in _objectives:
		if String(objective["status"]) == STATUS_COMPLETED:
			out.append(objective.duplicate(true))
	return out


## Pays every completed objective exactly once and returns the total reward.
## Paid objectives move to the paid state, so a second claim pays nothing.
func claim_rewards() -> int:
	var total := 0
	for objective: Dictionary in _objectives:
		if String(objective["status"]) != STATUS_COMPLETED:
			continue
		total += int(objective["reward"])
		objective["status"] = STATUS_PAID
	return total


## Snapshot for saving or handing to UI. Contains no object references.
func to_dict() -> Dictionary:
	return {
		"version": FORMAT_VERSION,
		"objectives": _objectives.duplicate(true),
	}


## Restores a snapshot produced by to_dict(). Unknown fields fall back to the
## same defaults used by draw(), so old saves stay loadable.
func from_dict(data: Dictionary) -> void:
	_objectives.clear()
	var rows: Array = data.get("objectives", [])
	for row: Variant in rows:
		if not (row is Dictionary):
			continue
		var source: Dictionary = row
		var objective := _make_instance(source)
		objective["progress"] = float(source.get("progress", 0.0))
		var status := String(source.get("status", STATUS_ACTIVE))
		if status in [STATUS_ACTIVE, STATUS_COMPLETED, STATUS_FAILED, STATUS_PAID]:
			objective["status"] = status
		_objectives.append(objective)


## Active objectives, in draw order.
func active() -> Array:
	var out: Array = []
	for objective: Dictionary in _objectives:
		if String(objective["status"]) == STATUS_ACTIVE:
			out.append(objective.duplicate(true))
	return out


func _expire_timers(now_s: float) -> void:
	for objective: Dictionary in _objectives:
		if String(objective["status"]) != STATUS_ACTIVE:
			continue
		if String(objective["kind"]) != KIND_TIMER:
			continue
		if now_s > float(objective["target"]):
			objective["status"] = STATUS_FAILED


func _matches(objective: Dictionary, kind: String) -> bool:
	return kind == String(objective["id"]) or kind == String(objective["kind"])


func _make_instance(source: Dictionary) -> Dictionary:
	var kind := String(source.get("kind", KIND_COUNT))
	if kind not in [KIND_COUNT, KIND_NO_HIT, KIND_TIMER]:
		kind = KIND_COUNT
	return {
		"id": String(source.get("id", "")),
		"kind": kind,
		"target": float(source.get("target", 0.0)),
		"reward": int(source.get("reward", 0)),
		"progress": 0.0,
		"status": STATUS_ACTIVE,
	}
