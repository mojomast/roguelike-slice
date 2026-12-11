class_name DistortionEventBlock
extends VfxBlock
## Asks the post stack for a screen-space warp: an expanding shockwave ring
## at the instance position, or a line from the instance to opts.target_pos
## (rail gun). The PostStack owns the slots and the shader.

const KNOWN_PARAMS: Array[String] = ["shape", "radius", "strength", "duration"]


func _start() -> void:
	var shape := String(p("shape", "ring"))
	var data := {
		"radius": float(p("radius", 220.0)) * intensity(),
		"strength": float(p("strength", 0.03)),
		"duration": float(p("duration", 0.45)),
		"to": opts.get("target_pos", global_position + Vector2.RIGHT.rotated(global_rotation) * 1400.0),
	}
	EventBus.distortion_requested.emit(StringName(shape), global_position, data)
