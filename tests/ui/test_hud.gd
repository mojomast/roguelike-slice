extends GutTest


func _hud() -> Hud:
	return add_child_autofree(Hud.new())


func test_hidden_on_title_visible_in_play() -> void:
	var hud := _hud()
	EventBus.state_changed.emit("title")
	assert_false(hud.visible)
	EventBus.state_changed.emit("playing")
	assert_true(hud.visible)


func test_weapon_slots_show_wired_weapon_names() -> void:
	var hud := _hud()
	var layout: PowerBarDef = load("res://data/power_bar/classic.tres")
	var bar := PowerBar.new(layout, RuleSet.from_upgrades([load("res://data/upgrades/rail_driver.tres")]))
	var receiver := PowerUpReceiver.new()
	add_child_autofree(receiver)
	receiver.bar = bar
	receiver.announce()
	var labels: PackedStringArray = hud.get("_labels")
	assert_eq(labels[layout.index_of(&"laser")], "RAIL")
	assert_eq(labels[layout.index_of(&"speed")], "SPEED")


func test_boss_bar_tracks_health_and_clears_on_defeat() -> void:
	var hud := _hud()
	EventBus.boss_spawned.emit("Core Warden")
	EventBus.boss_health_changed.emit(0.5)
	assert_almost_eq(float(hud.get("_boss_frac")), 0.5, 0.001)
	EventBus.boss_defeated.emit("Core Warden", Vector2.ZERO)
	assert_lt(float(hud.get("_boss_frac")), 0.0)


func test_film_mode_flag() -> void:
	var hud := _hud()
	EventBus.film_mode_changed.emit(true)
	assert_true(bool(hud.get("_film")))
