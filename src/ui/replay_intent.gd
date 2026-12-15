class_name ReplayIntent
extends RefCounted
## Plays an InputRecording back as PlayerIntent, one fixed tick per read().
## MetaShell records the tape; RunController installs this instead of HumanIntent.

var recording: InputRecording


func _init(p_recording: InputRecording = null) -> void:
	recording = p_recording


func read(_world: WorldContext, _can_activate: bool) -> PlayerIntent:
	if recording == null or not recording.has_next():
		return PlayerIntent.make(Vector2.ZERO, false, false)
	var frame := recording.next_frame()
	if frame.is_empty():
		return PlayerIntent.make(Vector2.ZERO, false, false)
	var bits := int(frame.get("bits", 0))
	var aim: Vector2 = frame.get("aim", Vector2.ZERO)
	var move := aim
	if move.length_squared() < 0.0001:
		move = Vector2.ZERO
		if _down(bits, "left"):
			move.x -= 1.0
		if _down(bits, "right"):
			move.x += 1.0
		if _down(bits, "up"):
			move.y -= 1.0
		if _down(bits, "down"):
			move.y += 1.0
	var fire := _down(bits, "fire")
	var power := _down(bits, "pick") or _down(bits, "bomb")
	var intent := PlayerIntent.make(move, fire, power)
	intent.focus = _down(bits, "focus")
	intent.overdrive = _down(bits, "overdrive")
	return intent


func _down(bits: int, name: String) -> bool:
	return (bits & int(InputRecording.BTN[name])) != 0
