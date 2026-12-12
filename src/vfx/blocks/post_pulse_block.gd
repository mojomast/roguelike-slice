class_name PostPulseBlock
extends VfxBlock
## Pulses the grade pass: chromatic aberration and/or a white screen flash.

const KNOWN_PARAMS: Array[String] = ["chroma", "flash", "duration"]


func _start() -> void:
	if Settings.reduced_motion():
		return
	EventBus.post_pulse_requested.emit(float(p("chroma", 0.006)), float(p("flash", 0.0)),
		float(p("duration", 0.2)))
