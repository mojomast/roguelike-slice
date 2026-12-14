extends GutTest
## Regression: the Scrap Shop card body (description + price line) used to
## collapse to an empty box because the autowrap label had no width or height
## of its own inside the card column. Lay a real card out and check the body
## label has room and shows several lines.

const TROPHY_CASE := "res://data/upgrades/trophy_case.tres"


func _laid_out_card(blurb: String) -> Label:
	var panel := RunMetaPanel.new()
	add_child_autofree(panel)
	var row := HBoxContainer.new()
	row.size = Vector2(1200, 400)
	add_child_autofree(row)
	var card: Button = panel._card(0, "Trophy Case", "uncommon", blurb, Color.WHITE, true)
	row.add_child(card)
	return card.get_child(0).get_child(2) as Label


func test_shop_card_body_has_room() -> void:
	var def: UpgradeDef = load(TROPHY_CASE) as UpgradeDef
	var copy := _laid_out_card(RunMetaPanel.shop_card_blurb(def, 20, true))
	await wait_frames(3)
	assert_gte(copy.size.x, RunMetaPanel.CARD_COPY_MIN_W, "the body spans the card width")
	assert_gt(copy.size.y, 60.0, "the body has vertical room for the description and price")


func test_shop_card_body_shows_description_and_price_lines() -> void:
	var def: UpgradeDef = load(TROPHY_CASE) as UpgradeDef
	var copy := _laid_out_card(RunMetaPanel.shop_card_blurb(def, 20, true))
	await wait_frames(3)
	assert_gte(copy.get_visible_line_count(), 3,
		"description wraps onto visible lines and the price line is shown")
	assert_eq(copy.get_visible_line_count(), copy.get_line_count(),
		"a normal description is not clipped")
