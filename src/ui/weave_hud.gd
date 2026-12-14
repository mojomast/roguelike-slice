class_name WeaveHud
extends Control
## Compact readout of the woven weapon: combo name plus one glyph per layer.
## Fed only by EventBus.weave_changed. The bar is centered just above the
## training card, clear of the tutorial banner and the power bar
## (see WeaveBarLayout).

const DISPLAY_FONT := preload("res://assets/fonts/Bungee-Regular.ttf")

var summary := ""
var layer_ids := PackedStringArray()
var combo: WeaveComboDef

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.weave_changed.connect(_on_changed)
	EventBus.run_started.connect(func(_seed: int) -> void:
		summary = ""
		layer_ids = PackedStringArray()
		combo = null)


func _on_changed(p_summary: String, ids: PackedStringArray, combo_id: StringName) -> void:
	summary = p_summary
	layer_ids = ids
	combo = LayerLibrary.combo(combo_id)
	queue_redraw()


func _draw() -> void:
	if layer_ids.is_empty():
		return
	var view := size
	if view.x < 2.0 or view.y < 2.0:
		view = Vector2(1280, 720)
	var bar := WeaveBarLayout.bar_rect(view, layer_ids.size())
	draw_rect(bar, Color(0.03, 0.04, 0.08, 0.82))
	var accent := combo.color if combo != null else Color(0.55, 0.9, 1.0)
	draw_rect(bar, Color(accent, 0.9), false, 1.0)
	var font := DISPLAY_FONT
	var baseline := bar.position.y + bar.size.y - 3.0
	if combo != null:
		draw_string(font, Vector2(bar.position.x + 6.0, baseline), combo.display_name,
			HORIZONTAL_ALIGNMENT_LEFT, bar.size.x * 0.46, 11, accent)
	var chips := layer_ids.size()
	var row_w := float(chips) * 18.0
	var x := bar.end.x - row_w - 6.0
	for i in chips:
		var def := LayerLibrary.layer(StringName(layer_ids[i]))
		var glyph := def.glyph if def != null else "?"
		var color := def.color if def != null else Palette.TEXT
		draw_string(font, Vector2(x, baseline), glyph, HORIZONTAL_ALIGNMENT_LEFT, 18.0, 11, color)
		x += 18.0
