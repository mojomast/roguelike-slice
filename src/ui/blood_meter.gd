class_name BloodMeter
extends Control
## Tiny self-contained gore readout: a slim crimson meter and a compact
## litres/gibs label. It is built entirely in code so screens can add it
## without scene or layout coupling, and stays hidden until blood is spilled.

const WIDTH := 180.0
const HEIGHT := 24.0
const MARGIN := 4.0
const BAR_HEIGHT := 5.0
const TEXT_SIZE := 11
const FULL_LITRES := 100.0
const BLOOD := Color(0.58, 0.045, 0.055, 1.0)
const BLOOD_BRIGHT := Color(0.95, 0.08, 0.1, 1.0)
const PANEL := Color(0.025, 0.018, 0.05, 0.82)
const BAR_EMPTY := Color(0.12, 0.008, 0.018, 0.95)

var _fill := 0.0
var _text := ""


func _init() -> void:
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func set_summary(summary: Dictionary) -> void:
	var litres := float(summary.get("blood_litres", 0.0))
	_fill = clampf(litres / FULL_LITRES, 0.0, 1.0)
	_text = format_text(summary)
	visible = litres > 0.0
	queue_redraw()


func fill() -> float:
	return _fill


static func format_text(summary: Dictionary) -> String:
	var litres := float(summary.get("blood_litres", 0.0))
	var gibs := int(summary.get("gibs", 0))
	return "%.2f L  %d gibs" % [litres, gibs]


func _draw() -> void:
	var panel := Rect2(Vector2.ZERO, size)
	draw_rect(panel, PANEL)
	draw_rect(panel, Color(BLOOD, 0.65), false, 1.0)
	var bar := Rect2(Vector2(MARGIN, MARGIN), Vector2(maxf(0.0, size.x - MARGIN * 2.0), BAR_HEIGHT))
	draw_rect(bar, BAR_EMPTY)
	var filled := Rect2(bar.position, Vector2(bar.size.x * _fill, bar.size.y))
	if filled.size.x > 0.0:
		draw_rect(filled, BLOOD)
		draw_line(filled.position, filled.position + Vector2(filled.size.x, 0.0), Color(BLOOD_BRIGHT, 0.9), 1.0)
		draw_circle(Vector2(filled.end.x, bar.get_center().y), 1.6, BLOOD_BRIGHT)
	draw_string(ThemeDB.fallback_font, Vector2(MARGIN, size.y - 5.0), _text, HORIZONTAL_ALIGNMENT_LEFT,
		size.x - MARGIN * 2.0, TEXT_SIZE, Palette.TEXT)
