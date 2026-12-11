extends GutTest


func test_bound_signals_play_their_effect() -> void:
	var binder: VfxEventBinder = add_child_autofree(VfxEventBinder.new())
	EventBus.player_died.emit(Vector2(300, 300), 2)
	EventBus.power_activated.emit(&"speed", 1, Vector2(100, 100))
	assert_eq(int(binder.played.get(&"player_death", 0)), 1)
	assert_eq(int(binder.played.get(&"power_up", 0)), 1)


func test_map_only_names_real_signals() -> void:
	var map: VfxEventMap = load(VfxEventBinder.DEFAULT_MAP)
	for sig in map.bindings:
		assert_true(EventBus.has_signal(sig), "EventBus.%s exists" % sig)
