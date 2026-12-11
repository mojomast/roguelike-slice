extends GutTest

const Util := preload("res://tests/vfx/vfx_test_util.gd")

var bus: VfxBus


func before_each() -> void:
	bus = add_child_autofree(VfxBus.new())


func test_play_returns_live_handle_and_releases_when_done() -> void:
	var h := bus.play(&"hit_spark", Vector2(100, 100))
	assert_gt(h, 0)
	assert_true(bus.is_alive(h))
	Util.tick_all(bus, 1.0)
	assert_false(bus.is_alive(h), "one-shot released after its blocks finish")


func test_stale_handles_are_harmless() -> void:
	var h := bus.play(&"hit_spark", Vector2.ZERO)
	bus.stop(h, true)
	var h2 := bus.play(&"hit_spark", Vector2.ZERO)
	assert_ne(h, h2, "reused instance gets a new generation")
	assert_false(bus.is_alive(h))
	bus.set_param(h, &"length", 10.0)
	bus.stop(h)
	assert_true(bus.is_alive(h2), "stale stop did not touch the new effect")


func test_pool_reuses_instances() -> void:
	for i in 40:
		var h := bus.play(&"hit_spark", Vector2.ZERO)
		bus.stop(h, true)
	assert_lte(int(bus.stats().created), 2)


func test_max_alive_steals_oldest() -> void:
	var def := bus.get_def(&"explode_boss")
	for i in def.max_alive + 3:
		bus.play(&"explode_boss", Vector2.ZERO)
	var s := bus.stats()
	assert_eq(int(s.alive[&"explode_boss"]), def.max_alive)
	assert_eq(int(s.steals), 3)


func test_unknown_id_is_a_noop() -> void:
	assert_eq(bus.play(&"definitely_not_an_effect", Vector2.ZERO), 0)


func test_attached_effect_follows_target_and_lingers_after_stop() -> void:
	var target: Node2D = add_child_autofree(Node2D.new())
	var h := bus.attach(&"missile_trail", target)
	for i in 20:
		target.position.x += 10.0
		Util.tick_all(bus, 1.0 / 60.0)
	assert_true(bus.is_alive(h))
	bus.stop(h)
	assert_true(bus.is_alive(h), "trail fades instead of popping")
	Util.tick_all(bus, 2.0)
	assert_false(bus.is_alive(h))


func test_gameplay_blocks_fire_synchronously_on_play() -> void:
	watch_signals(EventBus)
	bus.play(&"explode_boss", Vector2(640, 360))
	assert_signal_emitted(EventBus, "hitstop_requested")
	assert_signal_emitted(EventBus, "shake_requested")
	assert_signal_emitted(EventBus, "distortion_requested")


func test_eventbus_request_plays_effect() -> void:
	EventBus.vfx_requested.emit(&"hit_spark", Vector2(10, 10), 0.0)
	assert_eq(int(bus.stats().alive.get(&"hit_spark", 0)), 1)
