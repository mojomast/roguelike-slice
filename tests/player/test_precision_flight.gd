extends GutTest

const PLAYER := preload("res://src/player/player.tscn")


func _controller() -> PlayerController:
	var ship: Entity = PLAYER.instantiate()
	add_child_autofree(ship)
	ship.position = PlayerController.SPAWN_POINT
	var c := ship.get_component(PlayerController) as PlayerController
	c.receiver.setup(preload("res://data/power_bar/classic.tres"), RuleSet.new())
	return c


func test_controls() -> void:
	InputSetup.ensure_actions()
	for profile: Dictionary in InputProfiles.profiles().values():
		var keys: Dictionary = profile["keys"]
		var axes: Dictionary = profile["pad_axes"]
		assert_has(keys["power"], KEY_SHIFT)
		assert_eq(keys["focus"], [KEY_ALT])
		assert_has(keys["overdrive"], KEY_H)
		assert_eq(axes["focus"], [JOY_AXIS_RIGHT_Y, 1.0])
		assert_eq(axes["overdrive"], [JOY_AXIS_RIGHT_Y, -1.0])
	var alt := InputEventKey.new()
	alt.physical_keycode = KEY_ALT
	alt.location = KEY_LOCATION_LEFT
	assert_true(InputMap.event_is_action(alt, "focus"))
	alt.location = KEY_LOCATION_RIGHT
	assert_false(InputMap.event_is_action(alt, "focus"))
	var human := HumanIntent.new()
	Input.action_press("focus")
	Input.action_press("overdrive")
	var first := human.read(null, true)
	var held := human.read(null, true)
	Input.action_release("overdrive")
	Input.action_release("focus")
	assert_true(first.focus and first.overdrive)
	assert_true(held.focus and not held.overdrive)
	assert_false(human.read(null, true).focus)


func test_replay() -> void:
	var rec := InputRecording.new()
	rec.record(0x58) # Original v1 right, fire and buy.
	rec.record(InputRecording.BTN.focus | InputRecording.BTN.overdrive, Vector2.UP)
	rec.record(InputRecording.BTN.focus)
	rec.record(InputRecording.BTN.focus)
	var tape := ReplayIntent.new(InputRecording.from_bytes(rec.finish()))
	var legacy := tape.read(null, true)
	assert_eq(legacy.move, Vector2.RIGHT)
	assert_true(legacy.fire and legacy.power)
	assert_false(legacy.focus or legacy.overdrive)
	var press := tape.read(null, true)
	assert_eq(press.move, Vector2.UP)
	assert_true(press.focus and press.overdrive)
	for _tick in 2:
		var held := tape.read(null, true)
		assert_true(held.focus and not held.overdrive)
	assert_false(tape.read(null, true).focus)


func test_precision_speed() -> void:
	var c := _controller()
	var world := WorldContext.new()
	var rec := InputRecording.new()
	rec.record(InputRecording.BTN.focus, Vector2.RIGHT)
	rec.record(InputRecording.BTN.focus, Vector2.RIGHT)
	c.intent_source = ReplayIntent.new(rec)
	var start := c.body.position.x
	c.tick(world.dt, world)
	assert_almost_eq(c.body.position.x - start, 92.0 * world.dt, 0.001)
	c.receiver.bar.levels[&"speed"] = 3
	c.tick(world.dt, world)
	assert_eq(c.speed(), 120.0)
	assert_eq(c._afterimage, 0)
	c.dash_time = 0.1
	assert_gt(c.speed(), PlayerController.BASE_SPEED)
	c.dash_time = 0.0
	c.last_intent.focus = false
	assert_eq(c.speed(), 395.0)


func test_live_radius_and_countdown() -> void:
	var c := _controller()
	var settings := Settings.instance()
	var previous := settings.reduced_motion_enabled
	settings.reduced_motion_enabled = true
	c.last_intent.focus = true
	c.hitbox.set_radius(5.25)
	c.health.invulnerable_time = 2.0
	c._update_blink(0.01)
	assert_eq(c.precision_view.global_position, c.hitbox.global_position)
	assert_eq(c.precision_view.core_radius, 5.25)
	assert_eq(c.sprite.modulate.a, 1.0)
	c.health.invulnerable_time = 1.0
	c.last_intent.focus = false
	c._update_blink(0.01)
	assert_eq(c.precision_view.core_radius, 0.0)
	assert_eq(c.precision_view.remaining_fraction, 0.5)
	c.health.invulnerable_time = 0.0
	c._update_blink(0.01)
	assert_eq(c.precision_view.remaining_fraction, 0.0)
	settings.reduced_motion_enabled = previous
