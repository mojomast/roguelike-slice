class_name MinimapModel
extends RefCounted
## Headless data model behind the minimap: projects world positions onto a
## fixed cell grid, keeps a marker list ordered by importance, and tracks the
## fog-of-war as one revealed flag per map cell. It owns no nodes, draws
## nothing and never reads the clock or an RNG, so it is safe to drive from
## tests and from a fixed-step sim.

## Lower value draws first, so boss markers survive the MAX_MARKERS cap.
const KIND_PRIORITY: Dictionary = {
	"boss": 0,
	"elite": 1,
	"pickup": 2,
	"enemy": 3,
}
## Unknown kinds sort after every known one and are dropped first by the cap.
const UNKNOWN_KIND_PRIORITY := 99
## Markers kept by visible_markers(); the rest stay in the model but are hidden.
const MAX_MARKERS := 12
## Fog serialisation version, bumped if the layout below ever changes.
const SAVE_VERSION := 1

var _world_rect: Rect2 = Rect2()
var _map_size: Vector2i = Vector2i.ZERO
var _revealed: PackedByteArray = PackedByteArray()
var _revealed_count: int = 0
var _markers: Array = []


## Sets the world area the map covers and the cell grid it projects onto.
## Reconfiguring clears the fog and any markers.
func configure(world_rect: Rect2, map_size: Vector2i) -> void:
	_world_rect = world_rect
	_map_size = Vector2i(maxi(map_size.x, 0), maxi(map_size.y, 0))
	_revealed = PackedByteArray()
	_revealed.resize(_map_size.x * _map_size.y)
	_revealed.fill(0)
	_revealed_count = 0
	_markers = []


## Grid cell under a world position, clamped into the map (so off-screen
## enemies or the player edge still map to a valid cell).
func world_to_map(pos: Vector2) -> Vector2i:
	if _map_size.x <= 0 or _map_size.y <= 0:
		return Vector2i.ZERO
	var size := _world_rect.size
	var rel := pos - _world_rect.position
	var fx := 0.0
	var fy := 0.0
	if size.x > 0.0:
		fx = rel.x / size.x
	if size.y > 0.0:
		fy = rel.y / size.y
	var x := int(floor(fx * float(_map_size.x)))
	var y := int(floor(fy * float(_map_size.y)))
	return Vector2i(
		clampi(x, 0, _map_size.x - 1),
		clampi(y, 0, _map_size.y - 1))


## Replaces the marker set. Each entry is {id, pos: Vector2, kind: String}.
func set_markers(markers: Array) -> void:
	_markers = markers.duplicate()
	_markers.sort_custom(_marker_before)


## Markers ordered by KIND_PRIORITY and truncated to MAX_MARKERS. Returns a
## copy: callers may draw from it without touching the model.
func visible_markers() -> Array:
	var out: Array = []
	var limit := mini(_markers.size(), MAX_MARKERS)
	for i in limit:
		out.append(_markers[i])
	return out


## Reveals every cell whose centre falls inside the world-space radius around
## the player, plus the cell the player stands in (so radius 0 still reveals).
func reveal(player_pos: Vector2, radius: float) -> void:
	if _map_size.x <= 0 or _map_size.y <= 0:
		return
	var r := maxf(radius, 0.0)
	for y in _map_size.y:
		for x in _map_size.x:
			var cell := Vector2i(x, y)
			if _cell_center(cell).distance_to(player_pos) <= r:
				_reveal_cell(cell)
	_reveal_cell(world_to_map(player_pos))


func is_revealed(cell: Vector2i) -> bool:
	if not _in_bounds(cell):
		return false
	return _revealed[_index(cell)] != 0


## Fraction of the map revealed so far, 0..1 (0 when there is no grid).
func revealed_ratio() -> float:
	var total := _map_size.x * _map_size.y
	if total <= 0:
		return 0.0
	return float(_revealed_count) / float(total)


## Fog snapshot: map dimensions plus one byte per cell.
func to_dict() -> Dictionary:
	var cells: Array[int] = []
	cells.resize(_revealed.size())
	for i in _revealed.size():
		cells[i] = int(_revealed[i])
	return {
		"version": SAVE_VERSION,
		"map_size": [_map_size.x, _map_size.y],
		"revealed": cells,
	}


## Restores fog from to_dict() output. Returns false (leaving the model
## untouched) when the payload is malformed or the grid does not match.
func from_dict(data: Dictionary) -> bool:
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	var size_data: Variant = data.get("map_size", null)
	var cells_data: Variant = data.get("revealed", null)
	if not (size_data is Array) or not (cells_data is Array):
		return false
	var size_arr: Array = size_data
	var cells_arr: Array = cells_data
	if size_arr.size() != 2:
		return false
	var size := Vector2i(int(size_arr[0]), int(size_arr[1]))
	if size != _map_size:
		return false
	if cells_arr.size() != size.x * size.y:
		return false
	var restored := PackedByteArray()
	restored.resize(cells_arr.size())
	var count := 0
	for i in cells_arr.size():
		var v := int(cells_arr[i]) != 0
		restored[i] = 1 if v else 0
		if v:
			count += 1
	_revealed = restored
	_revealed_count = count
	return true


func map_size() -> Vector2i:
	return _map_size


func _marker_before(a: Variant, b: Variant) -> bool:
	return _priority_of(a) < _priority_of(b)


func _priority_of(marker: Variant) -> int:
	if not (marker is Dictionary):
		return UNKNOWN_KIND_PRIORITY
	var dict: Dictionary = marker
	var kind: Variant = dict.get("kind", "")
	if kind is String and KIND_PRIORITY.has(kind):
		return int(KIND_PRIORITY[kind])
	return UNKNOWN_KIND_PRIORITY


func _cell_center(cell: Vector2i) -> Vector2:
	var size := _world_rect.size
	var cx := float(cell.x) + 0.5
	var cy := float(cell.y) + 0.5
	return Vector2(
		_world_rect.position.x + cx / float(_map_size.x) * size.x,
		_world_rect.position.y + cy / float(_map_size.y) * size.y)


func _in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < _map_size.x and cell.y < _map_size.y


func _index(cell: Vector2i) -> int:
	return cell.y * _map_size.x + cell.x


func _reveal_cell(cell: Vector2i) -> void:
	if not _in_bounds(cell):
		return
	var i := _index(cell)
	if _revealed[i] != 0:
		return
	_revealed[i] = 1
	_revealed_count += 1
