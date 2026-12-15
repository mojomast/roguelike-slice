class_name EnemySizePick
extends RefCounted
## A rolled tier and its scale for one spawn. Null means a normal enemy.

var tier: EnemySizeDef
var scale := 1.0
## Spawn y after the lane clamp.
var y := 0.0


func _init(p_tier: EnemySizeDef = null, p_scale: float = 1.0, p_y: float = 0.0) -> void:
	tier = p_tier
	scale = p_scale
	y = p_y
