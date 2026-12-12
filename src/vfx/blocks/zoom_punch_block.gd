class_name ZoomPunchBlock
extends VfxBlock
## Brief camera zoom-in on big hits (0.04 = 4 %).

const DEFAULT_AMOUNT := 0.04
const KNOWN_PARAMS: Array[String] = ["amount"]


func _start() -> void:
	if Settings.reduced_motion() or Settings.shake_scale() <= 0.0:
		return
	EventBus.zoom_punch_requested.emit(float(p("amount", DEFAULT_AMOUNT)) * intensity())
