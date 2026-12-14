class_name TypingInput
extends Node
## Captures typed text for typing mode. Gameplay drains the buffer once per tick.
##
## IME composition is deliberately not used: DisplayServer IME stays off, so
## dead keys arrive already composed as their resulting unicode code point.
## Text always comes from event.unicode (layout aware), never from keycodes.

const MAX_BUFFER_DEFAULT := 32
const PRINTABLE_MIN := 32
const PRINTABLE_MAX := 126
const BACKSPACE_TOKEN := "\b"

var active := false
## Set while a modal panel owns the keyboard: keys are left unhandled so the
## shop, boon and results screens receive their 1-3, R and Enter bindings.
var modal_open := false
var max_buffer := MAX_BUFFER_DEFAULT

var _buffer := PackedStringArray()


func _unhandled_key_input(event: InputEvent) -> void:
	if handle_event(event) and is_inside_tree():
		get_viewport().set_input_as_handled()


## Consumes one event. Returns true when it was accepted into the buffer.
## Public and scene-tree free so tests can drive it directly.
func handle_event(event: InputEvent) -> bool:
	if not active or modal_open:
		return false
	if not (event is InputEventKey):
		return false
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return false
	if key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return false
	if key.keycode == KEY_ESCAPE or key.physical_keycode == KEY_ESCAPE:
		# Escape is left for the pause handler, never consumed here.
		return false
	if key.keycode == KEY_BACKSPACE or key.physical_keycode == KEY_BACKSPACE:
		_push(BACKSPACE_TOKEN)
		return true
	var code := key.unicode
	if code < PRINTABLE_MIN or code > PRINTABLE_MAX:
		return false
	_push(String.chr(code))
	return true


func _push(token: String) -> void:
	_buffer.append(token)
	while _buffer.size() > max_buffer:
		_buffer.remove_at(0)


## Returns every buffered token in typing order and clears the buffer.
func drain() -> PackedStringArray:
	var out := _buffer
	_buffer = PackedStringArray()
	return out
