class_name SoundBlock
extends VfxBlock
## Requests an audio hook so an effect and its sound live in one VfxDef.

const KNOWN_PARAMS: Array[String] = ["hook", "pitch", "pitch_jitter"]


func _start() -> void:
	var jitter := float(p("pitch_jitter", 0.0))
	var pitch := float(p("pitch", 1.0)) + (sin(global_position.x * 12.9898 + global_position.y * 78.233) * jitter)
	EventBus.sound_requested.emit(String(p("hook", "")), pitch)
