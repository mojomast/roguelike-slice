class_name DraftBalancer
extends RefCounted
## Weights upgrade draft offers against the last few drafts and the run's build.
## Standalone: candidates arrive as an Array of {id, tags:Array, weight:float}
## so this never needs the registry, a scene or the node tree. Time and RNG are
## passed in, and only the supplied RandomNumberGenerator drives the draw.

## How many drafts of history are remembered.
const RECENT_WINDOW: int = 3
## Multiplier for a candidate offered within the recent window.
const RECENT_PENALTY: float = 0.35
## Extra weight per tag shared with the build, as a fraction of base weight.
const SYNERGY_BONUS: float = 0.5
## Ceiling for the synergy multiplier, however many tags match.
const MAX_SYNERGY: float = 2.5
## Weight used when a candidate does not declare one.
const DEFAULT_WEIGHT: float = 1.0

var _recent: Array = []


## Rewards that echo the build's tags, up to MAX_SYNERGY, then discounts cards
## seen in the last RECENT_WINDOW drafts. Result maps candidate id -> weight.
func weights_for(candidates: Array, owned_tags: Dictionary) -> Dictionary:
	var owned: Dictionary = {}
	for key in owned_tags.keys():
		owned[String(key)] = true
	var out: Dictionary = {}
	for entry in candidates:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var candidate: Dictionary = entry
		if not candidate.has("id"):
			continue
		var id: Variant = candidate["id"]
		var weight: float = DEFAULT_WEIGHT
		if candidate.has("weight"):
			weight = maxf(float(candidate["weight"]), 0.0)
		var shared: int = _shared_tags(candidate, owned)
		if shared > 0:
			weight *= minf(1.0 + SYNERGY_BONUS * float(shared), MAX_SYNERGY)
		if _seen_recently(id):
			weight *= RECENT_PENALTY
		out[id] = weight
	return out


## Draws up to `count` unique ids without replacement, weighted by weights_for.
## The draw is recorded in the recent history so later drafts are discounted.
func draft(rng: RandomNumberGenerator, candidates: Array, owned_tags: Dictionary,
		count: int = 3) -> Array:
	var weights: Dictionary = weights_for(candidates, owned_tags)
	var pool: Array = []
	var pool_weights: Array = []
	var seen: Dictionary = {}
	for entry in candidates:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var candidate: Dictionary = entry
		if not candidate.has("id"):
			continue
		var id: Variant = candidate["id"]
		var key: String = String(id)
		if seen.has(key):
			continue
		seen[key] = true
		var weight: float = float(weights.get(id, 0.0))
		if weight <= 0.0:
			continue
		pool.append(id)
		pool_weights.append(weight)
	var out: Array = []
	while out.size() < count and not pool.is_empty():
		var index: int = _pick_index(rng, pool_weights)
		if index < 0:
			break
		out.append(pool[index])
		pool.remove_at(index)
		pool_weights.remove_at(index)
	note_offered(out)
	return out


## Records one draft's ids, keeping only the last RECENT_WINDOW drafts.
func note_offered(ids: Array) -> void:
	var entry: Array = []
	for id in ids:
		entry.append(String(id))
	_recent.append(entry)
	while _recent.size() > RECENT_WINDOW:
		_recent.pop_front()


## Serialisable recent history, e.g. to persist across a run save.
func to_dict() -> Dictionary:
	var history: Array = []
	for entry in _recent:
		var ids: Array = []
		for id in entry:
			ids.append(String(id))
		history.append(ids)
	return {"recent": history}


## Restores history produced by to_dict().
func from_dict(data: Dictionary) -> void:
	_recent.clear()
	var raw: Variant = data.get("recent", [])
	if raw is Array:
		for entry in raw:
			if entry is Array:
				var ids: Array = []
				for id in entry:
					ids.append(String(id))
				_recent.append(ids)
	while _recent.size() > RECENT_WINDOW:
		_recent.pop_front()


func _shared_tags(candidate: Dictionary, owned: Dictionary) -> int:
	if not candidate.has("tags"):
		return 0
	var tags: Variant = candidate["tags"]
	if not (tags is Array or tags is PackedStringArray):
		return 0
	var shared: Dictionary = {}
	for tag in tags:
		var key: String = String(tag)
		if owned.has(key):
			shared[key] = true
	return shared.size()


func _seen_recently(id: Variant) -> bool:
	var key: String = String(id)
	for entry in _recent:
		for recent_id in entry:
			if String(recent_id) == key:
				return true
	return false


func _pick_index(rng: RandomNumberGenerator, weights: Array) -> int:
	var total: float = 0.0
	for weight in weights:
		total += float(weight)
	if total <= 0.0:
		return -1
	var roll: float = rng.randf() * total
	for i in weights.size():
		roll -= float(weights[i])
		if roll < 0.0:
			return i
	return weights.size() - 1
