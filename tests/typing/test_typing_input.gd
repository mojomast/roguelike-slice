extends GutTest

const AUTOPILOT_TEXT := "the quick brown fox jumps over the lazy dog"


func _make_input() -> TypingInput:
	var input: TypingInput = add_child_autofree(TypingInput.new())
	input.active = true
	return input


func _key(code: Key, unicode: int = 0, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.unicode = unicode
	event.pressed = pressed
	event.echo = echo
	return event


func test_unicode_letters_are_buffered() -> void:
	var input := _make_input()
	# The unicode value decides the character, not the physical key.
	assert_true(input.handle_event(_key(KEY_A, 98)))
	assert_true(input.handle_event(_key(KEY_B, 99)))
	assert_eq(input.drain(), PackedStringArray(["b", "c"]))


func test_echo_and_released_keys_are_ignored() -> void:
	var input := _make_input()
	assert_false(input.handle_event(_key(KEY_A, 97, true, true)))
	assert_false(input.handle_event(_key(KEY_B, 98, false)))
	assert_eq(input.drain().size(), 0)


func test_ctrl_alt_meta_chords_are_ignored() -> void:
	var input := _make_input()
	var ctrl := _key(KEY_A, 1)
	ctrl.ctrl_pressed = true
	var alt := _key(KEY_B, 2)
	alt.alt_pressed = true
	var meta := _key(KEY_C, 3)
	meta.meta_pressed = true
	assert_false(input.handle_event(ctrl))
	assert_false(input.handle_event(alt))
	assert_false(input.handle_event(meta))
	assert_eq(input.drain().size(), 0)


func test_inactive_input_buffers_nothing() -> void:
	var input: TypingInput = add_child_autofree(TypingInput.new())
	assert_false(input.handle_event(_key(KEY_A, 97)))
	assert_eq(input.drain().size(), 0)


func test_backspace_is_reported() -> void:
	var input := _make_input()
	assert_true(input.handle_event(_key(KEY_BACKSPACE)))
	assert_eq(input.drain(), PackedStringArray(["\b"]))


func test_escape_is_never_consumed() -> void:
	var input := _make_input()
	assert_false(input.handle_event(_key(KEY_ESCAPE, 27)))
	assert_true(input.handle_event(_key(KEY_A, 97)))
	assert_eq(input.drain(), PackedStringArray(["a"]))


func test_drain_empties_buffer() -> void:
	var input := _make_input()
	input.handle_event(_key(KEY_A, 97))
	input.handle_event(_key(KEY_B, 98))
	assert_eq(input.drain(), PackedStringArray(["a", "b"]))
	assert_eq(input.drain().size(), 0)


func test_autopilot_types_at_target_wpm() -> void:
	var bot := TypingAutopilot.new()
	bot.setup(SeededRng.new(1), 60.0, 0.0)
	var typed := PackedStringArray()
	for i in 20:
		typed.append_array(bot.chars_for_tick(AUTOPILOT_TEXT, 0.2))
	assert_eq(typed.size(), 20)
	assert_eq("".join(typed), AUTOPILOT_TEXT.substr(0, 20))


func test_autopilot_mistakes_are_seeded() -> void:
	var same_a := _type_all(7, 0.5)
	var same_b := _type_all(7, 0.5)
	var other := _type_all(8, 0.5)
	var clean := _type_all(7, 0.0)
	assert_eq(same_a, same_b)
	assert_ne(same_a, other)
	assert_ne(same_a, clean)
	for token in same_a:
		assert_eq(token.length(), 1)


func _type_all(rng_seed: int, mistake_rate: float) -> PackedStringArray:
	var bot := TypingAutopilot.new()
	bot.setup(SeededRng.new(rng_seed), 120.0, mistake_rate)
	var typed := PackedStringArray()
	for i in 40:
		typed.append_array(bot.chars_for_tick(AUTOPILOT_TEXT, 0.1))
	return typed
