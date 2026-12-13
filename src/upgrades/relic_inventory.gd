class_name RelicInventory
extends RefCounted
## RELIC-1: a slot-limited passive-item inventory, pure logic.
##
## Items are Dictionaries shaped {id, tags:Array[String], rarity}. This module
## owns no scene and never talks to UpgradeRegistry; a WIRE ticket connects it
## to a run later. Synergies are derived from tag counts, not stored, so the
## inventory stays a single source of truth.

## Default number of relic slots. The constructor may override it per run.
const DEFAULT_CAPACITY := 6

## Tier -> number of items sharing one tag needed to unlock that tier.
## Tiers unlock at 2, 4 and 6 items of the same tag.
const SYNERGY_TABLE := {
	1: 2,
	2: 4,
	3: 6,
}

var capacity: int = DEFAULT_CAPACITY
var _items: Array[Dictionary] = []


func _init(slot_capacity: int = DEFAULT_CAPACITY) -> void:
	capacity = maxi(0, slot_capacity)


## Adds a relic. Returns false when the inventory is full, the item is invalid,
## or its id is already owned.
func add(item: Dictionary) -> bool:
	var id := _item_id(item)
	if id == "" or has(id):
		return false
	if _items.size() >= capacity:
		return false
	_items.append(_normalize(item))
	return true


## Replaces the relic with `old_id` by `new_item`, keeping its slot. Returns
## false when `old_id` is absent, the new item is invalid, or its id collides
## with a different owned relic.
func swap(old_id: Variant, new_item: Dictionary) -> bool:
	var idx := _index_of(old_id)
	if idx < 0:
		return false
	var new_id := _item_id(new_item)
	if new_id == "":
		return false
	var existing := _index_of(new_id)
	if existing >= 0 and existing != idx:
		return false
	_items[idx] = _normalize(new_item)
	return true


func remove(id: Variant) -> bool:
	var idx := _index_of(id)
	if idx < 0:
		return false
	_items.remove_at(idx)
	return true


func has(id: Variant) -> bool:
	return _index_of(id) >= 0


func size() -> int:
	return _items.size()


func is_full() -> bool:
	return _items.size() >= capacity


## A copy of the owned relics in slot order, safe for callers to mutate.
func items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item in _items:
		out.append(item.duplicate(true))
	return out


## Number of owned relics carrying each tag. A repeated tag on one relic counts
## once.
func tag_counts() -> Dictionary:
	var counts: Dictionary = {}
	for item in _items:
		for tag in _unique_tags(item):
			counts[tag] = int(counts.get(tag, 0)) + 1
	return counts


## One entry per unlocked synergy tier: {id, tag, count, tier}. Sorted by tag,
## then tier, so the result is deterministic.
func active_synergies() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var counts := tag_counts()
	var tags := counts.keys()
	tags.sort()
	for tag in tags:
		var count := int(counts[tag])
		for tier in SYNERGY_TABLE.keys():
			if count >= int(SYNERGY_TABLE[tier]):
				out.append({
					"id": "%s_synergy_%d" % [tag, tier],
					"tag": tag,
					"count": count,
					"tier": int(tier),
				})
	return out


func to_dict() -> Dictionary:
	var saved: Array = []
	for item in _items:
		saved.append(item.duplicate(true))
	return {"capacity": capacity, "items": saved}


## Restores state from to_dict(). Invalid or duplicate entries are skipped.
func from_dict(data: Dictionary) -> void:
	_items.clear()
	capacity = maxi(0, int(data.get("capacity", DEFAULT_CAPACITY)))
	var saved: Array = data.get("items", [])
	for entry in saved:
		if typeof(entry) == TYPE_DICTIONARY:
			add(entry as Dictionary)


func _item_id(item: Dictionary) -> String:
	return String(item.get("id", ""))


func _index_of(id: Variant) -> int:
	var wanted := String(id)
	for i in _items.size():
		if String(_items[i]["id"]) == wanted:
			return i
	return -1


func _normalize(item: Dictionary) -> Dictionary:
	var out: Dictionary = {"id": _item_id(item), "tags": _unique_tags(item)}
	if item.has("rarity"):
		out["rarity"] = item["rarity"]
	return out


func _unique_tags(item: Dictionary) -> Array[String]:
	var tags: Array[String] = []
	var source: Array = item.get("tags", [])
	for raw in source:
		var tag := String(raw)
		if tag != "" and not tags.has(tag):
			tags.append(tag)
	return tags
