class_name TypingTicker
extends Control
## Wide glass bar at the bottom-centre for typing mode. It mirrors one
## TypingEngine (locked word, progress and upcoming queue) and turns its
## signals into short cosmetic cues. It owns no gameplay state: the engine is
## the only source of truth and tests drive it without rendering a frame.

const FONT := preload("res://assets/fonts/ChakraPetch-SemiBold.ttf")

const BAR_WIDTH := 720.0
const BAR_HEIGHT := 72.0
## Clears the power bar (top y 650) and the caption plate above it.
const BAR_BOTTOM_MARGIN := 122.0
const BAR_INNER_PAD := 28.0
const FONT_SIZE := 26
const BASELINE_RATIO := 0.34
const QUEUE_PREVIEW_MAX := 2
const NINE_SLICE_PATH := "res://assets/ui/typing/ticker_frame.png"
const NINE_SLICE_MARGIN := 24
const QUEUE_SCALE := 0.6
const QUEUE_ALPHA := 0.5
const QUEUE_GAP := 18.0
const UNDERLINE_HZ := 2.2
const UNDERLINE_OFFSET := 5.0
const UNDERLINE_THICKNESS := 2.0
const UNDERLINE_MIN_ALPHA := 0.25
const UNDERLINE_MAX_ALPHA := 0.9
const BOLD_OFFSET := 0.6
const FRAME_BORDER_WIDTH := 2.0

const COLOR_TYPED := Color(0.25, 0.92, 1.0)
const COLOR_NEXT := Color(1.0, 1.0, 1.0)
const COLOR_REMAINING := Color(1.0, 1.0, 1.0)
const COLOR_FLASH := Color(1.0, 1.0, 1.0)
const COLOR_MISTAKE := Color(1.0, 0.16, 0.46)
const FRAME_FILL := Color(0.02, 0.01, 0.05, 0.84)
const FRAME_RIM := Color(0.25, 0.92, 1.0, 0.78)
const FRAME_CORNER_RADIUS := 10

const CUE_DURATIONS := {
	&"letter": 0.12,
	&"mistake": 0.35,
	&"word": 0.4,
	&"phrase": 0.8,
	&"combo": 0.9,
}
const MISTAKE_SHAKE_PX := 3.0
const MISTAKE_SHAKE_CYCLES := 2.0

var reduced_motion := false
var text_scale := 1.0

var _engine: TypingEngine
var _locked_id := 0
var _locked_text := ""
var _locked_progress := 0
var _queue := PackedStringArray()
var _banner := ""
var _cues: Dictionary = {}
var _time := 0.0
var _frame_box: StyleBoxTexture
var _flat_box: StyleBoxFlat
var _frame_ready := false


func _ready() -> void:
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -BAR_WIDTH * 0.5
	offset_right = BAR_WIDTH * 0.5
	offset_top = -(BAR_HEIGHT + BAR_BOTTOM_MARGIN)
	offset_bottom = -BAR_BOTTOM_MARGIN
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_frame()


func _process(delta: float) -> void:
	tick(delta)


## Rebinds to `engine`, disconnecting the previous engine first.
func bind(engine: TypingEngine) -> void:
	_disconnect_engine()
	_engine = engine
	_locked_id = 0
	_locked_text = ""
	_locked_progress = 0
	_cues.clear()
	if _engine == null:
		queue_redraw()
		return
	_engine.target_locked.connect(_on_target_locked)
	_engine.target_released.connect(_on_target_released)
	_engine.letter_accepted.connect(_on_letter_accepted)
	_engine.mistake.connect(_on_mistake)
	_engine.word_completed.connect(_on_word_completed)
	_engine.phrase_completed.connect(_on_phrase_completed)
	_engine.combo_changed.connect(_on_combo_changed)
	if _engine.locked() != 0:
		_sync_locked(_engine.locked())
	else:
		queue_redraw()


## The upcoming words, capped at QUEUE_PREVIEW_MAX.
## Shown in the bar when nothing is locked and the queue is still empty
## (the opening grace, before the first carrier spawns).
func set_banner(text: String) -> void:
	_banner = text
	queue_redraw()


func set_queue(words: PackedStringArray) -> void:
	_queue = PackedStringArray()
	var limit := mini(words.size(), QUEUE_PREVIEW_MAX)
	for i in limit:
		_queue.append(words[i])
	queue_redraw()


static func bar_rect(view: Vector2) -> Rect2:
	return Rect2((view.x - BAR_WIDTH) * 0.5, view.y - BAR_BOTTOM_MARGIN - BAR_HEIGHT, BAR_WIDTH, BAR_HEIGHT)


## Scale applied on top of `text_scale` so the locked word and the queue stay
## inside the bar. 1 when they already fit.
static func fit_scale(natural_width: float, inner_width: float) -> float:
	if natural_width <= inner_width or natural_width <= 0.0 or inner_width <= 0.0:
		return 1.0
	return inner_width / natural_width


func locked_text() -> String:
	return _locked_text


func banner_text() -> String:
	return _banner


func locked_progress() -> int:
	return _locked_progress


func queue_preview() -> PackedStringArray:
	return _queue.duplicate()


## Remaining seconds of `name` left in its cue, 0 when idle.
func cue(name: StringName) -> float:
	return float(_cues.get(name, 0.0))


## Advances every cue and the pulsing underline clock.
func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	_time += dt
	for key in _cues.keys():
		var name := StringName(key)
		var remaining := float(_cues[key]) - dt
		if remaining <= 0.0:
			_cues.erase(name)
		else:
			_cues[name] = remaining
	queue_redraw()


## Horizontal mistake shake in pixels, 0 while idle or under reduced motion.
func shake_offset() -> float:
	if reduced_motion:
		return 0.0
	var remaining := cue(&"mistake")
	if remaining <= 0.0:
		return 0.0
	var duration := float(CUE_DURATIONS[&"mistake"])
	var t := clampf(1.0 - remaining / duration, 0.0, 1.0)
	var amplitude := MISTAKE_SHAKE_PX * (remaining / duration)
	return cos(t * TAU * MISTAKE_SHAKE_CYCLES) * amplitude


func _disconnect_engine() -> void:
	if _engine == null or not is_instance_valid(_engine):
		_engine = null
		return
	if _engine.target_locked.is_connected(_on_target_locked):
		_engine.target_locked.disconnect(_on_target_locked)
	if _engine.target_released.is_connected(_on_target_released):
		_engine.target_released.disconnect(_on_target_released)
	if _engine.letter_accepted.is_connected(_on_letter_accepted):
		_engine.letter_accepted.disconnect(_on_letter_accepted)
	if _engine.mistake.is_connected(_on_mistake):
		_engine.mistake.disconnect(_on_mistake)
	if _engine.word_completed.is_connected(_on_word_completed):
		_engine.word_completed.disconnect(_on_word_completed)
	if _engine.phrase_completed.is_connected(_on_phrase_completed):
		_engine.phrase_completed.disconnect(_on_phrase_completed)
	if _engine.combo_changed.is_connected(_on_combo_changed):
		_engine.combo_changed.disconnect(_on_combo_changed)


func _sync_locked(id: int) -> void:
	_locked_id = id
	if _engine != null and is_instance_valid(_engine) and id != 0:
		_locked_text = _engine.text(id)
		_locked_progress = _engine.progress(id)
	else:
		_locked_text = ""
		_locked_progress = 0
	queue_redraw()


func _start_cue(name: StringName) -> void:
	var duration := float(CUE_DURATIONS.get(name, 0.0))
	if duration <= 0.0:
		return
	_cues[name] = duration
	queue_redraw()


func _on_target_locked(id: int) -> void:
	_sync_locked(id)


func _on_target_released(id: int) -> void:
	if id == _locked_id:
		_sync_locked(0)


func _on_letter_accepted(id: int, _index: int, _ch: String) -> void:
	if id == _locked_id:
		_sync_locked(id)
	_start_cue(&"letter")


func _on_mistake(_id: int, _expected: String, _got: String) -> void:
	_start_cue(&"mistake")


func _on_word_completed(id: int, _word: String, _chips: int) -> void:
	if id == _locked_id:
		_sync_locked(0)
	_start_cue(&"word")


func _on_phrase_completed(_phrase_id: int, _text: String) -> void:
	_start_cue(&"phrase")


func _on_combo_changed(combo: int, _tier: int) -> void:
	if combo > 0:
		_start_cue(&"combo")


func _build_frame() -> void:
	if _frame_ready:
		return
	_frame_ready = true
	if ResourceLoader.exists(NINE_SLICE_PATH):
		var texture := load(NINE_SLICE_PATH) as Texture2D
		if texture != null:
			var box := StyleBoxTexture.new()
			box.texture = texture
			box.texture_margin_left = NINE_SLICE_MARGIN
			box.texture_margin_right = NINE_SLICE_MARGIN
			box.texture_margin_top = NINE_SLICE_MARGIN
			box.texture_margin_bottom = NINE_SLICE_MARGIN
			_frame_box = box
			return
	var flat := StyleBoxFlat.new()
	flat.bg_color = FRAME_FILL
	flat.border_color = FRAME_RIM
	flat.set_border_width_all(2)
	flat.set_corner_radius_all(FRAME_CORNER_RADIUS)
	_flat_box = flat


func _draw() -> void:
	var bar := Rect2(Vector2.ZERO,
		Vector2(size.x if size.x > 0.0 else BAR_WIDTH, size.y if size.y > 0.0 else BAR_HEIGHT))
	if not _frame_ready:
		_build_frame()
	if _frame_box != null:
		draw_style_box(_frame_box, bar)
	elif _flat_box != null:
		draw_style_box(_flat_box, bar)
	else:
		draw_rect(bar, FRAME_FILL)
		draw_rect(bar, FRAME_RIM, false, FRAME_BORDER_WIDTH)

	var headline := _locked_text
	var headline_progress := _locked_progress
	var queue_from := 0
	if headline.is_empty() and not _queue.is_empty():
		headline = _queue[0]
		headline_progress = 0
		queue_from = 1
	elif headline.is_empty() and not _banner.is_empty():
		headline = _banner
	var scale := text_scale
	var layout := TypingGlyphLayout.layout(headline, headline_progress, FONT, FONT_SIZE, scale)
	var word_width := TypingGlyphLayout.width(layout)
	var queue_width := _queue_width(scale, queue_from)
	var natural := word_width
	if queue_width > 0.0:
		natural += (QUEUE_GAP if word_width > 0.0 else 0.0) + queue_width
	var fitted := fit_scale(natural, bar.size.x - BAR_INNER_PAD)
	if fitted < 0.999:
		scale *= fitted
		layout = TypingGlyphLayout.layout(headline, headline_progress, FONT, FONT_SIZE, scale)
		word_width = TypingGlyphLayout.width(layout)
		queue_width = _queue_width(scale, queue_from)
		natural = word_width
		if queue_width > 0.0:
			natural += (QUEUE_GAP if word_width > 0.0 else 0.0) + queue_width
	var origin_x := bar.size.x * 0.5 - natural * fitted * 0.5
	var baseline := bar.size.y * 0.5 + float(FONT_SIZE) * scale * BASELINE_RATIO
	var font_size := maxi(1, int(round(float(FONT_SIZE) * scale)))
	var shake := shake_offset()
	var at := Vector2(origin_x + shake, baseline)
	if not layout.is_empty():
		_draw_locked(layout, at, font_size)
	var queue_x := origin_x + word_width + QUEUE_GAP if not layout.is_empty() else origin_x
	_draw_queue(queue_x, baseline, scale, queue_from)


func _draw_locked(glyphs: Array, origin: Vector2, font_size: int) -> void:
	for i in glyphs.size():
		var glyph: Dictionary = glyphs[i]
		var ch := String(glyph["ch"])
		var pos: Vector2 = glyph["pos"]
		var state := int(glyph["state"])
		var color := _glyph_color(i, state)
		var at := Vector2(origin.x + pos.x, origin.y)
		draw_string(FONT, at, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
		if state == TypingGlyphLayout.GlyphState.NEXT:
			draw_string(FONT, at + Vector2(BOLD_OFFSET, 0.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1,
				font_size, color)
			_draw_underline(at, glyph)


func _draw_underline(at: Vector2, glyph: Dictionary) -> void:
	var advance: Vector2 = glyph["size"]
	var pulse := UNDERLINE_MIN_ALPHA + (UNDERLINE_MAX_ALPHA - UNDERLINE_MIN_ALPHA) \
		* (0.5 + 0.5 * sin(_time * UNDERLINE_HZ * TAU))
	var y := at.y + UNDERLINE_OFFSET
	draw_line(Vector2(at.x, y), Vector2(at.x + advance.x, y), Color(COLOR_NEXT, pulse),
		UNDERLINE_THICKNESS)


func _glyph_color(index: int, state: int) -> Color:
	var color := COLOR_REMAINING
	if state == TypingGlyphLayout.GlyphState.TYPED:
		color = COLOR_TYPED
	elif state == TypingGlyphLayout.GlyphState.NEXT:
		color = COLOR_NEXT
	var letter := cue(&"letter")
	if letter > 0.0 and index == _locked_progress - 1:
		color = color.lerp(COLOR_FLASH, _cue_ratio(&"letter"))
	var mistake := cue(&"mistake")
	if mistake > 0.0 and state == TypingGlyphLayout.GlyphState.NEXT:
		color = color.lerp(COLOR_MISTAKE, _cue_ratio(&"mistake"))
	return color


func _cue_ratio(name: StringName) -> float:
	var duration := float(CUE_DURATIONS.get(name, 0.0))
	if duration <= 0.0:
		return 0.0
	return clampf(cue(name) / duration, 0.0, 1.0)


func _queue_width(scale: float, from: int = 0) -> float:
	if from >= _queue.size():
		return 0.0
	var queue_scale := scale * QUEUE_SCALE
	var total := 0.0
	for i in range(from, _queue.size()):
		var glyphs := TypingGlyphLayout.layout(_queue[i], 0, FONT, FONT_SIZE, queue_scale)
		total += TypingGlyphLayout.width(glyphs)
		if i + 1 < _queue.size():
			total += QUEUE_GAP
	return total


func _draw_queue(start_x: float, baseline: float, scale: float, from: int = 0) -> void:
	if from >= _queue.size():
		return
	var queue_scale := scale * QUEUE_SCALE
	var font_size := maxi(1, int(round(float(FONT_SIZE) * queue_scale)))
	var tint := Color(COLOR_REMAINING, QUEUE_ALPHA)
	var x := start_x
	for i in range(from, _queue.size()):
		var glyphs := TypingGlyphLayout.layout(_queue[i], 0, FONT, FONT_SIZE, queue_scale)
		for j in glyphs.size():
			var glyph: Dictionary = glyphs[j]
			var pos: Vector2 = glyph["pos"]
			draw_string(FONT, Vector2(x + pos.x, baseline), String(glyph["ch"]),
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
		x += TypingGlyphLayout.width(glyphs) + QUEUE_GAP
