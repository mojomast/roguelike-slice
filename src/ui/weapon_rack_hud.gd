class_name WeaponRackHud
extends Control
## Compact dual-build readout. Sits on the left, under the upgrade chips and
## clear of the centered weave bar, the tutorial card, the typing ticker,
## the power bars and the caption plate. Active gun bright, parked gun dim.

## Under the side-objective list (it starts at y=136), left of the feel readout.
const PANEL := Rect2(24, 236, 250, 48)

var _active := 0
var _lines: PackedStringArray = PackedStringArray(["A  —", "B  —"])
var _flash := 0.0
var _shown := false


static func panel_rect() -> Rect2:
	return PANEL


## True when the panel stays inside `view` and misses every HUD obstacle,
## including a full-width weave bar.
static func fits(view: Vector2) -> bool:
	var panel := panel_rect()
	if panel.position.x < 0.0 or panel.position.y < 0.0:
		return false
	if panel.end.x > view.x or panel.end.y > view.y:
		return false
	if WeaveBarLayout.overlaps(panel, WeaveBarLayout.bar_rect(view, 12)):
		return false
	for block in WeaveBarLayout.obstacles(view):
		if _same(block, panel):
			continue
		if WeaveBarLayout.overlaps(panel, block):
			return false
	return true


static func _same(a: Rect2, b: Rect2) -> bool:
	return is_equal_approx(a.position.x, b.position.x) and is_equal_approx(a.position.y, b.position.y) \
		and is_equal_approx(a.size.x, b.size.x) and is_equal_approx(a.size.y, b.size.y)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.weapon_rack_changed.connect(_on_rack)
	EventBus.state_changed.connect(_on_state)


func _process(delta: float) -> void:
	if _flash <= 0.0:
		return
	_flash = maxf(0.0, _flash - delta)
	queue_redraw()


func _on_state(state_name: String) -> void:
	if state_name == "title" or state_name == "ended":
		_shown = false
		queue_redraw()


func _on_rack(active: int, slot_a: String, slot_b: String, flash: float) -> void:
	_shown = true
	_active = active
	_lines = PackedStringArray([_clip(slot_a), _clip(slot_b)])
	_flash = flash
	queue_redraw()


func _draw() -> void:
	if not _shown:
		return
	var font := ThemeDB.fallback_font
	var rect := panel_rect()
	draw_rect(rect, Color(0.02, 0.03, 0.07, 0.78))
	var edge := Palette.PLAYER
	draw_rect(rect, Color(edge.r, edge.g, edge.b, 0.9), false, 1.0)
	var row_h := rect.size.y * 0.5
	for i in 2:
		var row := Rect2(rect.position + Vector2(0, row_h * float(i)), Vector2(rect.size.x, row_h))
		var on := i == _active
		if on and _flash > 0.0:
			var gold := Palette.GOLD
			draw_rect(row, Color(gold.r, gold.g, gold.b, 0.45 * _flash))
		var color := Palette.TEXT if on else Color(Palette.TEXT_DIM.r, Palette.TEXT_DIM.g, Palette.TEXT_DIM.b, 0.5)
		draw_string(font, row.position + Vector2(8, row_h * 0.72), _lines[i],
			HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 14, 13, color)


static func _clip(text: String) -> String:
	if text.length() <= 34:
		return text
	return text.substr(0, 33)
