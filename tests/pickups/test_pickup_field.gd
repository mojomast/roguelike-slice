extends GutTest


func test_capsules_drift_and_get_collected() -> void:
	var f: PickupField = add_child_autofree(PickupField.new())
	var w := WorldContext.new()
	w.player_pos = Vector2(200, 300)
	f.spawn(&"capsule", Vector2(300, 300))
	watch_signals(f)
	for i in 120:
		f.tick(1.0 / 60.0, w)
	assert_signal_emitted(f, "collected")
	assert_eq(f.total_collected, 1)


func test_tractor_beam_pulls_from_afar() -> void:
	var f: PickupField = add_child_autofree(PickupField.new())
	var w := WorldContext.new()
	var u := UpgradeDef.new()
	u.effects = {"capsule_magnet": 400.0}
	w.rules.apply(u)
	w.player_pos = Vector2(200, 600)
	f.spawn(&"capsule", Vector2(500, 300))
	for i in 90:
		f.tick(1.0 / 60.0, w)
	assert_eq(f.total_collected, 1)
