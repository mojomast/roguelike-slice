class_name ScorePopups
extends Control
## Pooled score popups and chain callouts drawn over the playfield.
## Every popup slot is created once (POOL_SIZE); a kill reuses an idle slot, or
## the oldest live one when the pool is exhausted, so no nodes are allocated
## per kill after warm-up. Positions are viewport coordinates.
##
## Film mode (EventBus.film_mode_changed) hides the popups only when Settings
## exposes a film-popup toggle. Settings has no such key yet, so the default is
## to keep them visible; see docs/progress/UI-2.md for the follow-up.

const POOL_SIZE := 32
## Chain lengths that earn a centred callout.
const CHAIN_MILESTONES: Array[int] = [10, 25, 50]

const POPUP_LIFE := 0.9
const POPUP_RISE := 48.0
const POPUP_WIDTH := 220.0
const POPUP_FONT_SIZE := 20

const CALLOUT_LIFE := 1.4
const CALLOUT_Y := 196.0
const CALLOUT_HEIGHT := 46.0

## Keys a future Settings ticket may add to gate popups in film mode.
const FILM_SETTING_KEYS: Array[String] = ["hide_popups_in_film", "film_mode_hide_popups",
	"popups_hidden_in_film"]


class Slot:
	extends RefCounted
	var active := false
	var position := Vector2.ZERO
	var points := 0
	var chain := 1
	var age := 0.0
	var stamp := 0
	var text := ""


var film := false
var _slots: Array[Slot] = []
var _last: Slot = null
var _callout_milestone := -1
var _callout_t := 0.0
var _stamp := 0
var _score_font: GlyphSheet


func _init() -> void:
	for i in POOL_SIZE:
		_slots.append(Slot.new())


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The HUD's glyph sheet when the level provides one.
func set_score_font(sheet: GlyphSheet) -> void:
	_score_font = sheet
	queue_redraw()


func set_film(on: bool) -> void:
	film = on
	queue_redraw()


## True when film mode is on and Settings asks for popups to be hidden.
func is_suppressed() -> bool:
	if not film:
		return false
	var settings := Settings.instance()
	if settings == null:
		return false
	for key in FILM_SETTING_KEYS:
		var value: Variant = settings.get(key)
		if value != null:
			return bool(value)
	return false


## Shows `points x chain` at `at`, reusing a pooled slot.
func spawn(at: Vector2, points: int, chain: int) -> Slot:
	var slot := _free_slot()
	if slot == null:
		slot = _oldest_slot()
	_stamp += 1
	slot.active = true
	slot.position = at
	slot.points = points
	slot.chain = maxi(chain, 1)
	slot.age = 0.0
	slot.stamp = _stamp
	slot.text = "%d" % slot.points if slot.chain <= 1 else "%d x%d" % [slot.points, slot.chain]
	_last = slot
	queue_redraw()
	return slot


## Shows a centred callout for one chain milestone.
func show_callout(milestone: int) -> void:
	_callout_milestone = milestone
	_callout_t = CALLOUT_LIFE
	queue_redraw()


func clear() -> void:
	for slot in _slots:
		slot.active = false
	_last = null
	_callout_milestone = -1
	_callout_t = 0.0
	queue_redraw()


func pool_size() -> int:
	return _slots.size()


func slot_at(index: int) -> Slot:
	return _slots[index]


func active_count() -> int:
	var n := 0
	for slot in _slots:
		if slot.active:
			n += 1
	return n


func last_popup() -> Slot:
	if _last == null or not _last.active:
		return null
	return _last


func callout_milestone() -> int:
	return _callout_milestone


func callout_visible() -> bool:
	return _callout_t > 0.0


func _process(delta: float) -> void:
	var changed := false
	for slot in _slots:
		if slot.active:
			slot.age += delta
			if slot.age >= POPUP_LIFE:
				slot.active = false
			changed = true
	if _callout_t > 0.0:
		_callout_t = maxf(0.0, _callout_t - delta)
		if _callout_t <= 0.0:
			_callout_milestone = -1
		changed = true
	if changed:
		queue_redraw()


func _draw() -> void:
	if is_suppressed():
		return
	var font := ThemeDB.fallback_font
	for slot in _slots:
		if not slot.active:
			continue
		var t := clampf(slot.age / POPUP_LIFE, 0.0, 1.0)
		var alpha := 1.0 - t * t
		var y := slot.position.y - POPUP_RISE * t
		var color := Color(Palette.TEXT, alpha)
		if slot.chain > 1:
			color = Color(Palette.GOLD, alpha)
		var rect := Rect2(slot.position.x - POPUP_WIDTH * 0.5, y - POPUP_FONT_SIZE, POPUP_WIDTH,
			POPUP_FONT_SIZE)
		if _score_font:
			_score_font.draw_text(self, rect, slot.text, color, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			draw_string(font, Vector2(rect.position.x, y), slot.text, HORIZONTAL_ALIGNMENT_CENTER,
				POPUP_WIDTH, POPUP_FONT_SIZE, color)
	if _callout_t > 0.0 and _callout_milestone > 0:
		_draw_callout(font)


func _draw_callout(font: Font) -> void:
	var text := "CHAIN %d" % _callout_milestone
	var alpha := minf(1.0, _callout_t * 2.0)
	var color := Color(Palette.GOLD, alpha)
	var rect := Rect2(0.0, CALLOUT_Y, size.x, CALLOUT_HEIGHT)
	if _score_font:
		_score_font.draw_text(self, rect, text, color, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		draw_string(font, Vector2(0.0, CALLOUT_Y + CALLOUT_HEIGHT), text, HORIZONTAL_ALIGNMENT_CENTER,
			size.x, int(CALLOUT_HEIGHT), color)


func _free_slot() -> Slot:
	for slot in _slots:
		if not slot.active:
			return slot
	return null


## The live slot that has been on screen longest (ties broken by stamp).
func _oldest_slot() -> Slot:
	var best := _slots[0]
	for slot in _slots:
		if slot.stamp < best.stamp:
			best = slot
	return best
