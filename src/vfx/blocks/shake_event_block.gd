class_name ShakeEventBlock
extends VfxBlock
## Adds camera trauma (0..1). The CameraRig squares it and decays it in real time.

const DEFAULT_TRAUMA := 0.3
const KNOWN_PARAMS: Array[String] = ["trauma"]


func _start() -> void:
	if Settings.shake_scale() <= 0.0:
		return
	if Settings.reduced_motion() and CameraRig.REDUCED_MOTION_SHAKE_CAP <= 0.0:
		return
	EventBus.shake_requested.emit(float(p("trauma", DEFAULT_TRAUMA)) * intensity())
