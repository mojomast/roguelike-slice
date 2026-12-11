extends GutTest


func test_trauma_shakes_then_settles() -> void:
	var cam: CameraRig = add_child_autofree(CameraRig.new())
	cam.add_trauma(1.0)
	var moved := false
	for i in 10:
		cam.advance(1.0 / 60.0)
		moved = moved or cam.offset.length() > 0.5
	assert_true(moved)
	cam.advance(2.0)
	assert_eq(cam.trauma, 0.0)
	assert_almost_eq(cam.offset.length(), 0.0, 0.001)


func test_zoom_punch_decays() -> void:
	var cam: CameraRig = add_child_autofree(CameraRig.new())
	EventBus.zoom_punch_requested.emit(0.06)
	cam.advance(0.0)
	assert_gt(cam.zoom.x, 1.0)
	cam.advance(1.0)
	assert_almost_eq(cam.zoom.x, 1.0, 0.001)
