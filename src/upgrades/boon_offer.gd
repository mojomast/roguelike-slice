class_name BoonOffer
extends RefCounted
## Post-boss reward chooser, separate from the between-sector draft.
##
## The pool is plain data so a boss table can own it:
##   {"id": "overcharged_core", "rarity": "rare", "tags": ["weapon"]}
## Draws are deterministic and come only from the injected SeededRng. Costs are
## tracked per offer (the first reroll is free); a wallet is owned by whoever
## shows the offer, so this class never touches run currency itself.

## Default number of cards dealt by make_offer().
const DEFAULT_OFFER_COUNT := 3
## Rarity ladder, weakest to strongest. "Or better" floors walk up this list.
const RARITY_ORDER: Array[String] = ["common", "uncommon", "rare"]
## Weighted draw chance per rarity; a rarer boon should feel rarer.
const RARITY_WEIGHTS: Dictionary = {
	"common": 6.0,
	"uncommon": 3.0,
	"rare": 1.0,
}
## Weight of a rarity missing from RARITY_WEIGHTS (content typo safety net).
const DEFAULT_RARITY_WEIGHT := 1.0
## Cost of each successive reroll for one offer; the first one is free.
const REROLL_COST: Array[int] = [0, 1, 2, 4]
## Reward granted once by skip() after a boss.
const SKIP_REWARD := 1
## Bounded redraws when a reroll accidentally lands on the same set.
const MAX_REROLL_TRIES := 12

var _pool: Array[Dictionary] = []
var _rng: SeededRng
var _offer: Array[Dictionary] = []
var _floor := ""
var _locked := false
var _picked: Dictionary = {}
var _skipped := false
var _reward := 0
var _rerolls := 0
var _spent := 0


func _init(pool: Array[Dictionary] = [], rng: SeededRng = null) -> void:
	_rng = rng if rng != null else SeededRng.new(0)
	for boon in pool:
		_add_boon(boon)


static func boon_id(boon: Dictionary) -> String:
	return String(boon.get("id", ""))


static func boon_rarity(boon: Dictionary) -> String:
	return String(boon.get("rarity", "common")).to_lower()


## Index in RARITY_ORDER, or -1 for an unknown rarity string.
static func rarity_rank(rarity: String) -> int:
	return RARITY_ORDER.find(rarity.to_lower())


static func rarity_weight(rarity: String) -> float:
	var key := rarity.to_lower()
	if RARITY_WEIGHTS.has(key):
		return float(RARITY_WEIGHTS[key])
	return DEFAULT_RARITY_WEIGHT


## Deals a fresh offer of up to `count` distinct boons. A `rarity_floor`
## guarantees one card at that rarity or better whenever the pool has one.
func make_offer(count: int = DEFAULT_OFFER_COUNT, rarity_floor: String = "") -> Array[Dictionary]:
	if _locked:
		return current_offer()
	_floor = rarity_floor.to_lower()
	if not RARITY_ORDER.has(_floor):
		_floor = ""
	_rerolls = 0
	_spent = 0
	_picked = {}
	_skipped = false
	_reward = 0
	if count > 0:
		_offer = _draw(_pool, count)
	else:
		_offer = []
	return current_offer()


func current_offer() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for boon in _offer:
		out.append(boon.duplicate(true))
	return out


## Replaces the cards on screen. A locked offer stays as it was picked.
func set_offer(next: Array[Dictionary]) -> void:
	if _locked:
		return
	var replaced: Array[Dictionary] = []
	for boon in next:
		replaced.append(boon.duplicate(true))
	_offer = replaced


func pool() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for boon in _pool:
		out.append(boon.duplicate(true))
	return out


## Cost of the next reroll for the current offer, clamped to the last entry.
func reroll_cost() -> int:
	var index := mini(_rerolls, REROLL_COST.size() - 1)
	return REROLL_COST[index]


func rerolls_used() -> int:
	return _rerolls


func total_spent() -> int:
	return _spent


## Draws a new distinct set, charging the escalating reroll cost. When the
## pool can produce a different set, the returned set is never identical to
## the one being replaced. A locked offer ignores rerolls.
func reroll() -> Array[Dictionary]:
	if _locked or _offer.is_empty() or _pool.is_empty():
		return current_offer()
	_spent += reroll_cost()
	_rerolls += 1
	var previous := _ids(_offer)
	_offer = _reroll_draw(previous, _offer.size())
	return current_offer()


## Locks the offer on the card at `index`. After this, reroll() and skip() do
## nothing and a second pick returns an empty dictionary.
func pick(index: int) -> Dictionary:
	if _locked or index < 0 or index >= _offer.size():
		return {}
	_locked = true
	_picked = _offer[index].duplicate(true)
	return _picked


## Locks the offer and grants SKIP_REWARD once. Returns the total granted.
func skip() -> int:
	if _locked:
		return _reward
	_locked = true
	_skipped = true
	_reward += SKIP_REWARD
	return _reward


func is_locked() -> bool:
	return _locked


func picked() -> Dictionary:
	return _picked.duplicate(true)


func skipped() -> bool:
	return _skipped


func reward() -> int:
	return _reward


func floor_rarity() -> String:
	return _floor


func to_dict() -> Dictionary:
	return {
		"pool": _copy_boons(_pool),
		"offer": _copy_boons(_offer),
		"floor": _floor,
		"rerolls": _rerolls,
		"spent": _spent,
		"locked": _locked,
		"picked": _picked.duplicate(true),
		"skipped": _skipped,
		"reward": _reward,
		"rng_seed": _rng.seed_value,
	}


## Rebuilds a chooser from to_dict(). Pass the live rng to keep its stream;
## otherwise a fresh SeededRng resumes from the saved seed.
static func from_dict(data: Dictionary, rng: SeededRng = null) -> BoonOffer:
	var restored_rng := rng
	if restored_rng == null:
		restored_rng = SeededRng.new(int(data.get("rng_seed", 0)))
	var empty_pool: Array[Dictionary] = []
	var chooser := BoonOffer.new(empty_pool, restored_rng)
	for entry in data.get("pool", []):
		if entry is Dictionary:
			chooser._pool.append((entry as Dictionary).duplicate(true))
	for entry in data.get("offer", []):
		if entry is Dictionary:
			chooser._offer.append((entry as Dictionary).duplicate(true))
	chooser._floor = String(data.get("floor", ""))
	chooser._rerolls = int(data.get("rerolls", 0))
	chooser._spent = int(data.get("spent", 0))
	chooser._locked = bool(data.get("locked", false))
	chooser._picked = {}
	var saved_picked: Variant = data.get("picked", {})
	if saved_picked is Dictionary:
		chooser._picked = (saved_picked as Dictionary).duplicate(true)
	chooser._skipped = bool(data.get("skipped", false))
	chooser._reward = int(data.get("reward", 0))
	return chooser


func _add_boon(boon: Dictionary) -> void:
	var id := boon_id(boon)
	if id == "":
		push_warning("BoonOffer pool entry without id skipped")
		return
	for existing in _pool:
		if boon_id(existing) == id:
			push_warning("BoonOffer duplicate pool id skipped: %s" % id)
			return
	_pool.append(boon.duplicate(true))


func _reroll_draw(previous: Array[String], count: int) -> Array[Dictionary]:
	var alternatives: Array[Dictionary] = []
	for boon in _pool:
		if not previous.has(boon_id(boon)):
			alternatives.append(boon)
	if alternatives.size() >= count and _can_meet_floor(alternatives):
		var fresh := _draw(alternatives, count)
		if not _same_ids(_ids(fresh), previous):
			return fresh
	var drawn := _draw(_pool, count)
	var tries := 0
	while tries < MAX_REROLL_TRIES and _same_ids(_ids(drawn), previous):
		drawn = _draw(_pool, count)
		tries += 1
	if _same_ids(_ids(drawn), previous):
		_force_different(drawn, previous)
	return drawn


func _draw(candidates: Array[Dictionary], count: int) -> Array[Dictionary]:
	var remaining: Array[Dictionary] = []
	for boon in candidates:
		remaining.append(boon)
	var out: Array[Dictionary] = []
	if count <= 0:
		return out
	if _floor != "" and _can_meet_floor(remaining):
		var floor_rank := rarity_rank(_floor)
		var floored: Array[Dictionary] = []
		for boon in remaining:
			if rarity_rank(boon_rarity(boon)) >= floor_rank:
				floored.append(boon)
		var forced_index := _weighted_index(floored)
		if forced_index >= 0:
			var forced: Dictionary = floored[forced_index]
			out.append(forced)
			var remove_index := _index_of(remaining, boon_id(forced))
			if remove_index >= 0:
				remaining.remove_at(remove_index)
	while out.size() < count and not remaining.is_empty():
		var next_index := _weighted_index(remaining)
		out.append(remaining[next_index])
		remaining.remove_at(next_index)
	return out


func _weighted_index(items: Array[Dictionary]) -> int:
	if items.is_empty():
		return -1
	var total := 0.0
	for boon in items:
		total += rarity_weight(boon_rarity(boon))
	if total <= 0.0:
		return _rng.randi_range(0, items.size() - 1)
	var roll := _rng.randf() * total
	for i in items.size():
		roll -= rarity_weight(boon_rarity(items[i]))
		if roll < 0.0:
			return i
	return items.size() - 1


func _can_meet_floor(candidates: Array[Dictionary]) -> bool:
	if _floor == "":
		return true
	var floor_rank := rarity_rank(_floor)
	for boon in candidates:
		if rarity_rank(boon_rarity(boon)) >= floor_rank:
			return true
	return false


## Deterministic last resort: swap one card for a boon that was not in the
## previous offer, keeping the rarity floor intact when possible.
func _force_different(out: Array[Dictionary], previous: Array[String]) -> void:
	var floor_rank := rarity_rank(_floor) if _floor != "" else -1
	var out_ids := _ids(out)
	for i in out.size():
		var still_floored := floor_rank < 0
		if not still_floored:
			for j in out.size():
				if j != i and rarity_rank(boon_rarity(out[j])) >= floor_rank:
					still_floored = true
		for boon in _pool:
			var id := boon_id(boon)
			if previous.has(id) or out_ids.has(id):
				continue
			if not still_floored and rarity_rank(boon_rarity(boon)) < floor_rank:
				continue
			out[i] = boon
			return


static func _index_of(items: Array[Dictionary], id: String) -> int:
	for i in items.size():
		if boon_id(items[i]) == id:
			return i
	return -1


static func _ids(offer: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for boon in offer:
		ids.append(boon_id(boon))
	ids.sort()
	return ids


static func _same_ids(a: Array[String], b: Array[String]) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != b[i]:
			return false
	return true


static func _copy_boons(boons: Array[Dictionary]) -> Array:
	var out: Array = []
	for boon in boons:
		out.append(boon.duplicate(true))
	return out
