extends GutTest

const PROJECTOR_SCRIPT = preload("res://src/rearview/depth_projector.gd")


func test_project_and_unproject_round_trip() -> void:
	var projector: DepthProjector = PROJECTOR_SCRIPT.new(Vector2(1280, 720), 65.0, 800.0, 0.4, 0.25)
	assert_almost_eq(projector.focal_pixels(), 800.0, 0.00001)
	var points: Array[Vector3] = [
		Vector3(0.0, 0.0, 8.0),
		Vector3(0.4, -0.3, 4.0),
		Vector3(-1.2, 0.75, 10.0),
		Vector3(3.0, -2.0, 20.0),
		Vector3(-12.0, 5.0, 80.0),
		Vector3(0.2, 0.1, 0.5),
	]
	for pos: Vector3 in points:
		var projected: Dictionary = projector.project(pos)
		assert_true(bool(projected["visible"]), "point %s is inside the frustum" % pos)
		assert_almost_eq(float(projected["scale"]), 800.0 / pos.z, 0.00001)
		var screen: Vector2 = projected["screen"]
		var expected := Vector2(640.0 + pos.x * 800.0 / pos.z, 288.0 - pos.y * 800.0 / pos.z)
		assert_true(screen.is_equal_approx(expected), "projection uses the configured horizon and Y-up logical space")
		var restored: Vector3 = projector.unproject(screen, pos.z)
		assert_true(restored.is_equal_approx(pos), "round trip preserves %s, got %s" % [pos, restored])

	var aim_screen := Vector2(931.0, 174.0)
	var aim: Vector3 = projector.unproject(aim_screen, 13.75)
	var aim_projected: Dictionary = projector.project(aim)
	var round_trip_screen: Vector2 = aim_projected["screen"]
	assert_true(round_trip_screen.is_equal_approx(aim_screen), "aim unprojection returns to the same pixel")

	var derived: DepthProjector = PROJECTOR_SCRIPT.new(Vector2(1280, 720), 90.0, 0.0, 0.5, 0.1)
	assert_almost_eq(derived.focal_pixels(), 640.0, 0.0001, "90 degree horizontal FOV derives focal length")


func test_near_plane_clip_cull_and_depth_sort() -> void:
	var projector: DepthProjector = PROJECTOR_SCRIPT.new(Vector2(1280, 720), 60.0, 600.0, 0.5, 0.5)
	assert_false(bool(projector.project(Vector3(0, 0, 0.49))["visible"]), "in front of the near plane is clipped")
	assert_true(bool(projector.project(Vector3(0, 0, 0.5))["visible"]), "the near plane boundary is visible")
	var behind: Dictionary = projector.project(Vector3(0, 0, -2.0))
	assert_false(bool(behind["visible"]), "points behind the camera are clipped")
	assert_lt(float(behind["scale"]), 0.0)
	assert_false(bool(projector.project(Vector3(20, 0, 10))["visible"]), "right-frustum overflow is culled")
	assert_false(bool(projector.project(Vector3(-20, 0, 10))["visible"]), "left-frustum overflow is culled")
	assert_false(bool(projector.project(Vector3(0, 20, 10))["visible"]), "top-frustum overflow is culled")
	assert_false(bool(projector.project(Vector3(0, -20, 10))["visible"]), "bottom-frustum overflow is culled")

	var edge_pos: Vector3 = projector.unproject(Vector2(1300, 360), 10.0)
	assert_false(bool(projector.project(edge_pos)["visible"]), "the centre is outside the viewport")
	assert_true(projector.is_visible(edge_pos, 30.0), "a scaled sprite intersecting the edge survives radius culling")
	projector.cull_margin = 100.0
	var marginal_pos: Vector3 = projector.unproject(Vector2(1360, 360), 10.0)
	assert_true(projector.is_visible(marginal_pos), "the configured cull margin is honoured")

	var entries: Array = [
		{"id": 9, "position": Vector3(0, 0, 20)},
		{"id": 4, "position": Vector3(0, 0, 80)},
		{"id": 7, "position": Vector3(0, 0, 20)},
		{"id": 1, "position": Vector3(0, 0, 120)},
		{"id": 2, "position": Vector3(0, 0, 20)},
	]
	var sorted: Array = DepthProjector.depth_sort(entries)
	var ordered_ids: Array = []
	for entry: Dictionary in sorted:
		ordered_ids.append(int(entry["id"]))
	assert_eq(ordered_ids, [1, 4, 2, 7, 9], "painter order is far-to-near with ascending id ties")
	assert_eq(int(entries[0]["id"]), 9, "sorting does not mutate the source order")

	var complete_ties: Array = [
		{"id": 2, "position": Vector3.ZERO, "label": "first"},
		{"id": 2, "position": Vector3.ZERO, "label": "second"},
		{"id": 2, "position": Vector3.ZERO, "label": "third"},
	]
	var stable: Array = DepthProjector.depth_sort(complete_ties)
	assert_eq([stable[0]["label"], stable[1]["label"], stable[2]["label"]], ["first", "second", "third"])
