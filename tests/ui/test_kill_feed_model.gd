extends GutTest
## KILLFEED-1 contract tests: the kill feed data model. Times are injected so
## merge, fade and expiry are checked exactly without a clock or a scene tree.

const EPS := 0.0001


func test_entries_merge_repeated_kills() -> void:
	var feed := KillFeedModel.new()
	feed.push(10.0, "enemy_kill", "enemy_dart")
	feed.push(10.2, "enemy_kill", "enemy_dart", 2)
	feed.push(10.4, "enemy_kill", "enemy_dart")
	var merged := feed.entries(10.5)
	assert_eq(merged.size(), 1, "repeated kills merge into the newest line")
	assert_eq(String(merged[0]["text_key"]), "enemy_kill")
	assert_eq(String(merged[0]["icon_key"]), "enemy_dart")
	assert_eq(int(merged[0]["count"]), 4, "merged kills sum their counts")

	assert_eq(feed.entries(10.4 + KillFeedModel.LIFETIME_S - 0.01).size(), 1,
		"merging refreshes the lifetime from the newest push")
	assert_eq(feed.entries(10.4 + KillFeedModel.LIFETIME_S + 0.01).size(), 0,
		"the merged line still expires a full lifetime after its last kill")

	feed.push(20.0, "enemy_kill")
	feed.push(20.1, "boss_kill", "boss_core")
	var distinct := feed.entries(20.2)
	assert_eq(distinct.size(), 2, "different text keys stay separate")
	assert_eq(String(distinct[0]["text_key"]), "boss_kill", "newest line comes first")
	assert_eq(String(distinct[1]["text_key"]), "enemy_kill")

	feed.push(30.0, "chain_10", "capsule")
	feed.push(30.0 + KillFeedModel.MERGE_WINDOW_S + 0.5, "chain_10", "capsule")
	assert_eq(feed.entries(30.0 + KillFeedModel.MERGE_WINDOW_S + 0.5).size(), 2,
		"the same key outside the merge window starts a new line")

	feed.push(40.0, "enemy_kill", "not_a_real_key")
	var fallback := feed.entries(40.0)
	assert_eq(fallback.size(), 1)
	assert_eq(String(fallback[0]["icon_key"]), "", "unknown icon keys are dropped")


func test_entries_expire_and_fade() -> void:
	var feed := KillFeedModel.new()
	feed.push(0.0, "enemy_kill", "enemy_dart")

	var full := feed.entries(KillFeedModel.LIFETIME_S - KillFeedModel.FADE_S)
	assert_eq(full.size(), 1)
	assert_almost_eq(float(full[0]["alpha"]), 1.0, EPS, "alpha is full before the fade window")

	var half := feed.entries(KillFeedModel.LIFETIME_S - KillFeedModel.FADE_S * 0.5)
	assert_almost_eq(float(half[0]["alpha"]), 0.5, EPS, "alpha fades linearly")

	var almost := feed.entries(KillFeedModel.LIFETIME_S - 0.01)
	assert_lt(float(almost[0]["alpha"]), 0.01, "alpha nears zero at the end")
	assert_gt(float(almost[0]["alpha"]), 0.0, "alpha stays positive until expiry")

	assert_eq(feed.entries(KillFeedModel.LIFETIME_S).size(), 0, "expired lines are dropped")


func test_feed_is_capped_newest_first() -> void:
	var feed := KillFeedModel.new()
	var total := KillFeedModel.MAX_ENTRIES + 2
	for i in total:
		feed.push(float(i) * 0.01, "event_%d" % i)

	var lines := feed.entries(0.5)
	assert_eq(lines.size(), KillFeedModel.MAX_ENTRIES, "feed keeps at most MAX_ENTRIES")
	for i in lines.size():
		var expected := total - 1 - i
		assert_eq(String(lines[i]["text_key"]), "event_%d" % expected,
			"newest first, oldest dropped")


func test_clear_empties_feed() -> void:
	var feed := KillFeedModel.new()
	feed.push(0.0, "a")
	feed.push(0.1, "b", "capsule", 2)
	assert_eq(feed.entries(0.2).size(), 2)

	feed.clear()
	assert_eq(feed.entries(0.2).size(), 0, "clear drops every line")

	feed.push(0.3, "c")
	var lines := feed.entries(0.3)
	assert_eq(lines.size(), 1, "the feed still accepts pushes after clear")
	assert_eq(String(lines[0]["text_key"]), "c")
