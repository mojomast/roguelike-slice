class_name FusionLibrary
extends RefCounted
## Every EssenceDef and FusionRecipeDef, by id, plus recipe resolution.

const ESSENCE_DIR := "res://data/fusion/essences"
const RECIPE_DIR := "res://data/fusion/recipes"

static var _essences: Dictionary = {}
static var _recipes: Array[FusionRecipeDef] = []


static func _ensure() -> void:
	if not _essences.is_empty():
		return
	_essences = ResourceDirectory.index_by_id(ESSENCE_DIR)
	_recipes.clear()
	for res in ResourceDirectory.load_all(RECIPE_DIR):
		if res is FusionRecipeDef:
			_recipes.append(res as FusionRecipeDef)
	# Most specific first, then priority, then id, so resolution is stable.
	_recipes.sort_custom(func(a: FusionRecipeDef, b: FusionRecipeDef) -> bool:
		if a.requires.size() != b.requires.size():
			return a.requires.size() > b.requires.size()
		if a.priority != b.priority:
			return a.priority > b.priority
		return String(a.id) < String(b.id))


static func essence(id: StringName) -> EssenceDef:
	_ensure()
	return _essences.get(id)


static func essence_ids() -> Array:
	_ensure()
	return _essences.keys()


static func recipes() -> Array[FusionRecipeDef]:
	_ensure()
	return _recipes


static func recipe(id: StringName) -> FusionRecipeDef:
	for r in recipes():
		if r.id == id:
			return r
	return null


## The best recipe the essences satisfy, or null. Needs at least two
## essences: a lone gun is not a fusion. Most specific wins; among equally
## specific matches, one that uses the held gun's essence (essences[0]) beats
## one that doesn't, so the name always describes the gun in your hands.
static func resolve(essences: Array[StringName]) -> FusionRecipeDef:
	if essences.size() < 2:
		return null
	var best: FusionRecipeDef = null
	for r in recipes():
		if best != null and r.requires.size() < best.requires.size():
			break
		if not r.matches(essences):
			continue
		if best == null:
			best = r
		elif not best.requires.has(String(essences[0])) and r.requires.has(String(essences[0])):
			best = r
	return best
