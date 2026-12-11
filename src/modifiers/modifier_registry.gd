class_name ModifierRegistry
extends RefCounted
## Loads every ModifierDef in a folder and draws seeded upgrade offers.

const DEFAULT_DIR := "res://data/modifiers"

var _by_id: Dictionary = {}
var _order: Array[StringName] = []


static func load_dir(dir: String = DEFAULT_DIR) -> ModifierRegistry:
	var reg := ModifierRegistry.new()
	var files := Array(ResourceLoader.list_directory(dir))
	files.sort()
	for file: String in files:
		if not (file.ends_with(".tres") or file.ends_with(".res")):
			continue
		var res := load(dir.path_join(file))
		if res is ModifierDef:
			reg.add(res)
		else:
			push_warning("Not a ModifierDef: %s" % file)
	return reg


func add(def: ModifierDef) -> void:
	if def.id == &"":
		push_error("ModifierDef without id: %s" % def.resource_path)
		return
	if _by_id.has(def.id):
		push_error("Duplicate modifier id: %s" % def.id)
		return
	_by_id[def.id] = def
	_order.append(def.id)


func get_def(id: StringName) -> ModifierDef:
	return _by_id.get(id)


func has(id: StringName) -> bool:
	return _by_id.has(id)


func size() -> int:
	return _order.size()


func all() -> Array[ModifierDef]:
	var out: Array[ModifierDef] = []
	for id in _order:
		out.append(_by_id[id])
	return out


## Draws up to `count` distinct modifiers, weighted by rarity, skipping
## non-stackable modifiers the run already owns.
func roll_offer(rng: SeededRng, owned: Array, count: int = 3) -> Array[ModifierDef]:
	var pool: Array = []
	var weights: Array = []
	for def in all():
		if not def.stackable and owned.has(def.id):
			continue
		pool.append(def)
		weights.append(def.rarity_weight())
	var out: Array[ModifierDef] = []
	while out.size() < count and not pool.is_empty():
		var pick: ModifierDef = rng.weighted_pick(pool, weights)
		var idx := pool.find(pick)
		pool.remove_at(idx)
		weights.remove_at(idx)
		out.append(pick)
	return out
