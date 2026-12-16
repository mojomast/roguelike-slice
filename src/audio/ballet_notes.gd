class_name BalletNotes
extends RefCounted
## Presentation-only phrase. Count even coalesced notes so a dense volley can
## still resolve to a milestone. Both HUD and mixer follow the same events.

const REST := 1.25
const SCALE := [0, 2, 4, 7, 9, 12, 14, 16]
var streak := 0
var remaining := 0.0
var _total := 0
var _previous := 0


func advance(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		streak = 0


func graze(total: int) -> float:
	_previous = streak
	streak += maxi(1, total - _total)
	_total = total
	remaining = REST
	var semitones: int = SCALE[(streak - 1) % SCALE.size()]
	return 0.75 * pow(2.0, float(semitones) / 12.0)


func milestone() -> bool:
	return (_previous < 5 and streak >= 5) or floori(streak / 10.0) > floori(_previous / 10.0)
