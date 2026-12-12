class_name ModifierDef
extends Resource
## One optional sector modifier shown on a route card. Lives as a .tres file in
## res://data/modifiers/. Effects use existing RuleSet keys and follow the same
## add/multiply semantics as UpgradeDef.effects, so a modifier is just a
## temporary upgrade patch for one sector.

const DIR := "res://data/modifiers"
const META_KEY := &"sector_modifier"
## Route columns are 0-based, so column 1 is sector 2: the first sector that can
## carry a modifier. Sector 1 must stay untouched.
const FIRST_MODIFIER_COLUMN := 1
const ASSIGN_CHANCE := 0.5

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var color: Color = Color(0.45, 0.85, 1.0)
## Rule key -> value. Keys must exist in RuleSet.DEFAULTS. Numbers add (or
## multiply for RuleSet.MULTIPLY_KEYS), booleans OR, strings replace.
@export var effects: Dictionary = {}


## Every ModifierDef shipped under data/modifiers, in stable file order.
static func load_all() -> Array[ModifierDef]:
	var out: Array[ModifierDef] = []
	for res in ResourceDirectory.load_all(DIR):
		if res is ModifierDef:
			out.append(res as ModifierDef)
	return out


## Seeded assignment for a whole sector map. Uses a child RNG of the run seed so
## the existing map/draft streams are not consumed and stay byte-identical.
## Returns route id -> ModifierDef and stamps the same value on each node's meta
## so the map UI can read it without RunState knowing about modifiers.
static func assign_to_map(columns: Array, run_seed: int) -> Dictionary:
	var assigned := {}
	var defs := load_all()
	if defs.is_empty():
		return assigned
	var rng := SeededRng.new(SeededRng.derive(run_seed, "sector_modifiers"))
	for col_any in columns:
		var col: Array = col_any
		for node_any in col:
			var node: RunState.RouteNode = node_any
			if node.column < FIRST_MODIFIER_COLUMN:
				continue
			if not rng.chance(ASSIGN_CHANCE):
				continue
			var def: ModifierDef = rng.pick(defs) as ModifierDef
			if def == null:
				continue
			node.set_meta(META_KEY, def)
			assigned[node.id] = def
	return assigned


## Typed lookup for a route node's optional modifier.
static func of_route(node: RunState.RouteNode) -> ModifierDef:
	if node == null or not node.has_meta(META_KEY):
		return null
	var value: Variant = node.get_meta(META_KEY)
	return value as ModifierDef
