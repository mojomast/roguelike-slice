class_name PowerSlotDef
extends Resource
## One box on the Gradius power bar.

@export var id: StringName
@export var label: String
## Max level; 0 means "read the cap from rule `max_rule`".
@export var max_level: int = 1
@export var max_rule: String = ""
## Slots in the same exclusive group replace each other (Double vs Laser).
@export var exclusive_group: StringName = &""
## Rule key naming the WeaponDef this slot grants ("" = not a weapon slot).
@export var weapon_rule: String = ""
@export var color: Color = Color(0.4, 0.9, 1.0)
