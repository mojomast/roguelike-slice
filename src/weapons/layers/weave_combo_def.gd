class_name WeaveComboDef
extends Resource
## A named weave. When the stack contains every layer in `requires`, the
## combo names the build. It does not replace the layers: an unnamed mix
## still fires. data/layers/combos/<id>.tres.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var tagline: String = ""
@export var requires: PackedStringArray = PackedStringArray()
@export var color: Color = Color(1, 0.85, 0.4)
@export var priority: int = 0
