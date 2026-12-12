extends GutTest
## Pooled score popups and chain callouts on the HUD.


func _hud() -> Hud:
	return add_child_autofree(Hud.new())


func test_popup_shows_points_at_kill_position() -> void:
	var hud := _hud()
	EventBus.score_changed.emit(1000, 100, 1.4, 2)
	var at := Vector2(412, 288)
	EventBus.enemy_destroyed.emit(&"dart", at, 140)
	var popup := hud.popups.last_popup()
	assert_not_null(popup)
	assert_true(popup.active)
	assert_eq(popup.position, at)
	assert_eq(popup.points, 140)
	assert_eq(popup.chain, 2)
	assert_string_contains(popup.text, "140")


func test_popups_are_pooled() -> void:
	var hud := _hud()
	var pool := hud.popups
	assert_eq(pool.pool_size(), ScorePopups.POOL_SIZE)
	var first := pool.slot_at(0)
	EventBus.score_changed.emit(0, 10, 1.0, 1)
	for i in ScorePopups.POOL_SIZE * 2:
		EventBus.enemy_destroyed.emit(&"dart", Vector2(i, i), 10)
	assert_eq(pool.pool_size(), ScorePopups.POOL_SIZE)
	assert_eq(pool.active_count(), ScorePopups.POOL_SIZE)
	assert_same(pool.slot_at(0), first)


func test_chain_callout_at_milestones() -> void:
	var hud := _hud()
	var pool := hud.popups
	EventBus.score_changed.emit(0, 10, 1.0, 7)
	EventBus.enemy_destroyed.emit(&"dart", Vector2(100, 100), 10)
	assert_eq(pool.callout_milestone(), -1)
	for milestone in ScorePopups.CHAIN_MILESTONES:
		pool.clear()
		EventBus.score_changed.emit(0, 10, 1.0, milestone)
		EventBus.enemy_destroyed.emit(&"dart", Vector2(100, 100), 10)
		assert_true(pool.callout_visible())
		assert_eq(pool.callout_milestone(), milestone)
