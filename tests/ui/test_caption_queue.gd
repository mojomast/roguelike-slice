extends GutTest
## CAPTION-1: the accessibility caption queue schedules sound cues and boss
## lines without drawing anything, with priorities, durations and dedupe.


func _queue() -> CaptionQueue:
	return CaptionQueue.new()


func _shown(q: CaptionQueue, now_s: float) -> String:
	return String(q.current(now_s).get("text_key", ""))


func test_captions_queue_and_show_in_order() -> void:
	var q := _queue()
	q.push("boom_01", 0, "narrator")
	assert_eq(q.current(0.0), {"text_key": "boom_01", "speaker": "narrator"})
	q.push("boss_incoming", 0, "boss")
	assert_eq(_shown(q, 0.0), "boom_01", "equal priority waits its turn")
	var first_len := CaptionQueue.duration_for("boom_01")
	q.tick(first_len + 0.01)
	assert_eq(q.current(first_len + 0.01), {"text_key": "boss_incoming", "speaker": "boss"})
	var after_boss := first_len + CaptionQueue.duration_for("boss_incoming") + 0.05
	q.tick(after_boss)
	assert_eq(q.current(after_boss), {})


func test_priority_caption_interrupts() -> void:
	var q := _queue()
	q.push("idle_chatter", 1, "pilot")
	q.push("boss_line", 5, "boss")
	assert_eq(_shown(q, 0.0), "boss_line", "a higher priority interrupts")
	q.tick(CaptionQueue.duration_for("boss_line") + 0.05)
	assert_eq(_shown(q, CaptionQueue.duration_for("boss_line") + 0.05), "",
		"the interrupted caption is dropped, not replayed")
	q.push("low", 2)
	q.push("lower", 1)
	assert_eq(_shown(q, CaptionQueue.duration_for("boss_line") + 0.05), "low",
		"equal or lower priority waits")
	q.push("mid", 2)
	var after_low := CaptionQueue.duration_for("boss_line") + CaptionQueue.duration_for("low") + 0.1
	q.tick(after_low)
	assert_eq(_shown(q, after_low),
		"mid", "higher priority queued captions play before lower ones")


func test_duration_scales_with_text_length() -> void:
	assert_almost_eq(CaptionQueue.duration_for(""), CaptionQueue.MIN_S, 0.0001)
	assert_almost_eq(CaptionQueue.duration_for("abcd"),
		CaptionQueue.MIN_S + CaptionQueue.PER_CHAR_S * 4.0, 0.0001)
	var short_text := "hi"
	var longer_text := "hi there, pilot. shields are failing."
	assert_gt(CaptionQueue.duration_for(longer_text), CaptionQueue.duration_for(short_text))
	assert_almost_eq(CaptionQueue.duration_for("x".repeat(1000)), CaptionQueue.MAX_S, 0.0001,
		"durations cap at MAX_S")
	var q := _queue()
	q.push(short_text)
	var len_s := CaptionQueue.duration_for(short_text)
	q.tick(len_s - 0.01)
	assert_eq(_shown(q, len_s - 0.01), short_text, "still showing just before the duration ends")
	q.tick(len_s)
	assert_eq(_shown(q, len_s), "", "gone exactly at the duration")


func test_duplicates_are_ignored() -> void:
	var q := _queue()
	q.push("warning", 0, "ship")
	q.push("warning", 0, "ship")
	assert_eq(_shown(q, 0.0), "warning")
	var len_s := CaptionQueue.duration_for("warning")
	q.tick(len_s + 0.01)
	assert_eq(_shown(q, len_s + 0.01), "", "the duplicate was not queued")
	q.push("warning", 0, "ship")
	assert_eq(_shown(q, len_s + 0.01), "", "still inside DEDUPE_S, so ignored")
	var later := len_s + 0.01 + CaptionQueue.DEDUPE_S + 0.01
	q.tick(later)
	q.push("warning", 0, "ship")
	assert_eq(_shown(q, later), "warning", "accepted again once DEDUPE_S has passed")
	q.clear()
	assert_eq(_shown(q, later), "", "clear drops current and waiting captions")
