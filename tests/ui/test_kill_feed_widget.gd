extends GutTest
## WIRE-KILLFEED contract tests: the HUD-mounted kill feed widget. The scene
## tree and EventBus are exercised directly; the clock is advanced through the
## widget's own field so expiry is checked without waiting six real seconds.


func _hud() -> Hud:
	return add_child_autofree(Hud.new()) as Hud


func _feed(hud: Hud) -> KillFeed:
	return hud.get_node_or_null("KillFeed") as KillFeed


func test_enemy_destroyed_adds_a_line() -> void:
	var hud := _hud()
	var feed := _feed(hud)
	assert_not_null(feed, "the HUD mounts a KillFeed child")
	assert_eq(feed.line_count(), 0, "the feed starts empty")

	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)

	assert_eq(feed.line_count(), 1, "one kill adds one line")
	var lines := feed.line_texts()
	assert_eq(lines[0], "DART", "the line uses the enemy id upper-cased")


func test_repeat_kills_merge_into_one_line() -> void:
	var hud := _hud()
	var feed := _feed(hud)
	assert_not_null(feed)

	EventBus.enemy_destroyed.emit(&"dart", Vector2(400, 200), 10)
	EventBus.enemy_destroyed.emit(&"dart", Vector2(420, 200), 10)
	EventBus.enemy_destroyed.emit(&"dart", Vector2(440, 200), 10)

	assert_eq(feed.line_count(), 1, "repeated kills of one enemy merge")
	assert_string_contains(feed.line_texts()[0], "x3", "the merged line counts the kills")

	EventBus.enemy_destroyed.emit(&"weaver", Vector2(500, 200), 10)
	assert_eq(feed.line_count(), 2, "a different enemy starts a new line")


func test_lines_expire_and_node_frees_cleanly() -> void:
	var baseline := EventBus.enemy_destroyed.get_connections().size()
	var feed := KillFeed.new()
	add_child(feed)
	assert_eq(EventBus.enemy_destroyed.get_connections().size(), baseline + 1,
		"the feed listens for enemy kills while alive")

	EventBus.enemy_destroyed.emit(&"dart", Vector2.ZERO, 5)
	assert_eq(feed.line_count(), 1, "the kill shows up")

	feed.set("_clock", KillFeedModel.LIFETIME_S + 0.1)
	assert_eq(feed.line_count(), 0, "lines expire after their lifetime")

	feed.free()
	assert_false(is_instance_valid(feed), "the feed node is freed")
	assert_eq(EventBus.enemy_destroyed.get_connections().size(), baseline,
		"freeing the feed leaves no signal connection behind")
	assert_no_new_orphans("the kill feed frees cleanly")
