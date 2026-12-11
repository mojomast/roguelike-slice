class_name ModifierDef
extends Resource
## One upgrade/modifier. Lives as a .tres file in res://data/modifiers/.
## Adding a modifier = adding one .tres file; no code change if it only uses
## existing rule keys (see RuleSet.DEFAULTS).

enum Rarity { COMMON, UNCOMMON, RARE }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var rarity: Rarity = Rarity.COMMON
@export var color: Color = Color(0.4, 1.0, 0.7)
## Short text drawn on the card and HUD chip (1-3 characters).
@export var glyph: String = "?"
## Whether the same modifier can be picked more than once in a run.
@export var stackable: bool = false
## Rule key -> value. Keys must exist in RuleSet.DEFAULTS. Numbers add
## (or multiply for RuleSet.MULTIPLY_KEYS); booleans OR together.
@export var effects: Dictionary = {}


func rarity_weight() -> float:
	match rarity:
		Rarity.COMMON:
			return 6.0
		Rarity.UNCOMMON:
			return 3.0
		_:
			return 1.0


func rarity_name() -> String:
	return Rarity.keys()[rarity].capitalize()
