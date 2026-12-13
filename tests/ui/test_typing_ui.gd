extends GutTest
## TYP-5: the typing-mode word UI. Pure layout, the bottom ticker and the
## enemy word tags are driven by real TypingEngine instances; no frame is
## rendered and every call is deterministic.

const FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const MEDIUM_PATH := "res://data/typing/difficulty/medium.tres"
const TAG_FONT_SIZE := 24


func _engine() -> TypingEngine:
	var engine := TypingEngine.new()
	engine.setup(load(MEDIUM_PATH) as TypingDifficultyDef)
	return engine


func _ticker(engine: TypingEngine) -> TypingTicker:
	var ticker: TypingTicker = add_child_autofree(TypingTicker.new())
	ticker.set_process(false)
	ticker.bind(engine)
	return ticker


func test_layout_marks_typed_next_and_remaining() -> void:
	var glyphs := TypingGlyphLayout.layout("cat", 1, FONT, TAG_FONT_SIZE)
	assert_eq(glyphs.size(), 3, "one entry per letter")
	assert_eq(String(glyphs[0]["ch"]), "c")
	assert_eq(int(glyphs[0]["state"]), TypingGlyphLayout.GlyphState.TYPED)
	assert_eq(String(glyphs[1]["ch"]), "a")
	assert_eq(int(glyphs[1]["state"]), TypingGlyphLayout.GlyphState.NEXT)
	assert_eq(String(glyphs[2]["ch"]), "t")
	assert_eq(int(glyphs[2]["state"]), TypingGlyphLayout.GlyphState.REMAINING)

	var fresh := TypingGlyphLayout.layout("cat", 0, FONT, TAG_FONT_SIZE)
	assert_eq(int(fresh[0]["state"]), TypingGlyphLayout.GlyphState.NEXT,
		"progress 0 marks the first letter NEXT")
	var done := TypingGlyphLayout.layout("cat", 3, FONT, TAG_FONT_SIZE)
	assert_eq(int(done[2]["state"]), TypingGlyphLayout.GlyphState.TYPED,
		"a finished word has no NEXT letter")


func test_layout_is_deterministic_and_centred() -> void:
	var a := TypingGlyphLayout.layout("pew", 1, FONT, TAG_FONT_SIZE)
	var b := TypingGlyphLayout.layout("pew", 1, FONT, TAG_FONT_SIZE)
	assert_eq(a.size(), b.size())
	for i in a.size():
		var ga: Dictionary = a[i]
		var gb: Dictionary = b[i]
		assert_eq(String(ga["ch"]), String(gb["ch"]))
		assert_eq(ga["pos"], gb["pos"], "the same input lays out identically")
		assert_eq(ga["size"], gb["size"])
		assert_eq(int(ga["state"]), int(gb["state"]))
		assert_eq(float(ga["pos"].y), 0.0, "glyphs sit on the baseline")

	var previous := -1.0
	for glyph in a:
		var pos: Vector2 = glyph["pos"]
		assert_gt(pos.x, previous, "advances only move right")
		previous = pos.x
	var span := TypingGlyphLayout.width(a)
	assert_gt(span, 0.0)
	var last: Dictionary = a[a.size() - 1]
	var last_pos: Vector2 = last["pos"]
	var last_size: Vector2 = last["size"]
	assert_almost_eq(span, last_pos.x + last_size.x, 0.001,
		"width is the whole span, so callers can centre the word")
	var centre := 640.0
	var left := centre - span * 0.5
	assert_almost_eq(left + span * 0.5, centre, 0.001, "half the span lands on the centre")
	assert_eq(TypingGlyphLayout.width([]), 0.0, "an empty layout spans nothing")


func test_ticker_shows_locked_word_and_queue_preview() -> void:
	var engine := _engine()
	var ticker := _ticker(engine)
	ticker.set_queue(PackedStringArray(["alpha", "beta", "gamma"]))
	assert_eq(ticker.locked_text(), "", "nothing is locked yet")
	assert_eq(ticker.locked_progress(), 0)
	assert_eq(ticker.queue_preview(), PackedStringArray(["alpha", "beta"]),
		"the preview keeps at most two upcoming words")

	var id := engine.add_target("cat", 1.0)
	assert_gt(id, 0)
	engine.feed("c")
	assert_eq(ticker.locked_text(), "cat")
	assert_eq(ticker.locked_progress(), 1)
	engine.feed("a")
	assert_eq(ticker.locked_progress(), 2, "progress follows the engine")


func test_ticker_clears_when_nothing_locked() -> void:
	var engine := _engine()
	var ticker := _ticker(engine)
	engine.add_target("cat", 1.0)
	engine.feed("c")
	assert_eq(ticker.locked_text(), "cat")
	engine.backspace()
	assert_eq(ticker.locked_text(), "", "releasing the lock clears the ticker")
	assert_eq(ticker.locked_progress(), 0)

	engine.feed("a")
	assert_eq(ticker.locked_text(), "cat", "the retained progress can lock again")
	engine.feed("t")
	assert_eq(ticker.locked_text(), "", "completing the word clears the ticker")

	var other := _engine()
	ticker.bind(other)
	assert_eq(ticker.locked_text(), "", "a rebind starts with no lock")
	engine.add_target("fox", 1.0)
	engine.feed("f")
	assert_eq(ticker.locked_text(), "", "the rebind disconnects the old engine")
	other.add_target("dog", 1.0)
	other.feed("d")
	assert_eq(ticker.locked_text(), "dog")


func test_cues_start_on_letter_mistake_and_word_complete() -> void:
	var engine := _engine()
	var ticker := _ticker(engine)
	var id := engine.add_target("cat", 1.0)
	assert_gt(id, 0)

	engine.feed("c")
	assert_gt(ticker.cue(&"letter"), 0.0, "an accepted letter starts the letter cue")
	ticker.tick(0.2)
	assert_eq(ticker.cue(&"letter"), 0.0)

	engine.feed("z")
	assert_gt(ticker.cue(&"mistake"), 0.0, "a wrong key starts the mistake cue")
	ticker.tick(0.5)
	assert_eq(ticker.cue(&"mistake"), 0.0)

	engine.feed("a")
	assert_eq(ticker.cue(&"word"), 0.0, "the word cue waits for the last letter")
	engine.feed("t")
	assert_gt(ticker.cue(&"word"), 0.0, "completing the word starts the word cue")


func test_cues_expire_after_their_duration() -> void:
	var letter_engine := _engine()
	var letter_ticker := _ticker(letter_engine)
	letter_engine.add_target("cat", 1.0)
	letter_engine.feed("c")
	assert_almost_eq(letter_ticker.cue(&"letter"), 0.12, 0.001)
	letter_ticker.tick(0.12)
	assert_eq(letter_ticker.cue(&"letter"), 0.0, "the letter cue runs out")
	letter_engine.feed("z")
	assert_almost_eq(letter_ticker.cue(&"mistake"), 0.35, 0.001)
	letter_ticker.tick(0.35)
	assert_eq(letter_ticker.cue(&"mistake"), 0.0, "the mistake cue runs out")
	letter_engine.feed("a")
	letter_engine.feed("t")
	assert_almost_eq(letter_ticker.cue(&"word"), 0.4, 0.001)
	letter_ticker.tick(0.4)
	assert_eq(letter_ticker.cue(&"word"), 0.0, "the word cue runs out")
	assert_almost_eq(letter_ticker.cue(&"combo"), 0.9 - 0.4, 0.001,
		"the longer combo cue keeps running")
	letter_ticker.tick(0.5)
	assert_eq(letter_ticker.cue(&"combo"), 0.0, "the combo cue runs out")

	var phrase_engine := _engine()
	var phrase_ticker := _ticker(phrase_engine)
	phrase_engine.add_phrase(PackedStringArray(["ab", "cd"]), 1.0)
	phrase_engine.feed("a")
	phrase_engine.feed("b")
	phrase_engine.feed("c")
	phrase_engine.feed("d")
	assert_almost_eq(phrase_ticker.cue(&"phrase"), 0.8, 0.001)
	phrase_ticker.tick(0.8)
	assert_eq(phrase_ticker.cue(&"phrase"), 0.0, "the phrase cue runs out")


func test_reduced_motion_removes_shake() -> void:
	var engine := _engine()
	var ticker := _ticker(engine)
	engine.add_target("cat", 1.0)
	engine.feed("c")
	engine.feed("z")
	assert_gt(ticker.cue(&"mistake"), 0.0, "the mistake cue is live")
	ticker.tick(0.01)
	assert_gt(absf(ticker.shake_offset()), 0.0, "a mistake shakes the word")

	ticker.reduced_motion = true
	engine.feed("q")
	ticker.tick(0.05)
	assert_eq(ticker.shake_offset(), 0.0, "reduced motion never shakes")
	assert_gt(ticker.cue(&"mistake"), 0.0, "but the cue timer still runs")
	ticker.tick(0.4)
	assert_eq(ticker.cue(&"mistake"), 0.0, "and still expires")


func test_word_tags_dim_untargeted_and_flag_locked() -> void:
	var tags: TypingWordTags = add_child_autofree(TypingWordTags.new())
	tags.set_tag(1, "cat", 1, Vector2(100.0, 100.0))
	tags.set_tag(2, "dog", 0, Vector2(220.0, 100.0))
	assert_eq(tags.tag_count(), 2)
	assert_almost_eq(tags.tag_alpha(1), TypingWordTags.UNTARGETED_ALPHA, 0.001)
	assert_almost_eq(tags.tag_alpha(2), TypingWordTags.UNTARGETED_ALPHA, 0.001)
	assert_false(tags.is_locked_tag(1))

	tags.set_locked(2)
	assert_true(tags.is_locked_tag(2), "the locked tag reports itself")
	assert_false(tags.is_locked_tag(1))
	assert_almost_eq(tags.tag_alpha(2), 1.0, 0.001, "the locked tag is fully opaque")
	assert_almost_eq(tags.tag_alpha(1), TypingWordTags.UNTARGETED_ALPHA, 0.001)

	tags.set_tag(1, "cat", 2, Vector2(110.0, 100.0))
	assert_eq(tags.tag_count(), 2, "updating an id does not add a tag")
	tags.clear_tag(2)
	assert_eq(tags.tag_count(), 1)
	assert_false(tags.is_locked_tag(2), "clearing the locked tag clears the lock")

	for i in 10:
		tags.set_tag(100 + i, "word", 0, Vector2(50.0 + float(i), 200.0))
	assert_eq(tags.tag_count(), TypingWordTags.MAX_TAGS, "the tag list is capped")


func test_text_scale_grows_the_layout() -> void:
	var normal := TypingGlyphLayout.layout("shotty", 2, FONT, TAG_FONT_SIZE, 1.0)
	var big := TypingGlyphLayout.layout("shotty", 2, FONT, TAG_FONT_SIZE, 2.0)
	assert_eq(big.size(), normal.size(), "scaling keeps every letter")
	assert_almost_eq(TypingGlyphLayout.width(big), TypingGlyphLayout.width(normal) * 2.0, 0.01,
		"twice the scale spans twice the width")
	var normal_size: Vector2 = normal[0]["size"]
	var big_size: Vector2 = big[0]["size"]
	assert_almost_eq(big_size.y, normal_size.y * 2.0, 0.01, "and twice the height")
	var half := TypingGlyphLayout.layout("shotty", 2, FONT, TAG_FONT_SIZE, 0.5)
	assert_almost_eq(TypingGlyphLayout.width(half), TypingGlyphLayout.width(normal) * 0.5, 0.01,
		"a smaller scale shrinks the layout")

	var ticker: TypingTicker = add_child_autofree(TypingTicker.new())
	assert_eq(ticker.text_scale, 1.0)
	ticker.text_scale = 1.5
	assert_almost_eq(ticker.text_scale, 1.5, 0.001)
