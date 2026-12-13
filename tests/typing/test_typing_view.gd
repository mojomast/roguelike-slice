extends GutTest

var _cam: CameraRig
var _parent: Node
var _view: TypingView


func _make() -> void:
	_cam = CameraRig.new()
	autofree(_cam)
	_parent = add_child_autofree(Node.new())
	_view = add_child_autofree(TypingView.new())
	_view.setup(_cam, _parent)


func _overlay() -> CanvasLayer:
	return _parent.get_child(0) as CanvasLayer


func test_camera_rig_base_zoom_defaults_to_one_and_is_honoured() -> void:
	var cam: CameraRig = autofree(CameraRig.new())
	assert_almost_eq(cam.base_zoom, 1.0, 0.0001, "base zoom defaults to 1")
	assert_eq(cam.base_offset, Vector2.ZERO, "base offset defaults to zero")

	cam.advance(1.0 / 60.0)
	assert_almost_eq(cam.zoom.x, 1.0, 0.0001, "default camera looks unchanged")
	assert_almost_eq(cam.offset.length(), 0.0, 0.0001)

	cam.base_zoom = 1.3
	cam.base_offset = Vector2(12.0, -5.0)
	cam.advance(1.0 / 60.0)
	assert_almost_eq(cam.zoom.x, 1.3, 0.0001, "base zoom is honoured")
	assert_almost_eq(cam.offset.x, 12.0, 0.0001, "base offset is added")
	assert_almost_eq(cam.offset.y, -5.0, 0.0001)


func test_enter_pushes_zoom_and_exit_restores() -> void:
	_make()
	_view.enter()
	_view.tick(TypingView.ENTER_TIME + 0.01)
	assert_almost_eq(_cam.base_zoom, TypingView.PUSH_ZOOM, 0.001, "enter pushes in")
	assert_eq(_cam.base_offset, Vector2.ZERO, "ship stays centre stage")

	var iris := _overlay().get_node("Iris") as Control
	assert_not_null(iris)
	assert_gt(iris.modulate.a, 0.0, "iris closes while locked on")
	assert_almost_eq(iris.modulate.a, TypingView.DESATURATE_AMOUNT, 0.001)

	_view.exit()
	_view.tick(TypingView.EXIT_TIME + 0.01)
	assert_almost_eq(_cam.base_zoom, 1.0, 0.001, "exit restores the base zoom")
	assert_almost_eq(iris.modulate.a, 0.0, 0.001, "iris opens again")


func test_progress_eases_between_zero_and_one() -> void:
	_make()
	assert_almost_eq(_view.progress(), 0.0, 0.0001)
	assert_false(_view.is_active())

	_view.enter()
	_view.tick(TypingView.ENTER_TIME * 0.5)
	var halfway := _view.progress()
	assert_gt(halfway, 0.0)
	assert_lt(halfway, 1.0)
	assert_almost_eq(halfway, 0.5, 0.01, "smoothstep keeps the midpoint")
	assert_true(_view.is_active())

	_view.tick(TypingView.ENTER_TIME * 0.5)
	assert_almost_eq(_view.progress(), 1.0, 0.01)

	_view.exit()
	_view.tick(TypingView.EXIT_TIME * 0.5)
	assert_lt(_view.progress(), 1.0)
	assert_gt(_view.progress(), 0.0)
	_view.tick(TypingView.EXIT_TIME)
	assert_almost_eq(_view.progress(), 0.0, 0.01)
	assert_false(_view.is_active())


func test_letterbox_bars_slide_in_and_out() -> void:
	_make()
	var rest := _view.bar_offsets()
	assert_almost_eq(rest.x, -TypingView.BAR_HEIGHT, 0.01, "top bar starts off screen")
	var height := rest.y
	assert_gt(height, 0.0, "bottom bar starts at the viewport bottom")

	_view.enter()
	_view.tick(TypingView.ENTER_TIME * 0.5)
	var mid := _view.bar_offsets()
	assert_gt(mid.x, -TypingView.BAR_HEIGHT)
	assert_lt(mid.x, 0.0)
	assert_lt(mid.y, height)
	assert_gt(mid.y, height - TypingView.BAR_HEIGHT)

	_view.tick(TypingView.ENTER_TIME * 0.5)
	var locked := _view.bar_offsets()
	assert_almost_eq(locked.x, 0.0, 0.01, "top bar reaches the top edge")
	assert_almost_eq(locked.y, height - TypingView.BAR_HEIGHT, 0.01,
		"bottom bar reaches its bar height")

	_view.exit()
	_view.tick(TypingView.EXIT_TIME)
	var restored := _view.bar_offsets()
	assert_almost_eq(restored.x, -TypingView.BAR_HEIGHT, 0.01)
	assert_almost_eq(restored.y, height, 0.01)


func test_reduced_motion_skips_the_push_and_keeps_bars() -> void:
	_make()
	_view.reduced_motion = true
	_view.enter()
	_view.tick(TypingView.ENTER_TIME)

	assert_almost_eq(_cam.base_zoom, 1.0, 0.001, "no zoom push under reduced motion")
	assert_almost_eq(_view.progress(), 1.0, 0.01)
	assert_almost_eq(_view.bar_offsets().x, 0.0, 0.01, "bars still slide in")

	var iris := _overlay().get_node("Iris") as Control
	var desaturate := _overlay().get_node("Desaturate") as ColorRect
	assert_not_null(iris)
	assert_not_null(desaturate)
	assert_almost_eq(iris.modulate.a, 0.0, 0.001, "no iris under reduced motion")
	var material := desaturate.material as ShaderMaterial
	assert_not_null(material)
	assert_almost_eq(float(material.get_shader_parameter("amount")), 0.0, 0.001,
		"no desaturation under reduced motion")
	assert_almost_eq(_view.bg_speed_factor(), TypingView.BG_SPEED_ACTIVE, 0.001,
		"background still calms down")


func test_background_speed_factor_drops_while_active() -> void:
	_make()
	assert_almost_eq(_view.bg_speed_factor(), 1.0, 0.0001)

	_view.enter()
	_view.tick(TypingView.ENTER_TIME * 0.5)
	var halfway := _view.bg_speed_factor()
	assert_lt(halfway, 1.0)
	assert_gt(halfway, TypingView.BG_SPEED_ACTIVE)

	_view.tick(TypingView.ENTER_TIME * 0.5)
	assert_almost_eq(_view.bg_speed_factor(), TypingView.BG_SPEED_ACTIVE, 0.001)

	_view.exit()
	_view.tick(TypingView.EXIT_TIME)
	assert_almost_eq(_view.bg_speed_factor(), 1.0, 0.001)


func test_overlay_nodes_are_built_once() -> void:
	_make()
	var overlay := _overlay()
	assert_not_null(overlay)
	assert_eq(_parent.get_child_count(), 1, "one overlay under the parent")
	assert_eq(overlay.layer, TypingView.OVERLAY_LAYER, "above the HUD")
	assert_eq(overlay.get_child_count(), 4)
	assert_true(overlay.has_node("TopBar"))
	assert_true(overlay.has_node("BottomBar"))
	assert_true(overlay.has_node("Iris"))
	assert_true(overlay.has_node("Desaturate"))

	_view.setup(_cam, _parent)
	assert_eq(_parent.get_child_count(), 1, "setup is idempotent")
	assert_eq(overlay.get_child_count(), 4, "no second set of nodes")
