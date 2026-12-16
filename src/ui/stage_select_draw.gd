class_name StageSelectDraw
extends RefCounted
## Paint for the stage select. Cards, meters, recon sprites, and the
## classified lock all draw here. Sprite frames use the level art set's
## strip, advanced with SkinnedSprite.frame_at so the UI matches in-game.

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")
const BODY_FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const CYAN := LaunchLogo.ICE
const MAGENTA := LaunchLogo.ROSE
const GOLD := Color(1.0, 0.82, 0.24)
const INK := Color("080c1b")

static var _thumbs: Dictionary = {}


static func thumb(card: StageDossier) -> Texture2D:
	if card == null:
		return null
	if _thumbs.has(card.level_id):
		return _thumbs[card.level_id] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(card.preview_path):
		tex = load(card.preview_path) as Texture2D
	_thumbs[card.level_id] = tex
	return tex


static func paint(canvas: CanvasItem, view: Vector2, time: float, stars: PackedVector2Array,
		layout: Dictionary, dossiers: Array[StageDossier], index: int, deny: float) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, view), INK)
	if index >= 0 and index < dossiers.size() and dossiers[index].selectable:
		var sky := thumb(dossiers[index])
		if sky != null:
			canvas.draw_texture_rect(sky, Rect2(Vector2.ZERO, view), false, Color(1, 1, 1, 0.24))
	if Settings.reduced_motion():
		time = 0.0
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
		_card(canvas, cards[i] as Rect2, dossiers, i, index, time)
	_panel(canvas, _rect(layout, "detail"))
	_panel(canvas, _rect(layout, "header"))
	_panel(canvas, _rect(layout, "footer"))
	if deny > 0.0 and index < dossiers.size() and not dossiers[index].selectable:
		canvas.draw_rect(_rect(layout, "launch"), Color(1.0, 0.25, 0.35, deny), false, 3.0)


static func overlay(canvas: CanvasItem, card: StageDossier, layout: Dictionary, tab: int, time: float) -> void:
	if card == null:
		return
	if card.selectable:
		if tab == 0:
			_threat(canvas, _rect(layout, "brief_threat"), card, time)
			_stats(canvas, _rect(layout, "brief_stats"), card)
		elif tab == 1:
			_recon(canvas, layout, card, time)
		else:
			_boss_art(canvas, _rect(layout, "boss_portrait"), card, time)
			_phases(canvas, _rect(layout, "boss_copy"), card)
	else:
		_classified(canvas, _rect(layout, "preview"), _rect(layout, "content"), time)


static func _rect(layout: Dictionary, key: String) -> Rect2:
	return layout.get(key, Rect2()) as Rect2


static func _panel(canvas: CanvasItem, rect: Rect2) -> void:
	if rect.size.x < 4.0:
		return
	canvas.draw_rect(rect, Color(INK, 0.94))
	canvas.draw_rect(rect.grow(-1), Color("405678"), false, 1.0)
	canvas.draw_rect(Rect2(rect.position + Vector2(12, 0), Vector2(60, 2)), CYAN)


static func _card(canvas: CanvasItem, rect: Rect2, dossiers: Array[StageDossier], index: int,
		selected_index: int, time: float) -> void:
	if index >= dossiers.size():
		return
	var card := dossiers[index]
	var selected := index == selected_index
	var pulse := 0.55 + 0.45 * absf(sin(time * 3.4))
	var border := card.accent if card.selectable else Color(0.35, 0.32, 0.45)
	if selected:
		canvas.draw_rect(rect.grow(3), Color(card.accent, 0.18 * pulse))
	canvas.draw_rect(rect, Color(0.03, 0.035, 0.07, 0.94))
	if selected:
		canvas.draw_rect(Rect2(rect.position, Vector2(4, rect.size.y)), CYAN)
		canvas.draw_rect(rect, Color(CYAN, 0.9), false, 2.0)
		_scanlines(canvas, rect, time, card.accent)
	else:
		canvas.draw_rect(rect, Color(border, 0.45), false, 1.0)
	var thumb_w := maxf(8.0, (rect.size.y - 16.0) * 16.0 / 9.0)
	var shot := Rect2(rect.position + Vector2(8, 8), Vector2(thumb_w, rect.size.y - 16.0))
	var tex := thumb(card)
	if tex != null:
		var tint := Color(0.28, 0.22, 0.36) if not card.selectable else Color.WHITE
		canvas.draw_texture_rect(tex, shot, false, tint)
	else:
		canvas.draw_rect(shot, Color(card.accent, 0.22) if card.selectable else Color(0.08, 0.06, 0.12))
	canvas.draw_rect(shot, Color(CYAN, 0.7 if selected else 0.3), false, 1.0)
	if not card.selectable:
		_redact_bars(canvas, shot, 3, time)
	var text_x := shot.end.x + 10.0
	var text_w := maxf(20.0, rect.end.x - 8.0 - text_x)
	var title := card.region_name if card.selectable else "CLASSIFIED"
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


static func _scanlines(canvas: CanvasItem, rect: Rect2, time: float, accent: Color) -> void:
	var span := maxf(rect.size.y - 8.0, 1.0)
	for i in 3:
		var yy := rect.position.y + 4.0 + fmod(time * 28.0 + float(i) * span / 3.0, span)
		canvas.draw_line(Vector2(rect.position.x + 4.0, yy), Vector2(rect.end.x - 4.0, yy), Color(accent, 0.28), 1.0)


static func _threat(canvas: CanvasItem, rect: Rect2, card: StageDossier, time: float) -> void:
	canvas.draw_string(BODY_FONT, rect.position + Vector2(0, 14), "THREAT", HORIZONTAL_ALIGNMENT_LEFT, 80, 12, GOLD)
	var bar := Rect2(rect.position + Vector2(78, 4), Vector2(maxf(40.0, rect.size.x - 200.0), 12))
	var gap := 4.0
	var seg_w := (bar.size.x - gap * 4.0) / 5.0
	for i in 5:
		var seg := Rect2(bar.position + Vector2(float(i) * (seg_w + gap), 0), Vector2(seg_w, bar.size.y))
		var on := i < card.threat_pips
		var glow := 0.75 + 0.25 * absf(sin(time * 3.0 + float(i)))
		canvas.draw_rect(seg, Color(card.accent, glow) if on else Color(1, 1, 1, 0.08))
		canvas.draw_rect(seg, Color(CYAN, 0.45 if on else 0.15), false, 1.0)
	canvas.draw_string(DISPLAY_FONT, Vector2(bar.end.x + 10.0, rect.position.y + 16.0), card.threat_label,
		HORIZONTAL_ALIGNMENT_LEFT, 110, 14, GOLD)


static func _stats(canvas: CanvasItem, rect: Rect2, card: StageDossier) -> void:
	var labels: PackedStringArray = PackedStringArray(["DENSITY", "BOSS", "LENGTH"])
	var values: Array[float] = [card.density, card.boss_rank, card.route_rank]
	var readouts: PackedStringArray = PackedStringArray([card.density_label, card.boss_rank_label, card.route_label])
	var row_h := rect.size.y / 3.0
	for i in 3:
		var row := Rect2(rect.position + Vector2(0, row_h * float(i)), Vector2(rect.size.x, row_h))
		canvas.draw_string(BODY_FONT, row.position + Vector2(0, row_h * 0.72), labels[i],
			HORIZONTAL_ALIGNMENT_LEFT, 90, 12, Color(0.7, 0.78, 0.9))
		var track := Rect2(row.position + Vector2(96, row_h * 0.32), Vector2(maxf(30.0, row.size.x - 210.0), maxf(6.0, row_h * 0.36)))
		canvas.draw_rect(track, Color(1, 1, 1, 0.08))
		canvas.draw_rect(Rect2(track.position, Vector2(track.size.x * values[i], track.size.y)), Color(card.accent, 0.9))
		canvas.draw_string(BODY_FONT, Vector2(track.end.x + 8.0, row.position.y + row_h * 0.72), readouts[i],
			HORIZONTAL_ALIGNMENT_LEFT, 100, 12, CYAN)


static func _recon(canvas: CanvasItem, layout: Dictionary, card: StageDossier, time: float) -> void:
	var rows: Array = layout.get("recon_rows", [])
	for i in rows.size():
		var row: Rect2 = rows[i]
		var slot := Rect2(row.position, Vector2(row.size.y, row.size.y)).grow(-3)
		canvas.draw_rect(slot, Color(card.accent, 0.12))
		canvas.draw_rect(slot, Color(card.accent, 0.55), false, 1.0)
		if i < card.recon.size():
			_sprite(canvas, card.art, card.recon[i].sprite_key, slot, time, Color.WHITE)
	var hazards: Array = layout.get("hazard_rows", [])
	for i in hazards.size():
		if i >= card.hazard_notes.size():
			break
		var row: Rect2 = hazards[i]
		var slot := Rect2(row.position, Vector2(minf(row.size.y, 36.0), row.size.y)).grow(-2)
		canvas.draw_rect(slot, Color(GOLD, 0.1))
		var key := card.hazard_notes[i].sprite_key
		if key != "":
			_sprite(canvas, card.art, key, slot, time, Color.WHITE)
		else:
			canvas.draw_string(DISPLAY_FONT, slot.position + Vector2(0, slot.size.y * 0.72), "!",
				HORIZONTAL_ALIGNMENT_CENTER, slot.size.x, 14, GOLD)


static func _boss_art(canvas: CanvasItem, rect: Rect2, card: StageDossier, time: float) -> void:
	var slot := rect.grow(-8)
	canvas.draw_rect(slot, Color(card.accent, 0.08))
	canvas.draw_rect(slot, Color(card.accent, 0.7), false, 1.5)
	_corners(canvas, slot, card.accent, 16.0)
	_sprite(canvas, card.art, card.boss_sprite, slot.grow(-10), time, Color.WHITE)
	var scan_y := slot.position.y + fmod(time * 36.0, slot.size.y)
	canvas.draw_line(Vector2(slot.position.x, scan_y), Vector2(slot.end.x, scan_y), Color(CYAN, 0.35), 1.0)


static func _phases(canvas: CanvasItem, rect: Rect2, card: StageDossier) -> void:
	var y := rect.position.y + rect.size.y * 0.42
	var x := rect.position.x
	for phase in card.phases:
		var width := DISPLAY_FONT.get_string_size(phase, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.0
		if x + width > rect.end.x:
			x = rect.position.x
			y += 24.0
		if y > rect.end.y - 36.0:
			break
		var chip := Rect2(x, y, width, 20)
		canvas.draw_rect(chip, Color(card.accent, 0.18))
		canvas.draw_rect(chip, Color(CYAN, 0.7), false, 1.0)
		canvas.draw_string(BODY_FONT, chip.position + Vector2(8, 14), phase, HORIZONTAL_ALIGNMENT_LEFT, width - 10.0, 12, CYAN)
		x += width + 6.0


static func _classified(canvas: CanvasItem, preview: Rect2, content: Rect2, time: float) -> void:
	_redact_bars(canvas, preview, 6, time)
	_redact_bars(canvas, content, 5, time + 1.3)
	var center := preview.position + preview.size * 0.5
	canvas.draw_set_transform(center, -0.18, Vector2.ONE)
	var stamp := Rect2(-150, -18, 300, 36)
	canvas.draw_rect(stamp, Color(0.55, 0.05, 0.16, 0.82))
	canvas.draw_rect(stamp, Color(1.0, 0.35, 0.45, 0.95), false, 2.0)
	canvas.draw_string(DISPLAY_FONT, Vector2(-150, 8), "CLASSIFIED", HORIZONTAL_ALIGNMENT_CENTER, 300, 22, Color(1, 0.82, 0.84))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _redact_bars(canvas: CanvasItem, rect: Rect2, count: int, time: float) -> void:
	if rect.size.y < 8.0:
		return
	for i in count:
		var wobble := sin(time * 9.0 + float(i) * 1.7) * 6.0
		var yy := rect.position.y + rect.size.y * (float(i) + 0.5) / float(count)
		var bar := Rect2(rect.position.x + 8.0 + wobble, yy, maxf(12.0, rect.size.x * 0.55), 7.0)
		canvas.draw_rect(bar, Color(0.02, 0.02, 0.04, 0.82))


static func _sprite(canvas: CanvasItem, art: SkinDef, key: String, slot: Rect2, time: float, tint: Color) -> void:
	if art == null or key == "" or slot.size.x < 4.0:
		return
	var entry := art.lookup(key)
	if entry.is_empty():
		return
	var tex: Texture2D = entry.get("texture") as Texture2D
	var frame_size: Vector2 = entry.get("frame_size", Vector2.ZERO)
	if tex == null or frame_size.x < 1.0 or frame_size.y < 1.0:
		return
	var frame := SkinnedSprite.frame_at(entry, time, 0, false)
	var aspect := frame_size.x / frame_size.y
	var dw := slot.size.x
	var dh := dw / aspect
	if dh > slot.size.y:
		dh = slot.size.y
		dw = dh * aspect
	var dest := Rect2(slot.position + (slot.size - Vector2(dw, dh)) * 0.5, Vector2(dw, dh))
	var src := Rect2(Vector2(frame_size.x * float(frame), 0), frame_size)
	canvas.draw_texture_rect_region(tex, dest, src, tint)


static func _corners(canvas: CanvasItem, rect: Rect2, color: Color, length: float) -> void:
	var a := rect.position
	var b := rect.end
	var reach := minf(length, minf(rect.size.x, rect.size.y) * 0.4)
	canvas.draw_line(a, a + Vector2(reach, 0), color, 2.0)
	canvas.draw_line(a, a + Vector2(0, reach), color, 2.0)
	canvas.draw_line(Vector2(b.x, a.y), Vector2(b.x - reach, a.y), color, 2.0)
	canvas.draw_line(Vector2(b.x, a.y), Vector2(b.x, a.y + reach), color, 2.0)
	canvas.draw_line(Vector2(a.x, b.y), Vector2(a.x + reach, b.y), color, 2.0)
	canvas.draw_line(Vector2(a.x, b.y), Vector2(a.x, b.y - reach), color, 2.0)
	canvas.draw_line(b, b - Vector2(reach, 0), color, 2.0)
	canvas.draw_line(b, b - Vector2(0, reach), color, 2.0)


static func _fit_px(font: Font, text: String, width: float, max_px: int) -> int:
	var px := max_px
	while px > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	return px
