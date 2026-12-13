class_name Bestiary
extends RefCounted
## Enemy discovery logs, kept separate from Profile so a run's bestiary can be
## built and tested without meta progress. It is pure logic: no Node tree, no
## clock, no global RNG.
##
## A first sighting records the sector it happened in and a monotonic order
## (the position in which it was first seen). Kills are counted per enemy and
## never reorder entries. Persists to `user://bestiary.cfg` as a ConfigFile, but
## every save/load takes an injectable path so tests never touch the player's
## file. Reads never crash on malformed data: garbage leaves an empty log.

const PATH := "user://bestiary.cfg"
const SECTION := "bestiary"
const STATE_KEY := "state"
const VERSION := 1
## Sector recorded when an enemy is first registered by a kill rather than a
## sighting, so no kill is ever lost.
const UNKNOWN_SECTOR := -1

var _entries: Dictionary = {}
var _order := 0


## Records a first sighting. Returns true only the first time this enemy is
## seen; a later sighting keeps the original sector and order.
func seen(enemy_id: StringName, sector: int) -> bool:
	var id := String(enemy_id)
	if id == "":
		return false
	if _entries.has(id):
		return false
	_entries[id] = {"sector": sector, "order": _order, "kills": 0}
	_order += 1
	return true


## Adds one kill to `enemy_id` and returns the new count. An unseen enemy is
## registered first (with UNKNOWN_SECTOR) so kills are never dropped.
func killed(enemy_id: StringName) -> int:
	var id := String(enemy_id)
	if id == "":
		return 0
	if not _entries.has(id):
		seen(enemy_id, UNKNOWN_SECTOR)
	var e: Dictionary = _entries[id]
	var kills: int = int(e.get("kills", 0)) + 1
	e["kills"] = kills
	_entries[id] = e
	return kills


## One entry as {id, sector, order, kills}, or an empty dictionary when the
## enemy has never been seen. Always a copy, so callers cannot mutate the log.
func entry(id: StringName) -> Dictionary:
	var key := String(id)
	if not _entries.has(key):
		return {}
	var e: Dictionary = _entries[key]
	var out := {
		"id": key,
		"sector": int(e.get("sector", UNKNOWN_SECTOR)),
		"order": int(e.get("order", 0)),
		"kills": int(e.get("kills", 0)),
	}
	return out


## Every entry, oldest first sighting first.
func entries() -> Array:
	var out: Array = []
	for id: String in _entries:
		out.append(entry(StringName(id)))
	out.sort_custom(Bestiary._compare_first_seen)
	return out


func discovered_count() -> int:
	return _entries.size()


## Discovered / total_known, clamped to 0..1. A missing or non-positive total
## is treated as "nothing to complete".
func completion(total_known: int) -> float:
	if total_known <= 0:
		return 0.0
	return clampf(float(discovered_count()) / float(total_known), 0.0, 1.0)


## Entries first seen at or after `marker`. The natural marker is the value of
## discovered_count() before new sightings: newly_seen_since(marker).
func newly_seen_since(marker: int) -> Array:
	var out: Array = []
	var floor := maxi(marker, 0)
	for row: Dictionary in entries():
		if int(row.get("order", 0)) >= floor:
			out.append(row)
	return out


func to_dict() -> Dictionary:
	var raw: Dictionary = {}
	for id: String in _entries:
		var e: Dictionary = _entries[id]
		raw[id] = {
			"sector": int(e.get("sector", UNKNOWN_SECTOR)),
			"order": int(e.get("order", 0)),
			"kills": int(e.get("kills", 0)),
		}
	return {"version": VERSION, "order": _order, "entries": raw}


## Replaces the log with `data`. Any shape that is not the expected dictionary
## is ignored and leaves an empty log; individual malformed rows are skipped.
func from_dict(data: Variant) -> void:
	_reset()
	if not data is Dictionary:
		return
	var d: Dictionary = data
	var raw: Variant = d.get("entries", {})
	if not raw is Dictionary:
		return
	var raws: Dictionary = raw
	var staged: Array = []
	for key: Variant in raws:
		var id := String(key)
		if id == "":
			continue
		var info: Variant = raws[key]
		if not info is Dictionary:
			continue
		var info_d: Dictionary = info
		var sector := _as_int(info_d.get("sector", UNKNOWN_SECTOR), UNKNOWN_SECTOR)
		var order := _as_int(info_d.get("order", staged.size()), staged.size())
		var kills := maxi(0, _as_int(info_d.get("kills", 0), 0))
		staged.append({"id": id, "sector": sector, "order": order, "kills": kills})
	staged.sort_custom(Bestiary._compare_first_seen)
	# Reassign dense orders so a hand-edited save cannot leave the watermark
	# with gaps that newly_seen_since() would misread.
	for i in staged.size():
		var row: Dictionary = staged[i]
		var id := String(row.get("id", ""))
		if id == "":
			continue
		_entries[id] = {
			"sector": int(row.get("sector", UNKNOWN_SECTOR)),
			"order": i,
			"kills": int(row.get("kills", 0)),
		}
	_order = _entries.size()


## Saves to `p_path` (default user://bestiary.cfg).
func save(p_path: String = PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, STATE_KEY, to_dict())
	return cfg.save(p_path)


## Loads from `p_path` (default user://bestiary.cfg). A missing or unreadable
## file leaves an empty log and returns the error.
func load(p_path: String = PATH) -> Error:
	_reset()
	var cfg := ConfigFile.new()
	var err := cfg.load(p_path)
	if err != OK:
		return err
	from_dict(cfg.get_value(SECTION, STATE_KEY, {}))
	return OK


func _reset() -> void:
	_entries = {}
	_order = 0


static func _compare_first_seen(a: Dictionary, b: Dictionary) -> bool:
	var ao := int(a.get("order", 0))
	var bo := int(b.get("order", 0))
	if ao == bo:
		return String(a.get("id", "")) < String(b.get("id", ""))
	return ao < bo


static func _as_int(value: Variant, fallback: int) -> int:
	if value is int:
		return int(value)
	if value is float:
		var f := float(value)
		if is_nan(f) or is_inf(f):
			return fallback
		return int(f)
	if value is bool:
		return 1 if bool(value) else 0
	if value is String or value is StringName:
		var s := String(value).strip_edges()
		if s.is_valid_int():
			return s.to_int()
	return fallback
