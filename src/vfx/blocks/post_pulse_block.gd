class_name PostPulseBlock
extends VfxBlock
## Pulses the grade pass: chromatic aberration and/or a white screen flash.

const KNOWN_PARAMS: Array[String] = ["chroma", "flash", "duration"]


func _start() -> void:
	if Settings.reduced_motion():
		return
	var flash := float(p("flash", 0.0))
	if AccessibilityOptions.live().flash_reduction:
		flash = 0.0
	EventBus.post_pulse_requested.emit(float(p("chroma", 0.006)), flash, float(p("duration", 0.2)))
