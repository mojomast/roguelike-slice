class_name MetaMinimap
extends Control
## Draws MinimapModel: fog cells, capped markers, and the player. Cosmetic only.

const VIEW_SIZE := Vector2(168, 96)

var model: MinimapModel
var player_pos := Vector2.ZERO
var active := false:
	set(value):
		active = value
		visible = value


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = VIEW_SIZE
	size = VIEW_SIZE
	position = Vector2(28, 500)
	visible = false


func _draw() -> void:
	if model == null:
		return
	var grid := model.map_size()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.07, 0.82))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 1.0, 0.9, 0.9), false, 2.0)
	if grid.x <= 0 or grid.y <= 0:
		return
	var cw := size.x / float(grid.x)
	var ch := size.y / float(grid.y)
	for y in grid.y:
		for x in grid.x:
			var cell := Vector2i(x, y)
			var col := Color(0.03, 0.04, 0.08, 0.95)
			if model.is_revealed(cell):
				col = Color(0.05, 0.22, 0.28, 0.95)
			draw_rect(Rect2(x * cw, y * ch, maxf(cw - 1.0, 1.0), maxf(ch - 1.0, 1.0)), col)
	for marker_v in model.visible_markers():
		if not (marker_v is Dictionary):
			continue
		var marker: Dictionary = marker_v
		var pos: Vector2 = marker.get("pos", Vector2.ZERO)
		var cell := model.world_to_map(pos)
		var kind := String(marker.get("kind", "enemy"))
		var col := Color(0.4, 1.0, 1.0)
		if kind == "boss":
			col = Color(1.0, 0.82, 0.25)
		elif kind == "elite":
			col = Color(1.0, 0.35, 0.7)
		elif kind == "pickup":
			col = Color(0.45, 1.0, 0.55)
		var at := Vector2((float(cell.x) + 0.5) * cw, (float(cell.y) + 0.5) * ch)
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), col)
	var player_cell := model.world_to_map(player_pos)
	var pp := Vector2((float(player_cell.x) + 0.5) * cw, (float(player_cell.y) + 0.5) * ch)
	draw_rect(Rect2(pp - Vector2(3, 3), Vector2(6, 6)), Color(0.85, 1.0, 1.0))
