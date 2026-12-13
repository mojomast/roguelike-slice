class_name LootRoller
extends RefCounted
## Weighted loot selection with a pity guarantee. Entries are plain
## dictionaries shaped {id: String, weight: float, rarity: String}; this is
## deliberately separate from DropTable, which owns per-enemy drop chances.
##
## A roll that misses every rarity in `pity_rarities` counts as a miss. After
## `pity_threshold` consecutive misses the next roll is forced to the heaviest
## entry of a pity rarity, then the counter resets. `weight_scale` lets a
## caller bias one rarity without rewriting the table. Entries whose effective
## weight is <= 0 are never picked, including by the pity guarantee.

## Consecutive misses allowed before the guarantee fires.
const PITY_THRESHOLD := 20

## Rarities that satisfy the pity guarantee. Rarity names are the caller's
## strings, so content stays data-driven.
const PITY_RARITIES := ["rare"]

## Candidates. Each entry: {"id": String, "weight": float, "rarity": String}.
var entries: Array = []
## Deterministic source of rolls. Never the global RNG.
var rng: RandomNumberGenerator
## Per-instance thresholds so tests and callers can tune the guarantee.
var pity_threshold: int = PITY_THRESHOLD
var pity_rarities: Array = PITY_RARITIES.duplicate()

var _misses := 0
var _scales: Dictionary = {}


func _init(p_entries: Array, p_rng: RandomNumberGenerator) -> void:
	entries = p_entries.duplicate()
	rng = p_rng


## Sets the weight multiplier for `rarity` (1.0 is neutral). A multiplier of
## 0 or less makes every entry of that rarity unpickable.
func weight_scale(rarity: String, mult: float) -> void:
	_scales[rarity] = maxf(0.0, mult)


## Returns the chosen entry id, or "" for an empty table or one whose entries
## all have an effective weight of 0.
func roll() -> String:
	if entries.is_empty():
		return ""
	if _misses >= pity_threshold:
		var forced := _heaviest_pity_id()
		if forced != "":
			_misses = 0
			return forced
	var total := 0.0
	for entry in entries:
		total += _effective_weight(entry)
	if total <= 0.0:
		return ""
	var pick := rng.randf() * total
	var chosen: Dictionary = {}
	var acc := 0.0
	for entry in entries:
		var w := _effective_weight(entry)
		if w <= 0.0:
			continue
		chosen = entry
		acc += w
		if pick < acc:
			break
	if chosen.is_empty():
		return ""
	return _record(chosen)


## Rolls `n` times (negative n rolls nothing) and returns the ids in order.
func roll_many(n: int) -> Array[String]:
	var out: Array[String] = []
	for i in maxi(n, 0):
		out.append(roll())
	return out


func _effective_weight(entry: Dictionary) -> float:
	var base := float(entry.get("weight", 0.0))
	if base <= 0.0:
		return 0.0
	var rarity := str(entry.get("rarity", ""))
	var scale := 1.0
	if _scales.has(rarity):
		scale = float(_scales[rarity])
	return maxf(0.0, base * scale)


## The heaviest positive-weight entry among the pity rarities, or "" when the
## table has none. Ties keep the earliest entry so the result is stable.
func _heaviest_pity_id() -> String:
	var best_id := ""
	var best_weight := 0.0
	for entry in entries:
		if not (str(entry.get("rarity", "")) in pity_rarities):
			continue
		var w := _effective_weight(entry)
		if w <= 0.0:
			continue
		if best_id == "" or w > best_weight:
			best_id = str(entry.get("id", ""))
			best_weight = w
	return best_id


func _record(entry: Dictionary) -> String:
	if str(entry.get("rarity", "")) in pity_rarities:
		_misses = 0
	else:
		_misses += 1
	return str(entry.get("id", ""))
