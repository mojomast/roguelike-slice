class_name HudSlots
extends RefCounted
## Pure layout for the Gradius power meter. Every level's bar is a 768x64
## strip whose six slots share one registration (see assets/level4/ui_hud
## NOTES: centres 89.6 + i * 117.76, cell 106.24 x 40.96). The icon and the
## label are packed as one group, centred in the inner plate, so they sit in
## the painted frame instead of on its slanted border.

const ART_SIZE := Vector2(768.0, 64.0)
const SLOT_COUNT := 6
const FIRST_CENTER := 89.6
const PITCH := 117.76
const CENTER_Y := 32.0
const SLOT_OUTER := Vector2(106.24, 40.96)
## Inner plate, clear of the ink slant on each side of the cell. Narrower
## than the painted outer so a lit slot's trapezoid frame does not cut the
## last letter (the level-4 missile cell is the tight one).
const SLOT_CONTENT := Vector2(72.0, 24.0)
const MIN_FONT := 7
const MAX_FONT := 13
const ICON_MIN := 8.0
const ICON_GAP := 3.0


static func outer_rects(bar: Rect2, count: int, registered: bool) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if count <= 0 or bar.size.x <= 0.0 or bar.size.y <= 0.0:
		return rects
	if registered and count == SLOT_COUNT:
		var scale := Vector2(bar.size.x / ART_SIZE.x, bar.size.y / ART_SIZE.y)
		var outer := SLOT_OUTER * scale
		for i in count:
			var center := Vector2(
				bar.position.x + (FIRST_CENTER + PITCH * float(i)) * scale.x,
				bar.position.y + CENTER_Y * scale.y)
			rects.append(Rect2(center - outer * 0.5, outer))
		return rects
	var gap := minf(6.0, bar.size.x * 0.015)
	var box_w := (bar.size.x - gap * float(maxi(count - 1, 0))) / float(count)
	for i in count:
		rects.append(Rect2(bar.position + Vector2(float(i) * (box_w + gap), 0.0), Vector2(box_w, bar.size.y)))
	return rects


static func content_rects(bar: Rect2, count: int, registered: bool) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var outers := outer_rects(bar, count, registered)
	var use_art := registered and count == SLOT_COUNT
	var scale := Vector2(bar.size.x / ART_SIZE.x, bar.size.y / ART_SIZE.y)
	var content_size := SLOT_CONTENT * scale
	for outer in outers:
		if use_art:
			rects.append(Rect2(outer.get_center() - content_size * 0.5, content_size))
		else:
			var inset_x := outer.size.x * 0.1
			var inset_y := outer.size.y * 0.16
			rects.append(outer.grow_individual(-inset_x, -inset_y, -inset_x, -inset_y))
	return rects


## Union of the slot content rects. Its centre matches the bar when the art
## registration is centred, which the six-slot strip is.
static func container_rect(rects: Array[Rect2]) -> Rect2:
	if rects.is_empty():
		return Rect2()
	var merged := rects[0]
	for i in range(1, rects.size()):
		merged = merged.merge(rects[i])
	return merged


## Icon and label centred inside `content`. `shown` is the string to draw; a
## name that cannot fit at the minimum size is ellipsized rather than drawn
## through the frame. The text rect's width is the measured advance.
static func item_layout(content: Rect2, label: String, font: Font, has_icon: bool) -> Dictionary:
	var empty := {
		"icon": Rect2(),
		"text": Rect2(),
		"font_size": MIN_FONT,
		"baseline": content.get_center().y,
		"shown": "",
	}
	if font == null or label == "" or content.size.x < 4.0 or content.size.y < 4.0:
		return empty
	var max_fs := int(clampi(int(floor(content.size.y * 0.72)), MIN_FONT, MAX_FONT))
	var chosen := MIN_FONT
	var icon_side := 0.0
	var shown := label
	var text_w := 0.0
	var found := false
	# Prefer the icon, but drop it before cutting a name that fits on its own.
	# A clipped last letter reads as a broken slot; a missing icon does not.
	var try_icon := has_icon
	while true:
		for fs in range(max_fs, MIN_FONT - 1, -1):
			var side := _icon_side(content, font, label, fs, try_icon)
			if try_icon and side <= 0.0:
				break
			var room := content.size.x - side - (ICON_GAP if side > 0.0 else 0.0)
			var full_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if full_w <= room + 0.01:
				chosen = fs
				icon_side = side
				shown = label
				text_w = full_w
				found = true
				break
		if found or not try_icon:
			break
		try_icon = false
	if not found:
		for fs in range(max_fs, MIN_FONT - 1, -1):
			var fitted := _fit_string(font, label, content.size.x, fs)
			var width := font.get_string_size(fitted, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			chosen = fs
			icon_side = 0.0
			shown = fitted
			text_w = width
			if fitted == label or fs == MIN_FONT:
				break
	var gap := ICON_GAP if icon_side > 0.0 else 0.0
	var group_w := icon_side + gap + text_w
	var origin_x := content.position.x + maxf(0.0, (content.size.x - group_w) * 0.5)
	var icon := Rect2()
	var text_x := origin_x
	if icon_side > 0.0:
		var icon_y := clampf(content.get_center().y - icon_side * 0.5, content.position.y, content.end.y - icon_side)
		icon = Rect2(origin_x, icon_y, icon_side, icon_side)
		text_x = icon.end.x + gap
	var ascent := font.get_ascent(chosen)
	var descent := font.get_descent(chosen)
	var baseline := content.get_center().y + (ascent - descent) * 0.5
	var text_top := baseline - ascent
	if text_top < content.position.y:
		baseline += content.position.y - text_top
		text_top = content.position.y
	var text_h := minf(ascent + descent, maxf(0.0, content.end.y - text_top))
	var text := Rect2(text_x, text_top, text_w, text_h)
	return {
		"icon": icon,
		"text": text,
		"font_size": chosen,
		"baseline": baseline,
		"shown": shown,
	}


## Bottom pip row inside `outer` and clear of `content`. Empty when there is
## no room, so pips never draw through the label or the frame.
static func pip_row(outer: Rect2, content: Rect2, count: int) -> Rect2:
	if count <= 0:
		return Rect2()
	var height := minf(3.0, outer.size.y * 0.12)
	var y := outer.end.y - height - 1.0
	if y < content.end.y + 0.5 or y + height > outer.end.y:
		return Rect2()
	var width := minf(outer.size.x - 6.0, 8.0 * float(count))
	if width < 4.0:
		return Rect2()
	var x := clampf(outer.get_center().x - width * 0.5, outer.position.x + 2.0, outer.end.x - width - 2.0)
	return Rect2(x, y, width, height)


static func _icon_side(content: Rect2, font: Font, label: String, fs: int, has_icon: bool) -> float:
	if not has_icon:
		return 0.0
	var text_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var room := content.size.x - text_w - ICON_GAP
	var side := minf(content.size.y * 0.78, content.size.x * 0.32)
	if room < side:
		side = room
	if side < ICON_MIN:
		return 0.0
	return side


static func _fit_string(font: Font, label: String, room: float, fs: int) -> String:
	if room <= 0.0:
		return ""
	if font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= room:
		return label
	var ellipsis := "..."
	var cut := label
	while cut.length() > 0 and font.get_string_size(cut + ellipsis, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		cut = cut.substr(0, cut.length() - 1)
	if cut == "":
		return ""
	return cut + ellipsis
