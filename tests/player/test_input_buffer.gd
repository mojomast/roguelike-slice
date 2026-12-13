extends GutTest


func test_buffered_press_is_consumed_once() -> void:
	var buf := InputBuffer.new()
	buf.press(&"fire", 1.0)
	assert_true(buf.consume(&"fire", 1.0 + InputBuffer.buffer_window_s * 0.5), "a young press is consumable")
	assert_false(buf.consume(&"fire", 1.0 + InputBuffer.buffer_window_s * 0.6), "a press is consumed at most once")
	buf.press(&"fire", 2.0)
	assert_true(buf.consume(&"fire", 2.0), "a new press buffers again")


func test_press_expires_after_window() -> void:
	var buf := InputBuffer.new()
	buf.press(&"fire", 0.0)
	assert_false(buf.consume(&"fire", InputBuffer.buffer_window_s), "a press at the window edge has expired")
	buf.press(&"fire", 10.0)
	assert_true(buf.consume(&"fire", 10.0 + InputBuffer.buffer_window_s * 0.99), "a press inside the window is consumable")
	buf.press(&"fire", 20.0)
	assert_false(buf.consume(&"fire", 20.0 + InputBuffer.buffer_window_s + 1.0), "a stale press expires")


func test_hold_to_toggle_mode() -> void:
	var buf := InputBuffer.new()
	buf.set_toggle_mode(&"fire", true)
	assert_false(buf.is_held(&"fire"), "toggle starts off")
	buf.press(&"fire", 0.0)
	buf.release(&"fire", 0.1)
	assert_true(buf.is_held(&"fire"), "a press toggles hold on")
	buf.press(&"fire", 0.2)
	buf.release(&"fire", 0.3)
	assert_false(buf.is_held(&"fire"), "the next press toggles hold off")

	buf.press(&"dash", 0.0)
	assert_true(buf.is_held(&"dash"), "non-toggle actions hold while pressed")
	buf.release(&"dash", 0.1)
	assert_false(buf.is_held(&"dash"), "non-toggle actions drop on release")


func test_clear_resets_everything() -> void:
	var buf := InputBuffer.new()
	buf.set_toggle_mode(&"fire", true)
	buf.press(&"fire", 0.0)
	buf.press(&"power", 0.0)
	assert_true(buf.is_held(&"fire"), "toggle held before clear")
	assert_true(buf.is_held(&"power"), "physical held before clear")
	buf.clear()
	assert_false(buf.is_held(&"fire"), "clear drops toggle-held actions")
	assert_false(buf.is_held(&"power"), "clear drops physical-held actions")
	assert_false(buf.consume(&"power", 0.0), "clear drops buffered presses")
	buf.press(&"fire", 1.0)
	buf.release(&"fire", 1.1)
	assert_false(buf.is_held(&"fire"), "clear also resets toggle mode")
