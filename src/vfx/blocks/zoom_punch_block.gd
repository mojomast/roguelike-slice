class_name ZoomPunchBlock
extends VfxBlock
## Brief camera zoom-in on big hits (0.04 = 4 %).

const KNOWN_PARAMS: Array[String] = ["amount"]


func _start() -> void:
	EventBus.zoom_punch_requested.emit(float(p("amount", 0.04)) * intensity())
