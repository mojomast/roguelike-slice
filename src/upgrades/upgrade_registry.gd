class_name UpgradeRegistry
extends RefCounted
## Loads every UpgradeDef in a folder and draws seeded draft offers.

const DEFAULT_DIR := "res://data/upgrades"

var _by_id: Dictionary = {}
var _order: Array[StringName] = []
var _banished: Dictionary = {}
var _last_offer: Array[StringName] = []


static func load_dir(dir: String = DEFAULT_DIR) -> UpgradeRegistry:
	var reg := UpgradeRegistry.new()
	for res in ResourceDirectory.load_all(dir):
		if res is UpgradeDef:
			reg.add(res)
		else:
			push_warning("Not an UpgradeDef: %s" % res.resource_path)
	return reg


func add(def: UpgradeDef) -> void:
	if def.id == &"":
		push_error("UpgradeDef without id: %s" % def.resource_path)
		return
	if _by_id.has(def.id):
		push_error("Duplicate upgrade id: %s" % def.id)
		return
	_by_id[def.id] = def
	_order.append(def.id)


func get_def(id: StringName) -> UpgradeDef:
	return _by_id.get(id)


func size() -> int:
	return _order.size()


func all() -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	for id in _order:
		out.append(_by_id[id])
	return out


## Banish a card for the rest of this run. A banished card is never drawn again.
func banish(id: StringName) -> void:
	_banished[id] = true


func is_banished(id: StringName) -> bool:
	return _banished.has(id)


func clear_banished() -> void:
	_banished.clear()


## Up to `count` distinct upgrades, weighted by rarity, skipping non-stackable
## upgrades the run already owns and cards banished this run. With `require_tag`,
## the first card is guaranteed to carry that tag (if any eligible card does).
func roll_offer(rng: SeededRng, owned: Array, count: int = 3, require_tag: String = "",
		include_archetypes: bool = true) -> Array[UpgradeDef]:
	var out := _draw(rng, owned, count, require_tag, [], include_archetypes)
	_remember(out)
	return out


## Draws a fresh offer from `rng`, preferring cards that were not in the last
## offer (or in `exclude`, as ids or UpgradeDefs) when there are alternatives.
func reroll_offer(rng: SeededRng, owned: Array, count: int = 3, require_tag: String = "",
		exclude: Array = [], include_archetypes: bool = true) -> Array[UpgradeDef]:
	var current: Array = exclude
	if current.is_empty():
		current = _last_offer.duplicate()
	var out := _draw(rng, owned, count, require_tag, current, include_archetypes)
	if out.size() < count and not current.is_empty():
		var broad := _draw(rng, owned, count, require_tag, [], include_archetypes)
		if broad.size() > out.size():
			out = broad
	_remember(out)
	return out


func _remember(offer: Array[UpgradeDef]) -> void:
	_last_offer.clear()
	for def in offer:
		_last_offer.append(def.id)


func _draw(rng: SeededRng, owned: Array, count: int, require_tag: String,
		exclude: Array, include_archetypes: bool = true) -> Array[UpgradeDef]:
	var pool: Array = []
	var weights: Array = []
	for def in all():
		if not include_archetypes and (def.archetype_id != &"" or def.modifier_id != &""):
			continue
		# Context-free draws cannot know a build's evolution prerequisites.
		if def.evolution_id != &"":
			continue
		if def.archetype_id != &"" and not ArchetypeAdmission.permits(def.archetype_id):
			continue
		if is_banished(def.id):
			continue
		if not def.stackable and owned.has(def.id):
			continue
		if exclude.has(def.id) or exclude.has(def):
			continue
		pool.append(def)
		weights.append(def.rarity_weight())
	var out: Array[UpgradeDef] = []
	if require_tag != "":
		var tagged: Array = []
		var tagged_w: Array = []
		for k in pool.size():
			if require_tag in pool[k].tags:
				tagged.append(pool[k])
				tagged_w.append(weights[k])
		if not tagged.is_empty():
			var first: UpgradeDef = rng.weighted_pick(tagged, tagged_w)
			var idx := pool.find(first)
			pool.remove_at(idx)
			weights.remove_at(idx)
			out.append(first)
	while out.size() < count and not pool.is_empty():
		var pick: UpgradeDef = rng.weighted_pick(pool, weights)
		var idx := pool.find(pick)
		pool.remove_at(idx)
		weights.remove_at(idx)
		out.append(pick)
	return out
