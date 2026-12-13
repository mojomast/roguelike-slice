extends GutTest
## MINIMAP-1: the minimap data model. Projection, marker priority/cap and the
## fog-of-war are pure data, so these tests never build a scene tree.

const WORLD := Rect2(0.0, 0.0, 1000.0, 500.0)
const MAP := Vector2i(20, 10)


func _model() -> MinimapModel:
	var m := MinimapModel.new()
	m.configure(WORLD, MAP)
	return m


func _marker(id: String, pos: Vector2, kind: String) -> Dictionary:
	return {"id": id, "pos": pos, "kind": kind}


func test_world_to_map_projection_and_clamp() -> void:
	var m := _model()
	assert_eq(m.world_to_map(Vector2(0, 0)), Vector2i(0, 0), "origin maps to the top-left cell")
	assert_eq(m.world_to_map(Vector2(500, 250)), Vector2i(10, 5), "world centre maps to map centre")
	assert_eq(m.world_to_map(Vector2(999.9, 499.9)), Vector2i(19, 9), "far corner stays inside the grid")
	assert_eq(m.world_to_map(Vector2(-400, -400)), Vector2i(0, 0), "above-left clamps to the origin")
	assert_eq(m.world_to_map(Vector2(4000, 4000)), Vector2i(19, 9), "below-right clamps to the last cell")
	assert_eq(m.world_to_map(Vector2(1000, 500)), Vector2i(19, 9), "the exact far edge clamps, never overflows")


func test_markers_prioritised_and_capped() -> void:
	var m := _model()
	m.set_markers([
		_marker("e1", Vector2(10, 10), "enemy"),
		_marker("p1", Vector2(20, 20), "pickup"),
		_marker("b1", Vector2(30, 30), "boss"),
		_marker("x1", Vector2(40, 40), "mystery"),
		_marker("l1", Vector2(50, 50), "elite"),
	])
	var kinds: Array = []
	for marker in m.visible_markers():
		kinds.append((marker as Dictionary)["kind"])
	assert_eq(kinds, ["boss", "elite", "pickup", "enemy", "mystery"], "priority order wins over insertion order")

	var many: Array = []
	for i in MinimapModel.MAX_MARKERS + 5:
		many.append(_marker("e%d" % i, Vector2(i, i), "enemy"))
	many.append(_marker("boss", Vector2.ZERO, "boss"))
	many.append(_marker("elite", Vector2.ZERO, "elite"))
	m.set_markers(many)
	var visible := m.visible_markers()
	assert_eq(visible.size(), MinimapModel.MAX_MARKERS, "the visible list is capped")
	assert_eq((visible[0] as Dictionary)["kind"], "boss", "the boss survives the cap")
	assert_eq((visible[1] as Dictionary)["kind"], "elite", "so does the elite")
	for i in range(2, visible.size()):
		assert_eq((visible[i] as Dictionary)["kind"], "enemy", "only enemies fill the remaining slots")


func test_fog_reveals_around_player() -> void:
	var m := _model()
	assert_eq(m.revealed_ratio(), 0.0, "a fresh map is entirely fogged")
	assert_false(m.is_revealed(Vector2i(10, 5)))
	m.reveal(Vector2(500, 250), 120.0)
	assert_true(m.is_revealed(Vector2i(10, 5)), "the player's own cell is revealed")
	assert_true(m.is_revealed(Vector2i(11, 5)), "nearby cells inside the radius are revealed")
	assert_false(m.is_revealed(Vector2i(0, 0)), "distant cells stay fogged")
	var ratio := m.revealed_ratio()
	assert_gt(ratio, 0.0)
	assert_lt(ratio, 1.0)
	var before := m.revealed_ratio()
	m.reveal(Vector2(500, 250), 0.0)
	assert_eq(m.revealed_ratio(), before, "revealing the same cells again changes nothing")
	m.reveal(Vector2(0, 0), 10000.0)
	assert_eq(m.revealed_ratio(), 1.0, "a huge radius reveals the whole map")


func test_fog_round_trips_through_dict() -> void:
	var m := _model()
	m.reveal(Vector2(300, 200), 160.0)
	var data := m.to_dict()
	var snapshot := m.revealed_ratio()
	assert_gt(snapshot, 0.0)

	var fresh := _model()
	assert_eq(fresh.revealed_ratio(), 0.0, "the fresh model starts fogged")
	assert_true(fresh.from_dict(data), "the snapshot is accepted")
	assert_almost_eq(fresh.revealed_ratio(), snapshot, 0.0001)
	for y in MAP.y:
		for x in MAP.x:
			var cell := Vector2i(x, y)
			assert_eq(fresh.is_revealed(cell), m.is_revealed(cell), "cell %s matches" % cell)

	assert_false(fresh.from_dict({}), "an empty payload is rejected")
	assert_false(fresh.from_dict({"version": 999, "map_size": [MAP.x, MAP.y], "revealed": []}), "a wrong version is rejected")
	assert_eq(fresh.revealed_ratio(), snapshot, "a rejected payload leaves the fog untouched")
