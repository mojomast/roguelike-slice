class_name TypingAutopilot
extends RefCounted
## Deterministic typing bot used by autoplay and whole-run tests. It emits the
## next characters of the text at the requested words per minute, occasionally
## inserting a wrong letter while leaving the expected character unconsumed.

const CHARS_PER_WORD := 5.0
const SECONDS_PER_MINUTE := 60.0
const FIRST_LOWERCASE := 97
const LETTER_COUNT := 26

var _rng: SeededRng
var _wpm := 0.0
var _mistake_rate := 0.0
var _accumulator := 0.0
var _cursor := 0
var _text := ""


func setup(rng: SeededRng, wpm: float, mistake_rate: float) -> void:
	_rng = rng
	_wpm = maxf(wpm, 0.0)
	_mistake_rate = clampf(mistake_rate, 0.0, 1.0)
	_accumulator = 0.0
	_cursor = 0
	_text = ""


func chars_for_tick(next_text: String, dt: float) -> PackedStringArray:
	var out := PackedStringArray()
	if next_text.is_empty():
		return out
	if next_text != _text:
		_text = next_text
		_cursor = 0
	_cursor = clampi(_cursor, 0, _text.length())
	_accumulator += dt * _wpm * CHARS_PER_WORD / SECONDS_PER_MINUTE
	while _accumulator >= 1.0 and _cursor < _text.length():
		var expected := _text[_cursor]
		if _rng != null and _rng.chance(_mistake_rate):
			out.append(_wrong_letter(expected))
			# The expected character is not consumed; retry it next tick.
			break
		out.append(expected)
		_cursor += 1
		_accumulator -= 1.0
	return out


func _wrong_letter(expected: String) -> String:
	var expected_lower := expected.to_lower()
	var index := _rng.randi_range(0, LETTER_COUNT - 1)
	var letter := String.chr(FIRST_LOWERCASE + index)
	if letter == expected_lower:
		letter = String.chr(FIRST_LOWERCASE + (index + 1) % LETTER_COUNT)
	return letter
