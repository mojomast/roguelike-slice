class_name WeaponAcquisition
extends RefCounted
## Pure seeded weapon-acquisition policy. It never accepts or mutates a RunState,
## WeaponBuild, WeaponRack, registry or caller RNG: callers pass plain context
## data, and previews use private SeededRng streams derived from the run seed.
##
## Context keys (all optional; arrays accept weapon ids and/or existing
## UpgradeDef card ids, because an equipped card may rewire a weapon slot):
## - slot: int, 0 = A, 1 = B (default 0)
## - owned: ids already on the chosen slot (excluded)
## - other_owned: ids on the parked slot (deprioritized, not banned)
## - banished: ids banished for this run
## - exclude: ids to skip for this draw (for example the previous offer)
## - category: &"primary" or &"secondary" explicit recurring category; when
##   absent the category rotates deterministically from seed/sector/slot and
##   falls back to the other category only if the chosen one has no eligibility.

const OPENING_COUNT := 3
const SALT_OPENING := "weapon_acquisition:opening"
const SALT_RECURRING := "weapon_acquisition:offer"


class Filters extends RefCounted:
	var slot := 0
	var owned: Array[StringName] = []
	var other_owned: Array[StringName] = []
	var banished: Array[StringName] = []
	var exclude: Array[StringName] = []
	var category: StringName = &""


## Up to three distinct primary choices for a fresh campaign, never the stock
## `shot` gun (keeping the standard gun is the panel's explicit keep action).
## Same catalog/seed/context always returns the same entries.
static func opening_offer(catalog: WeaponOfferCatalog, run_seed: int,
		context: Dictionary = {}) -> Array[WeaponOfferCatalog.Entry]:
	var out: Array[WeaponOfferCatalog.Entry] = []
	if catalog == null:
		return out
	var filters := _filters(context)
	var fresh: Array[WeaponOfferCatalog.Entry] = []
	var parked: Array[WeaponOfferCatalog.Entry] = []
	for entry: WeaponOfferCatalog.Entry in catalog.primary_entries():
		if entry.weapon_id == WeaponOfferCatalog.DEFAULT_PRIMARY_ID:
			continue
		if _is_blocked(entry, filters):
			continue
		if _matches(entry, filters.other_owned):
			parked.append(entry)
		else:
			fresh.append(entry)
	var rng := SeededRng.new(SeededRng.derive(run_seed, SALT_OPENING))
	var ordered: Array[WeaponOfferCatalog.Entry] = []
	ordered.append_array(_shuffled(fresh, rng))
	ordered.append_array(_shuffled(parked, rng))
	var count := mini(OPENING_COUNT, ordered.size())
	for i in count:
		out.append(ordered[i])
	return out


## One eligible acquisition for a later sector draft, or null when none remain.
## Same inputs always return the same entry; no caller or global RNG is used.
static func recurring_offer(catalog: WeaponOfferCatalog, run_seed: int, sector: int,
		context: Dictionary = {}) -> WeaponOfferCatalog.Entry:
	if catalog == null:
		return null
	var filters := _filters(context)
	var category := filters.category
	if category == &"":
		category = _rotating_category(run_seed, sector, filters.slot)
	var picked := _pick_category(catalog, run_seed, sector, filters.slot, category, filters)
	if picked != null:
		return picked
	if filters.category != &"":
		return null
	var other := _other_category(category)
	return _pick_category(catalog, run_seed, sector, filters.slot, other, filters)


## True when `weapon_id` names a live catalog entry that is not banished,
## excluded, already owned by the chosen slot, or outside an explicit category.
## Unknown ids are always false.
static func is_eligible(catalog: WeaponOfferCatalog, weapon_id: StringName,
		context: Dictionary = {}) -> bool:
	if catalog == null:
		return false
	var entry := catalog.get_entry(weapon_id)
	if entry == null:
		return false
	var filters := _filters(context)
	if filters.category != &"" and entry.category != filters.category:
		return false
	return not _is_blocked(entry, filters)


static func _pick_category(catalog: WeaponOfferCatalog, run_seed: int, sector: int,
		slot: int, category: StringName, filters: Filters) -> WeaponOfferCatalog.Entry:
	var fresh: Array[WeaponOfferCatalog.Entry] = []
	var parked: Array[WeaponOfferCatalog.Entry] = []
	for entry: WeaponOfferCatalog.Entry in catalog.by_category(category):
		if _is_blocked(entry, filters):
			continue
		if _matches(entry, filters.other_owned):
			parked.append(entry)
		else:
			fresh.append(entry)
	var pool: Array[WeaponOfferCatalog.Entry] = fresh if not fresh.is_empty() else parked
	if pool.is_empty():
		return null
	var salt := "%s:%d:%d:%s" % [SALT_RECURRING, sector, slot, String(category)]
	var rng := SeededRng.new(SeededRng.derive(run_seed, salt))
	var index := rng.randi_range(0, pool.size() - 1)
	return pool[index]


static func _rotating_category(run_seed: int, sector: int, slot: int) -> StringName:
	if posmod(run_seed + sector + slot, 2) == 0:
		return WeaponOfferCatalog.CATEGORY_PRIMARY
	return WeaponOfferCatalog.CATEGORY_SECONDARY


static func _other_category(category: StringName) -> StringName:
	if category == WeaponOfferCatalog.CATEGORY_PRIMARY:
		return WeaponOfferCatalog.CATEGORY_SECONDARY
	return WeaponOfferCatalog.CATEGORY_PRIMARY


static func _filters(context: Dictionary) -> Filters:
	var filters := Filters.new()
	var slot_raw: Variant = context.get("slot", 0)
	if typeof(slot_raw) == TYPE_INT or typeof(slot_raw) == TYPE_FLOAT:
		filters.slot = clampi(int(slot_raw), 0, WeaponRack.COUNT - 1)
	filters.owned = _ids_from(context, "owned")
	filters.other_owned = _ids_from(context, "other_owned")
	filters.banished = _ids_from(context, "banished")
	filters.exclude = _ids_from(context, "exclude")
	var category_raw: Variant = context.get("category", &"")
	if typeof(category_raw) == TYPE_STRING or typeof(category_raw) == TYPE_STRING_NAME:
		var text := String(category_raw)
		if text == "primary":
			filters.category = WeaponOfferCatalog.CATEGORY_PRIMARY
		elif text == "secondary":
			filters.category = WeaponOfferCatalog.CATEGORY_SECONDARY
	return filters


static func _ids_from(context: Dictionary, key: String) -> Array[StringName]:
	var out: Array[StringName] = []
	if not context.has(key):
		return out
	var raw: Variant = context.get(key, [])
	if typeof(raw) == TYPE_ARRAY:
		var rows: Array = raw
		for row: Variant in rows:
			var id := _as_id(row)
			if id != &"":
				out.append(id)
	elif typeof(raw) == TYPE_PACKED_STRING_ARRAY:
		var packed: PackedStringArray = raw
		for text: String in packed:
			var id := StringName(text)
			if id != &"":
				out.append(id)
	elif typeof(raw) == TYPE_STRING or typeof(raw) == TYPE_STRING_NAME:
		var single := _as_id(raw)
		if single != &"":
			out.append(single)
	return out


static func _as_id(value: Variant) -> StringName:
	if typeof(value) == TYPE_STRING or typeof(value) == TYPE_STRING_NAME:
		return StringName(String(value))
	return &""


static func _matches(entry: WeaponOfferCatalog.Entry, ids: Array[StringName]) -> bool:
	if ids.is_empty() or entry == null:
		return false
	if ids.has(entry.weapon_id):
		return true
	return entry.source_card_id != &"" and ids.has(entry.source_card_id)


static func _is_blocked(entry: WeaponOfferCatalog.Entry, filters: Filters) -> bool:
	if entry == null:
		return true
	if _matches(entry, filters.banished):
		return true
	if _matches(entry, filters.exclude):
		return true
	return _matches(entry, filters.owned)


static func _shuffled(entries: Array[WeaponOfferCatalog.Entry],
		rng: SeededRng) -> Array[WeaponOfferCatalog.Entry]:
	var out: Array[WeaponOfferCatalog.Entry] = []
	for entry: WeaponOfferCatalog.Entry in entries:
		out.append(entry)
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: WeaponOfferCatalog.Entry = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out
