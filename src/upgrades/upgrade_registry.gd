class_name UpgradeRegistry
extends RefCounted
## Loads every UpgradeDef in a folder and draws seeded draft offers.

const DEFAULT_DIR := "res://data/upgrades"

var _by_id: Dictionary = {}
var _order: Array[StringName] = []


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


## Up to `count` distinct upgrades, weighted by rarity, skipping non-stackable
## upgrades the run already owns. With `require_tag`, the first card is
## guaranteed to carry that tag (if any eligible card does).
func roll_offer(rng: SeededRng, owned: Array, count: int = 3, require_tag: String = "") -> Array[UpgradeDef]:
	var pool: Array = []
	var weights: Array = []
	for def in all():
		if not def.stackable and owned.has(def.id):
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
