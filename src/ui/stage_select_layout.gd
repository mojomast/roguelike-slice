class_name StageSelectLayout
extends RefCounted
## Rects for the stage select, in the control's own pixel space.
## Tuned so 1280x720, 1600x900 and 1920x1080 all keep every block on screen.

const CARD_COUNT := 5


static func rects(view: Vector2) -> Dictionary:
	var m := clampf(view.x * 0.018, 14.0, 32.0)
	var header_h := clampf(view.y * 0.064, 36.0, 56.0)
	var footer_h := clampf(view.y * 0.048, 32.0, 44.0)
	var gap := clampf(view.x * 0.008, 8.0, 14.0)
	var header := Rect2(m, m, view.x - m * 2.0, header_h)
	var footer := Rect2(m, view.y - m - footer_h, view.x - m * 2.0, footer_h)
	var body_y := header.end.y + gap
	var body_h := maxf(40.0, footer.position.y - gap - body_y)
	var cards_w := clampf(view.x * 0.30, 292.0, 440.0)
	var cards_col := Rect2(m, body_y, cards_w, body_h)
	var detail_x := cards_col.end.x + gap
	var detail := Rect2(detail_x, body_y, maxf(40.0, header.end.x - detail_x), body_h)
	var card_gap := 8.0
	var card_h := (body_h - card_gap * float(CARD_COUNT - 1)) / float(CARD_COUNT)
	var cards: Array[Rect2] = []
	for i in CARD_COUNT:
		cards.append(Rect2(cards_col.position + Vector2(0.0, float(i) * (card_h + card_gap)), Vector2(cards_w, card_h)))
	var pad := 12.0
	var inner := detail.grow(-pad)
	var preview_h := minf(inner.size.y * 0.42, inner.size.x * 9.0 / 16.0)
	var preview := Rect2(inner.position, Vector2(inner.size.x, preview_h))
	var text_y := preview.end.y + 8.0
	var text_h := maxf(20.0, inner.end.y - text_y)
	var weights: Array[float] = [0.16, 0.18, 0.10, 0.20, 0.22, 0.14]
	var names: Array[String] = ["region", "flavor", "threat", "hazards", "boss", "enemies"]
	var y := text_y
	var heading_x := header.position.x + 150.0
	var out := {
		"header": header,
		"footer": footer,
		"detail": detail,
		"preview": preview,
		"cards": cards,
		"back": Rect2(header.position.x, header.position.y + 2.0, 132.0, maxf(24.0, header.size.y - 4.0)),
		"difficulty": Rect2(header.end.x - 250.0, header.position.y, 250.0, header.size.y),
		"heading": Rect2(heading_x, header.position.y, maxf(80.0, header.end.x - 270.0 - heading_x), header.size.y),
		"hint": Rect2(footer.position.x, footer.position.y, maxf(40.0, footer.size.x - 236.0), footer.size.y),
		"launch": Rect2(footer.end.x - 220.0, footer.position.y + 2.0, 220.0, maxf(24.0, footer.size.y - 4.0)),
	}
	for i in names.size():
		var h := text_h * weights[i]
		out[names[i]] = Rect2(inner.position.x, y, inner.size.x, h)
		y += h
	return out
