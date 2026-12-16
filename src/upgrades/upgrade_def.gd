class_name UpgradeDef
extends Resource
## One draftable rule-bender. Lives as a .tres file in res://data/upgrades/.
## Adding an upgrade = adding one .tres file, as long as it only uses existing
## rule keys (see RuleSet.DEFAULTS).

enum Rarity { COMMON, UNCOMMON, RARE }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var rarity: Rarity = Rarity.COMMON
@export var color: Color = Color(0.4, 1.0, 0.7)
## Short text drawn on the card and HUD chip (1-3 characters).
@export var glyph: String = "?"
@export var stackable: bool = false
## Free-form tags; "weapon" marks cards that rewire a power-bar weapon.
@export var tags: PackedStringArray = PackedStringArray()
## Rule key -> value. Keys must exist in RuleSet.DEFAULTS. Numbers add (or
## multiply for RuleSet.MULTIPLY_KEYS), booleans OR, strings replace.
@export var effects: Dictionary = {}
## Optional per-build mechanic identity. This is metadata, not a RuleSet key.
@export var archetype_id: StringName = &""
## Optional evolution of an already equipped matching identity.
@export var evolution_id: StringName = &""
## Optional authored family selection; never a raw RuleSet effect.
@export var modifier_id: StringName = &""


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
