class_name StageSelectLayout
extends RefCounted
## Rects for the stage select, in the control's own pixel space.
## Tuned so 1280x720, 1600x900 and 1920x1080 all keep every block on screen.
## The detail panel is tabbed (briefing, recon, boss) so the copy never scrolls.

const CARD_COUNT := 5
const RECON_ROWS := 4
const HAZARD_ROWS := 3


static func rects(view: Vector2) -> Dictionary:
	var m := clampf(view.x * 0.018, 14.0, 32.0)
	var header_h := clampf(view.y * 0.064, 36.0, 56.0)
	var footer_h := clampf(view.y * 0.048, 32.0, 44.0)
	var gap := clampf(view.x * 0.008, 8.0, 14.0)
	var header := Rect2(m, m, view.x - m * 2.0, header_h)
	var footer := Rect2(m, view.y - m - footer_h, view.x - m * 2.0, footer_h)
	var body_y := header.end.y + gap
	var body_h := maxf(40.0, footer.position.y - gap - body_y)
	var cards_w := clampf(view.x * 0.28, 268.0, 400.0)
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
	var preview_h := minf(inner.size.y * 0.28, inner.size.x * 9.0 / 16.0)
	var preview := Rect2(inner.position, Vector2(inner.size.x, preview_h))
	var tab_y := preview.end.y + 8.0
	var tab_h := clampf(view.y * 0.04, 26.0, 34.0)
	var tabs := Rect2(inner.position.x, tab_y, inner.size.x, tab_h)
	var content_y := tabs.end.y + 8.0
	var content := Rect2(inner.position.x, content_y, inner.size.x, maxf(40.0, inner.end.y - content_y))
	var heading_x := header.position.x + 150.0
	var out := {
		"header": header,
		"footer": footer,
		"detail": detail,
		"preview": preview,
		"cards": cards,
		"tabs": tabs,
		"content": content,
		"back": Rect2(header.position.x, header.position.y + 2.0, 132.0, maxf(24.0, header.size.y - 4.0)),
		"difficulty": Rect2(header.end.x - 270.0, header.position.y, 250.0, header.size.y),
		"heading": Rect2(heading_x, header.position.y, maxf(80.0, header.end.x - 290.0 - heading_x), header.size.y),
		"hint": Rect2(footer.position.x, footer.position.y, maxf(40.0, footer.size.x - 236.0), footer.size.y),
		"launch": Rect2(footer.end.x - 220.0, footer.position.y + 2.0, 220.0, maxf(24.0, footer.size.y - 4.0)),
	}
	_briefing(out, content)
	_recon(out, content)
	_boss(out, content)
	return out


static func _briefing(out: Dictionary, content: Rect2) -> void:
	var y := content.position.y
	var tag_h := content.size.y * 0.12
	var text_h := content.size.y * 0.42
	var threat_h := content.size.y * 0.14
	var stats_h := maxf(20.0, content.end.y - (y + tag_h + text_h + threat_h))
	out["brief_tag"] = Rect2(content.position.x, y, content.size.x, tag_h)
	y += tag_h
	out["brief_body"] = Rect2(content.position.x, y, content.size.x, text_h)
	y += text_h
	out["brief_threat"] = Rect2(content.position.x, y, content.size.x, threat_h)
	y += threat_h
	out["brief_stats"] = Rect2(content.position.x, y, content.size.x, stats_h)


static func _recon(out: Dictionary, content: Rect2) -> void:
	var rows_h := content.size.y * 0.64
	var row_gap := 4.0
	var row_h := (rows_h - row_gap * float(RECON_ROWS - 1)) / float(RECON_ROWS)
	var rows: Array[Rect2] = []
	for i in RECON_ROWS:
		rows.append(Rect2(content.position.x, content.position.y + float(i) * (row_h + row_gap), content.size.x, row_h))
	out["recon_rows"] = rows
	var hazard_y := content.position.y + rows_h + 6.0
	var hazard_h := maxf(16.0, (content.end.y - hazard_y - row_gap * float(HAZARD_ROWS - 1)) / float(HAZARD_ROWS))
	var hazards: Array[Rect2] = []
	for i in HAZARD_ROWS:
		hazards.append(Rect2(content.position.x, hazard_y + float(i) * (hazard_h + row_gap), content.size.x, hazard_h))
	out["hazard_rows"] = hazards


static func _boss(out: Dictionary, content: Rect2) -> void:
	var portrait_w := minf(content.size.y * 0.92, content.size.x * 0.34)
	out["boss_portrait"] = Rect2(content.position, Vector2(portrait_w, content.size.y))
	var copy_x := content.position.x + portrait_w + 12.0
	out["boss_copy"] = Rect2(copy_x, content.position.y, maxf(40.0, content.end.x - copy_x), content.size.y)
