extends GutTest
## WIRE-STREAK contract tests: the kill feed owns a KillStreakTracker and shows
## milestone and streak-ended lines. Kills arrive through EventBus and the
## feed's own clock is advanced directly, so no real time passes.


func _feed() -> KillFeed:
	var hud := add_child_autofree(Hud.new()) as Hud
	return hud.get_node_or_null("KillFeed") as KillFeed


func test_milestone_pushes_a_streak_line() -> void:
	var feed := _feed()
	assert_not_null(feed, "the HUD mounts a KillFeed child")
	assert_eq(KillFeed.milestone_text(&"streak_10"), "STREAK x10")
	assert_eq(KillFeed.milestone_text(&"streak_25"), "STREAK x25")
	assert_eq(KillFeed.milestone_text(&"streak_50"), "STREAK x50")
	assert_eq(KillFeed.milestone_text(&"streak_100"), "STREAK x100")
	assert_eq(KillFeed.milestone_text(&"unknown"), "", "unknown ids show nothing")

	assert_false(feed.line_texts().has("STREAK x10"), "no milestone before the threshold")
	for i in 9:
		EventBus.enemy_destroyed.emit(&"dart", Vector2.ZERO, 10)
	assert_false(feed.line_texts().has("STREAK x10"), "nine kills are below the first milestone")

	EventBus.enemy_destroyed.emit(&"dart", Vector2.ZERO, 10)
	assert_true(feed.line_texts().has("STREAK x10"), "the tenth chained kill shows the milestone")
	assert_false(feed.line_texts().has("STREAK ENDED x10"), "the live streak has not ended")


func test_broken_streak_pushes_an_ended_line() -> void:
	var feed := _feed()
	assert_not_null(feed)

	for i in 3:
		EventBus.enemy_destroyed.emit(&"dart", Vector2.ZERO, 10)
	assert_eq(feed.line_count(), 1, "three chained kills merge into one kill line")
	assert_false(feed.line_texts().has("STREAK ENDED x3"), "the streak is still live")

	feed._process(KillStreakTracker.GAP_S + 0.1)
	assert_true(feed.line_texts().has("STREAK ENDED x3"), "the expired gap ends the streak")
