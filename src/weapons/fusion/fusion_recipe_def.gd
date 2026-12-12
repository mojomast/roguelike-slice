class_name FusionRecipeDef
extends Resource
## A named fusion: when the core's essences contain `requires` (as a
## multiset), the recipe ignites and bends the payload rules. Recipes only
## turn knobs, so a new one is a .tres file and never new code.
## data/fusion/recipes/<id>.tres.

@export var id: StringName
@export var display_name: String
@export var tagline: String = ""
## Essence ids that must all be present. Repeat an id to need two copies.
@export var requires: PackedStringArray = PackedStringArray()
@export var color: Color = Color(1, 0.8, 0.3)
## Payload damage multiplier.
@export var potency_mult: float = 1.0
## Fire-rate multiplier for the active gun (cooldown divides by it).
@export var fire_rate_mult: float = 1.0
## Payload hits may trigger payloads again this many levels deep. This is
## where chain reactions (and the broken builds) come from.
@export var recursion: int = 0
## Scales the per-enemy proc gap; below 1 procs more often.
@export var proc_gap_mult: float = 1.0
## Extra essences the recipe adds to the payload list.
@export var bonus_essences: PackedStringArray = PackedStringArray()
## Overload recipes are deliberately broken: louder ignition, "OVERLOAD"
## banner, and screen-rattling feedback.
@export var overload: bool = false
## Ties between equally specific recipes go to the higher priority.
@export var priority: int = 0

@export_group("VFX ids")
## Looping effect attached to the ship while the recipe is active.
@export var aura_vfx: StringName = &"fusion_aura"
## One-shot burst when the recipe ignites.
@export var ignite_vfx: StringName = &"fusion_ignite"


## True when every required essence id appears in `essences` often enough.
func matches(essences: Array[StringName]) -> bool:
	var need := {}
	for e in requires:
		need[StringName(e)] = int(need.get(StringName(e), 0)) + 1
	for key: StringName in need:
		if essences.count(key) < int(need[key]):
			return false
	return true
