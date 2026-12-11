class_name HitstopEventBlock
extends VfxBlock
## Freezes the simulation for a few ticks (big hits only). Must start with
## delay 0 so it fires inside the same tick as the gameplay event.

const KNOWN_PARAMS: Array[String] = ["ticks"]


func _start() -> void:
	EventBus.hitstop_requested.emit(int(p("ticks", 3)))
