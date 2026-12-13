extends GutTest
## FUS-4: the Fusion Codex widens its grid past 30 recipes so cards stay
## readable, while keeping the original six-column layout for 30 or fewer.

const VIEW := CodexPanel.VIEW


func _synthetic(count: int) -> Array[FusionRecipeDef]:
	var out: Array[FusionRecipeDef] = []
	for i in count:
		var r := FusionRecipeDef.new()
		r.id = StringName("synthetic_%d" % i)
		r.display_name = "SYNTH %d" % i
		r.tagline = "Synthetic card %d." % i
		r.requires = PackedStringArray(["arc", "split"])
		out.append(r)
	return out


func _assert_readable_and_on_screen(rects: Array[Rect2]) -> void:
	for i in rects.size():
		var r := rects[i]
		assert_gt(r.size.y, 100.0, "card %d stays above 100 px tall" % i)
		assert_gt(r.size.x, 0.0, "card %d has width" % i)
		assert_gte(r.position.x, 0.0, "card %d starts on screen horizontally" % i)
		assert_gte(r.position.y, 0.0, "card %d starts on screen vertically" % i)
		assert_lte(r.end.x, VIEW.x + 0.01, "card %d ends on screen horizontally" % i)
		assert_lte(r.end.y, VIEW.y + 0.01, "card %d ends on screen vertically" % i)


func test_codex_fits_up_to_40_recipes() -> void:
	var codex: CodexPanel = add_child_autofree(CodexPanel.new())
	assert_eq(CodexPanel.columns_for(31), CodexPanel.COLUMNS_MID, "31 recipes widen to seven columns")
	assert_eq(CodexPanel.columns_for(35), CodexPanel.COLUMNS_MID, "35 recipes still use seven columns")
	assert_eq(CodexPanel.columns_for(36), CodexPanel.COLUMNS_MAX, "36 recipes widen to eight columns")
	assert_eq(CodexPanel.columns_for(40), CodexPanel.COLUMNS_MAX, "40 recipes use eight columns")
	for count in range(31, 41):
		var rects := codex.card_rects(_synthetic(count), VIEW)
		assert_eq(rects.size(), count, "one card per recipe at %d" % count)
		_assert_readable_and_on_screen(rects)
	var forty := codex.card_rects(_synthetic(40), VIEW)
	assert_eq(forty.size(), 40)
	_assert_readable_and_on_screen(forty)


func test_codex_unchanged_for_30_recipes() -> void:
	var codex: CodexPanel = add_child_autofree(CodexPanel.new())
	assert_eq(CodexPanel.columns_for(30), CodexPanel.COLUMNS, "30 recipes keep six columns")
	var recipes := _synthetic(30)
	var rects := codex.card_rects(recipes, VIEW)
	assert_eq(rects.size(), 30)
	var cols := CodexPanel.COLUMNS
	var rows := ceili(float(recipes.size()) / cols)
	var expected := Vector2((VIEW.x - CodexPanel.MARGIN * 2.0 - CodexPanel.GAP * (cols - 1)) / cols,
		(VIEW.y - CodexPanel.TOP - CodexPanel.BOTTOM - CodexPanel.GAP * (rows - 1)) / rows)
	for i in rects.size():
		var col := i % cols
		var row := floori(float(i) / cols)
		var want := Rect2(Vector2(CodexPanel.MARGIN + col * (expected.x + CodexPanel.GAP),
			CodexPanel.TOP + row * (expected.y + CodexPanel.GAP)), expected)
		assert_almost_eq(rects[i].position.x, want.position.x, 0.01, "card %d keeps its column" % i)
		assert_almost_eq(rects[i].position.y, want.position.y, 0.01, "card %d keeps its row" % i)
		assert_almost_eq(rects[i].size.x, want.size.x, 0.01, "card %d keeps its width" % i)
		assert_almost_eq(rects[i].size.y, want.size.y, 0.01, "card %d keeps its height" % i)
	_assert_readable_and_on_screen(rects)
