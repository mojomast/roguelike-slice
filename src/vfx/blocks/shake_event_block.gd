class_name ShakeEventBlock
extends VfxBlock
## Adds camera trauma (0..1). The CameraRig squares it and decays it in real time.

const KNOWN_PARAMS: Array[String] = ["trauma"]


func _start() -> void:
	EventBus.shake_requested.emit(float(p("trauma", 0.3)) * intensity())
