class_name TypingWordTags
extends Node2D
## Small word tags drawn above enemy carriers in typing mode. The node stores
## only display data, keyed by carrier id: the game sets text and progress,
## marks one tag locked, and this node draws the pills with the locked tag
## last so its reticle is never covered.

const FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")
const RETICLE_PATH := "res://assets/ui/typing/lock_reticle.png"

const MAX_TAGS := 6
const VIEW_SIZE := Vector2(1280.0, 720.0)
const TAG_MARGIN := Vector2(56.0, 48.0)
## Keeps a tag above the ticker bar.
const TAG_BOTTOM_MARGIN := 100.0
const UNTARGETED_ALPHA := 0.7
const TAG_FONT_SIZE := 22
const BASELINE_RATIO := 0.34
const PILL_BORDER_WIDTH := 1
const PILL_HEIGHT := 36.0
const PILL_PADDING := 12.0
const PILL_GAP := 4.0
const PILL_BG := Color(0.02, 0.01, 0.05, 0.82)
const PILL_RIM := Color(0.25, 0.92, 1.0, 0.45)
const COLOR_TYPED := Color(0.25, 0.92, 1.0)
const COLOR_NEXT := Color(1.0, 1.0, 1.0)
const COLOR_REMAINING := Color(0.86, 0.89, 0.96)
const RETICLE_COLOR := Color(1.0, 1.0, 1.0)
const RETICLE_PADDING := 10.0
const RETICLE_ARM := 11.0
const RETICLE_THICKNESS := 2.0

var _tags: Dictionary = {}
var focus_id := 0
var text_scale := 1.0
var _placed: Array[Rect2] = []
var _locked := 0
## Set by the director. Tags store the carrier's world position (tests read
## that) and this camera turns it into a canvas position while drawing.
var view_camera: Camera2D
var _pill: StyleBoxFlat
var _reticle: Texture2D
var _reticle_checked := false


## CanvasLayer labels must account for the live camera's pan, zoom and shake.
static func project(world_pos: Vector2, camera: Camera2D) -> Vector2:
	var view := VIEW_SIZE
	var screen := TypingFlight.project(world_pos)
	if camera != null and camera.is_inside_tree():
		view = camera.get_viewport_rect().size
		screen = camera.get_viewport().canvas_transform * screen
	return Vector2(
		clampf(screen.x, TAG_MARGIN.x, view.x - TAG_MARGIN.x),
		clampf(screen.y, TAG_MARGIN.y, view.y - TAG_BOTTOM_MARGIN))


func set_tag(id: int, text: String, progress: int, world_pos: Vector2,
		blocked := false, kind: StringName = &"") -> void:
	if not _tags.has(id) and _tags.size() >= MAX_TAGS:
		if id != focus_id:
			return
		_tags.erase(_tags.keys().back())
	var tag: Dictionary = _tags.get(id, {})
	if tag.is_empty() or tag.progress != progress or tag.text != text or tag.scale != text_scale:
		var factor := clampf(text_scale, 0.8, 1.4)
		var glyphs := TypingGlyphLayout.layout(text, progress, FONT, TAG_FONT_SIZE, factor)
		tag = {"text": text, "progress": progress, "scale": text_scale, "glyphs": glyphs,
			"width": TypingGlyphLayout.width(glyphs), "font_size": roundi(TAG_FONT_SIZE * factor)}
		_tags[id] = tag
	tag.pos = world_pos
	tag.blocked = blocked
	tag.kind = kind
	queue_redraw()


func clear_tag(id: int) -> void:
	if not _tags.has(id):
		return
	_tags.erase(id)
	if _locked == id:
		_locked = 0
	queue_redraw()


func set_locked(id: int) -> void:
	_locked = id
	queue_redraw()


func tag_count() -> int:
	return _tags.size()


func is_locked_tag(id: int) -> bool:
	return _locked != 0 and _locked == id


func tag_alpha(id: int) -> float:
	return 1.0 if is_locked_tag(id) else UNTARGETED_ALPHA


func _draw() -> void:
	if _tags.is_empty():
		return
	if _pill == null:
		_pill = StyleBoxFlat.new()
		_pill.set_corner_radius_all(int(PILL_HEIGHT * 0.5))
	_placed.clear()
	# Reserve the clearest spot for the current word before laying out others.
	if _tags.has(focus_id):
		_draw_tag(focus_id)
	for key in _tags.keys():
		var id := int(key)
		if id != focus_id:
			_draw_tag(id)


func _draw_tag(id: int) -> void:
	var tag: Dictionary = _tags[id]
	var pos := project(tag.pos, view_camera)
	var focused := id == focus_id or is_locked_tag(id)
	var alpha := 0.42 if tag.blocked else (1.0 if focused else UNTARGETED_ALPHA)
	var glyphs: Array = tag.glyphs
	var rect := _place(pos, float(tag.width) + PILL_PADDING * 2.0)
	var rim := Palette.GOLD if focused else PILL_RIM
	if tag.kind == &"bonus":
		rim = Palette.OPTION
	draw_line(pos, rect.get_center(), Color(rim, alpha * 0.52), 1.5, true)
	_pill.bg_color = Color(PILL_BG, PILL_BG.a * alpha)
	_pill.border_color = Color(rim, alpha)
	_pill.set_border_width_all(PILL_BORDER_WIDTH)
	draw_style_box(_pill, rect)
	var font_size := int(tag.font_size)
	var baseline := rect.get_center().y + font_size * BASELINE_RATIO
	var x := rect.position.x + PILL_PADDING
	for i in glyphs.size():
		var glyph: Dictionary = glyphs[i]
		var color := _glyph_color(int(glyph["state"]), alpha)
		if not tag.blocked and glyph.state == TypingGlyphLayout.GlyphState.NEXT:
			color = Color(Palette.GOLD, alpha)
		var offset: Vector2 = glyph["pos"]
		draw_string(FONT, Vector2(x + offset.x, baseline), String(glyph["ch"]),
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
	if focused:
		_draw_reticle(rect, alpha)


func _place(pos: Vector2, width: float) -> Rect2:
	var view := get_viewport_rect().size
	var x := clampf(pos.x - width * 0.5, 16, view.x - width - 16)
	var rect := Rect2(x, 0, width, PILL_HEIGHT)
	var side := 1.0 if pos.y < view.y * 0.5 else -1.0
	for i in MAX_TAGS * 2:
		var offset := side * (48.0 + floorf(i * 0.5) * (PILL_HEIGHT + PILL_GAP))
		if i % 2 == 1:
			offset = -offset
		rect.position.y = clampf(pos.y + offset - PILL_HEIGHT * 0.5, 108, view.y - 108 - PILL_HEIGHT)
		var clear := true
		for other in _placed:
			if other.grow(PILL_GAP).intersects(rect):
				clear = false
				break
		if clear:
			break
	_placed.append(rect)
	return rect


func _glyph_color(state: int, alpha: float) -> Color:
	var color := COLOR_REMAINING
	if state == TypingGlyphLayout.GlyphState.TYPED:
		color = COLOR_TYPED
	elif state == TypingGlyphLayout.GlyphState.NEXT:
		color = COLOR_NEXT
	return Color(color, alpha)


func _draw_reticle(rect: Rect2, alpha: float) -> void:
	var texture := _reticle_texture()
	if texture != null:
		var area := rect.grow(RETICLE_PADDING)
		draw_texture_rect(texture, area, false, Color(RETICLE_COLOR, alpha))
		return
	_draw_reticle_lines(rect, alpha)


func _reticle_texture() -> Texture2D:
	if not _reticle_checked:
		_reticle_checked = true
		if ResourceLoader.exists(RETICLE_PATH):
			_reticle = load(RETICLE_PATH) as Texture2D
	return _reticle


func _draw_reticle_lines(rect: Rect2, alpha: float) -> void:
	var area := rect.grow(RETICLE_PADDING)
	var color := Color(RETICLE_COLOR, alpha)
	var left := area.position.x
	var right := area.end.x
	var top := area.position.y
	var bottom := area.end.y
	_draw_corner(Vector2(left, top), Vector2(1, 1), color)
	_draw_corner(Vector2(right, top), Vector2(-1, 1), color)
	_draw_corner(Vector2(left, bottom), Vector2(1, -1), color)
	_draw_corner(Vector2(right, bottom), Vector2(-1, -1), color)


func _draw_corner(corner: Vector2, direction: Vector2, color: Color) -> void:
	var dx := Vector2(RETICLE_ARM * direction.x, 0.0)
	var dy := Vector2(0.0, RETICLE_ARM * direction.y)
	draw_line(corner, corner + dx, color, RETICLE_THICKNESS)
	draw_line(corner, corner + dy, color, RETICLE_THICKNESS)
