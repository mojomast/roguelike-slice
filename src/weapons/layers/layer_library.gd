class_name LayerLibrary
extends RefCounted
## Loads every weave resource. Ids are unique inside a folder, not across
## folders, so an essence and a pattern may share a name.

const PATTERN_DIR := "res://data/layers/patterns"
const BEHAVIOR_DIR := "res://data/layers/behaviors"
const ELEMENT_DIR := "res://data/layers/elements"
const TRIGGER_DIR := "res://data/layers/triggers"
const REACTION_DIR := "res://data/layers/reactions"
const COMBO_DIR := "res://data/layers/combos"
const BIND_DIR := "res://data/layers/binds"
const ESSENCE_DIR := "res://data/layers/essence_binds"
const MOD_DIR := "res://data/layers/mods"

static var _layers: Dictionary = {}
static var _reactions: Dictionary = {}
static var _reaction_list: Array[ReactionDef] = []
static var _combos: Array[WeaveComboDef] = []
static var _binds: Dictionary = {}
static var _essences: Dictionary = {}
static var _mods: Dictionary = {}
static var _mods_by_upgrade: Dictionary = {}


static func _ensure() -> void:
	if not _layers.is_empty():
		return
	_layers = {}
	for dir: String in [PATTERN_DIR, BEHAVIOR_DIR, ELEMENT_DIR, TRIGGER_DIR]:
		var indexed: Dictionary = ResourceDirectory.index_by_id(dir)
		for key: Variant in indexed.keys():
			_layers[StringName(key)] = indexed[key]
	_reactions.clear()
	_reaction_list.clear()
	for res in ResourceDirectory.load_all(REACTION_DIR):
		if res is ReactionDef:
			var reaction := res as ReactionDef
			_reactions[_pair_key(reaction.a, reaction.b)] = reaction
			_reaction_list.append(reaction)
	_combos.clear()
	for res in ResourceDirectory.load_all(COMBO_DIR):
		if res is WeaveComboDef:
			_combos.append(res as WeaveComboDef)
	_combos.sort_custom(func(a: WeaveComboDef, b: WeaveComboDef) -> bool:
		if a.requires.size() != b.requires.size():
			return a.requires.size() > b.requires.size()
		if a.priority != b.priority:
			return a.priority > b.priority
		return String(a.id) < String(b.id))
	_binds = ResourceDirectory.index_by_id(BIND_DIR)
	_essences = ResourceDirectory.index_by_id(ESSENCE_DIR)
	_mods = ResourceDirectory.index_by_id(MOD_DIR)
	_mods_by_upgrade.clear()
	for key: Variant in _mods.keys():
		var mod: LayerModDef = _mods[key]
		if mod.upgrade_id != &"":
			_mods_by_upgrade[mod.upgrade_id] = mod


static func layer(id: StringName) -> LayerDef:
	_ensure()
	return _layers.get(id) as LayerDef


static func layer_ids() -> Array:
	_ensure()
	return _layers.keys()


static func ids_of_kind(kind: LayerDef.Kind) -> Array[StringName]:
	_ensure()
	var out: Array[StringName] = []
	var keys: Array = _layers.keys()
	keys.sort()
	for key: Variant in keys:
		var def: LayerDef = _layers[key]
		if def.kind == kind:
			out.append(def.id)
	return out


static func reaction_for(a: StringName, b: StringName) -> ReactionDef:
	_ensure()
	return _reactions.get(_pair_key(a, b)) as ReactionDef


static func reactions() -> Array[ReactionDef]:
	_ensure()
	return _reaction_list


static func combos() -> Array[WeaveComboDef]:
	_ensure()
	return _combos


static func combo(id: StringName) -> WeaveComboDef:
	for entry in combos():
		if entry.id == id:
			return entry
	return null


static func resolve_combo(have: Array[StringName]) -> WeaveComboDef:
	var best: WeaveComboDef = null
	for entry in combos():
		if best != null and entry.requires.size() < best.requires.size():
			break
		if _has_all(have, entry.requires):
			best = entry
			break
	return best


static func weapon_bind(weapon_id: StringName) -> LayerBindDef:
	_ensure()
	return _binds.get(weapon_id) as LayerBindDef


static func essence_bind(essence_id: StringName) -> LayerBindDef:
	_ensure()
	return _essences.get(essence_id) as LayerBindDef


static func mod(id: StringName) -> LayerModDef:
	_ensure()
	return _mods.get(id) as LayerModDef


static func mods() -> Array:
	_ensure()
	return _mods.values()


static func mod_for_upgrade(upgrade_id: StringName) -> LayerModDef:
	_ensure()
	return _mods_by_upgrade.get(upgrade_id) as LayerModDef


## Tutorial-facing sentence for a layer, reaction, combo or mod id.
static func describe(id: StringName) -> String:
	var def := layer(id)
	if def != null:
		return def.blurb
	var reaction := reaction_for_id(id)
	if reaction != null:
		return reaction.blurb
	var named := combo(id)
	if named != null:
		return named.tagline
	var slotted := mod(id)
	if slotted != null:
		return slotted.blurb
	return ""


static func reaction_for_id(id: StringName) -> ReactionDef:
	for entry in reactions():
		if entry.id == id:
			return entry
	return null


## Layers a weapon contributes. A bind file wins; otherwise the kind supplies
## a pattern so a gun with no bind still merges.
static func layers_for_weapon(weapon_id: StringName) -> LayerBindDef:
	var bound := weapon_bind(weapon_id)
	if bound != null:
		return bound
	var weapon := WeaponLibrary.get_weapon(weapon_id)
	var fallback := LayerBindDef.new()
	fallback.id = weapon_id
	if weapon == null:
		return fallback
	match weapon.kind:
		WeaponDef.Kind.BEAM, WeaponDef.Kind.RAIL:
			fallback.pattern = &"beam"
		WeaponDef.Kind.CHAIN:
			fallback.pattern = &"burst"
			fallback.behaviors = PackedStringArray(["chain"])
		WeaponDef.Kind.MISSILE:
			fallback.pattern = &"spread"
			fallback.behaviors = PackedStringArray(["homing"])
			fallback.triggers = PackedStringArray(["explode"])
		WeaponDef.Kind.RIPPLE:
			fallback.pattern = &"wave"
		_:
			fallback.pattern = &"spread"
	if weapon.kind == WeaponDef.Kind.RAIL:
		fallback.behaviors = PackedStringArray(["pierce"])
	return fallback


static func _pair_key(a: StringName, b: StringName) -> String:
	if String(a) < String(b):
		return "%s|%s" % [a, b]
	return "%s|%s" % [b, a]


static func _has_all(have: Array[StringName], need: PackedStringArray) -> bool:
	for entry in need:
		if not have.has(StringName(entry)):
			return false
	return not need.is_empty()
