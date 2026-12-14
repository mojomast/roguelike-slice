class_name StageSelectDraw
extends RefCounted
## Paint for StageSelectScreen. Called only from that control's _draw.

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const CYAN := Color(0.45, 1.0, 1.05)
const MAGENTA := Color(1.0, 0.38, 0.78)
const GOLD := Color(1.0, 0.82, 0.24)
const INK := Color(0.03, 0.02, 0.07, 0.94)

static var _thumbs: Dictionary = {}


static func thumb(card: StageDossier) -> Texture2D:
	if _thumbs.has(card.level_id):
		return _thumbs[card.level_id] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(card.preview_path):
		tex = load(card.preview_path) as Texture2D
	_thumbs[card.level_id] = tex
	return tex


static func paint(canvas: CanvasItem, view: Vector2, time: float, stars: PackedVector2Array,
		layout: Dictionary, dossiers: Array[StageDossier], index: int, deny: float) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, view), Color(0.015, 0.01, 0.04))
	canvas.draw_rect(Rect2(0, 0, view.x, view.y * 0.72), Color(0.07, 0.02, 0.12, 0.55))
	for i in stars.size():
		var s := stars[i]
		var tw := 0.35 + 0.65 * absf(sin(time * 1.7 + float(i)))
		canvas.draw_rect(Rect2(s.x * view.x, s.y * view.y * 0.7, 2, 2), Color(1, 1, 1, 0.18 * tw))
	var horizon := view.y * 0.82
	for i in 7:
		var yy := horizon + float(i) * 10.0 + fmod(time * 18.0, 10.0)
		if yy < view.y:
			canvas.draw_line(Vector2(0, yy), Vector2(view.x, yy), Color(MAGENTA, 0.08 + float(i) * 0.015), 1.0)
	var cards: Array = layout.get("cards", [])
	for i in cards.size():
		var rect: Rect2 = cards[i]
		_card(canvas, rect, dossiers, i, index, time)
	_panel(canvas, _rect(layout, "detail"))
	_panel(canvas, _rect(layout, "header"))
	_panel(canvas, _rect(layout, "footer"))
	if deny > 0.0 and index < dossiers.size() and not dossiers[index].selectable:
		canvas.draw_rect(_rect(layout, "launch"), Color(1.0, 0.25, 0.35, deny), false, 3.0)


static func _rect(layout: Dictionary, key: String) -> Rect2:
	return layout.get(key, Rect2()) as Rect2


static func _panel(canvas: CanvasItem, rect: Rect2) -> void:
	if rect.size.x < 4.0:
		return
	canvas.draw_rect(rect, Color(INK, 0.88))
	canvas.draw_rect(rect.grow(-1), Color(CYAN, 0.55), false, 1.5)
	canvas.draw_rect(Rect2(rect.position + Vector2(3, 2), rect.size), Color(MAGENTA, 0.18), false, 1.0)
	_corners(canvas, rect, CYAN, 14.0)


static func _card(canvas: CanvasItem, rect: Rect2, dossiers: Array[StageDossier], index: int,
		selected_index: int, time: float) -> void:
	if index >= dossiers.size():
		return
	var card := dossiers[index]
	var selected := index == selected_index
	var pulse := 0.55 + 0.45 * absf(sin(time * 3.4))
	canvas.draw_rect(rect, Color(0.03, 0.035, 0.07, 0.94))
	var border := card.accent if card.selectable else Color(0.35, 0.32, 0.45)
	if selected:
		canvas.draw_rect(rect.grow(2), Color(MAGENTA, 0.45 * pulse), false, 2.0)
		canvas.draw_rect(rect, Color(CYAN, 0.9), false, 2.0)
	else:
		canvas.draw_rect(rect, Color(border, 0.45), false, 1.0)
	var thumb_w := maxf(8.0, (rect.size.y - 16.0) * 16.0 / 9.0)
	var thumb := Rect2(rect.position + Vector2(8, 8), Vector2(thumb_w, rect.size.y - 16.0))
	var tex := thumb(card)
	if tex != null:
		var tint := Color(0.28, 0.22, 0.36) if not card.selectable else Color.WHITE
		canvas.draw_texture_rect(tex, thumb, false, tint)
	else:
		var fill := Color(card.accent, 0.22) if card.selectable else Color(0.08, 0.06, 0.12)
		canvas.draw_rect(thumb, fill)
	canvas.draw_rect(thumb, Color(CYAN, 0.7 if selected else 0.3), false, 1.0)
	if not card.selectable:
		canvas.draw_string(DISPLAY_FONT, thumb.position + Vector2(0, thumb.size.y * 0.62), "???",
			HORIZONTAL_ALIGNMENT_CENTER, thumb.size.x, 22, Color(GOLD, 0.9))
	var text_x := thumb.end.x + 10.0
	var text_w := maxf(20.0, rect.end.x - 8.0 - text_x)
	var title := card.region_name if card.selectable else "???"
	var title_px := _fit_px(DISPLAY_FONT, title, text_w, 16)
	canvas.draw_string(DISPLAY_FONT, Vector2(text_x, rect.position.y + 22.0), "%02d" % card.stage_number,
		HORIZONTAL_ALIGNMENT_LEFT, text_w, 12, GOLD)
	canvas.draw_string(DISPLAY_FONT, Vector2(text_x, rect.position.y + 42.0), title,
		HORIZONTAL_ALIGNMENT_LEFT, text_w, title_px, CYAN if card.selectable else Color(0.55, 0.55, 0.65))
	var sub := card.threat_label if card.selectable else "LOCKED"
	canvas.draw_string(BODY_FONT, Vector2(text_x, rect.position.y + rect.size.y - 16.0), sub,
		HORIZONTAL_ALIGNMENT_LEFT, text_w, 13, GOLD if card.selectable else Color(MAGENTA, 0.85))
	if selected:
		_corners(canvas, rect, GOLD, 10.0)


static func _corners(canvas: CanvasItem, rect: Rect2, color: Color, length: float) -> void:
	var a := rect.position
	var b := rect.end
	canvas.draw_line(a, a + Vector2(length, 0), color, 2.0)
	canvas.draw_line(a, a + Vector2(0, length), color, 2.0)
	canvas.draw_line(Vector2(b.x, a.y), Vector2(b.x - length, a.y), color, 2.0)
	canvas.draw_line(Vector2(b.x, a.y), Vector2(b.x, a.y + length), color, 2.0)
	canvas.draw_line(Vector2(a.x, b.y), Vector2(a.x + length, b.y), color, 2.0)
	canvas.draw_line(Vector2(a.x, b.y), Vector2(a.x, b.y - length), color, 2.0)
	canvas.draw_line(b, b - Vector2(length, 0), color, 2.0)
	canvas.draw_line(b, b - Vector2(0, length), color, 2.0)


static func _fit_px(font: Font, text: String, width: float, max_px: int) -> int:
	var px := max_px
	while px > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px
