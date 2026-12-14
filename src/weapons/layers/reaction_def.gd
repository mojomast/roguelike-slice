class_name ReactionDef
extends Resource
## What happens when two elements share a target. Order of `a` and `b` does
## not matter. data/layers/reactions/<id>.tres.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var blurb: String = ""
@export var a: StringName
@export var b: StringName
@export var color: Color = Color.WHITE
## Burst damage as a fraction of the hit that completed the pair.
@export var damage_scale: float = 1.0
@export var radius: float = 48.0
## Child shots the reaction may spawn, still under the projectile cap.
@export var spawn: int = 0
