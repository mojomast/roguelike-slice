extends GutTest
## RumbleDriver turns EventBus facts into RumblePlanner requests and only
## reaches Input when a pad is connected and motion is allowed.

const EPS := 0.0001


func _driver() -> RumbleDriver:
	var driver := RumbleDriver.new()
	add_child_autofree(driver)
	return driver


func test_hit_event_queues_rumble_request() -> void:
	var driver := _driver()
	EventBus.shield_hit.emit(Vector2(100, 100))
	var sample := driver.last_sample()
	var spec: Dictionary = RumblePlanner.PRESETS[&"hit"]
	assert_almost_eq(float(sample["weak"]), float(spec["weak"]), EPS, "shield_hit requests the hit weak motor")
	assert_almost_eq(float(sample["strong"]), float(spec["strong"]), EPS, "shield_hit requests the hit strong motor")
	assert_eq(driver.planner().request_count(), 1, "the event queued exactly one request")


func test_no_vibration_without_a_gamepad() -> void:
	assert_false(RumbleDriver.should_vibrate(false, false), "no pad means no vibration")
	assert_false(RumbleDriver.should_vibrate(true, true), "reduced motion silences rumble")
	assert_false(RumbleDriver.should_vibrate(false, true), "neither pad nor motion is enough")
	assert_true(RumbleDriver.should_vibrate(true, false), "a pad with motion allowed vibrates")

	var driver := _driver()
	EventBus.shield_hit.emit(Vector2.ZERO)
	driver._process(0.0)
	assert_false(driver._vibrating, "the driver never starts a vibration when should_vibrate is false")


func test_boss_death_outranks_hit() -> void:
	var driver := _driver()
	EventBus.shield_hit.emit(Vector2.ZERO)
	EventBus.boss_defeated.emit("Test Boss", Vector2.ZERO)
	var sample := driver.last_sample()
	var boss: Dictionary = RumblePlanner.PRESETS[&"boss_death"]
	assert_almost_eq(float(sample["weak"]), float(boss["weak"]), EPS, "boss_death weak motor wins")
	assert_almost_eq(float(sample["strong"]), float(boss["strong"]), EPS, "boss_death strong motor wins")
	assert_gt(float(sample["strong"]), float(RumblePlanner.PRESETS[&"hit"]["strong"]), "boss_death is stronger than a hit")


func test_driver_disconnects_signals_on_exit() -> void:
	var driver := _driver()
	var shield_hit := Callable(driver, &"_on_shield_hit")
	var player_died := Callable(driver, &"_on_player_died")
	var pickup := Callable(driver, &"_on_pickup_collected")
	var power := Callable(driver, &"_on_power_activated")
	var boss := Callable(driver, &"_on_boss_defeated")
	assert_true(EventBus.shield_hit.is_connected(shield_hit))
	assert_true(EventBus.player_died.is_connected(player_died))
	assert_true(EventBus.pickup_collected.is_connected(pickup))
	assert_true(EventBus.power_activated.is_connected(power))
	assert_true(EventBus.boss_defeated.is_connected(boss))

	driver._exit_tree()

	assert_false(EventBus.shield_hit.is_connected(shield_hit), "shield_hit is released")
	assert_false(EventBus.player_died.is_connected(player_died), "player_died is released")
	assert_false(EventBus.pickup_collected.is_connected(pickup), "pickup_collected is released")
	assert_false(EventBus.power_activated.is_connected(power), "power_activated is released")
	assert_false(EventBus.boss_defeated.is_connected(boss), "boss_defeated is released")
