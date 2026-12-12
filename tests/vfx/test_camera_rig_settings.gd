extends GutTest

var _prev_shake := 1.0
var _prev_reduced_motion := false


func before_each() -> void:
	var settings := Settings.instance()
	_prev_shake = settings.screen_shake
	_prev_reduced_motion = settings.reduced_motion_enabled
	settings.screen_shake = 1.0
	settings.reduced_motion_enabled = false


func after_each() -> void:
	var settings := Settings.instance()
	settings.screen_shake = _prev_shake
	settings.reduced_motion_enabled = _prev_reduced_motion


func _make_block(block: VfxBlock, params: Dictionary) -> VfxBlock:
	var def := VfxBlockDef.new()
	def.params = params
	var profile := VfxProfile.new()
	add_child_autofree(block)
	block.setup(def, profile)
	return block


func test_reduced_motion_disables_zoom_punch() -> void:
	var settings := Settings.instance()
	settings.screen_shake = 1.0
	settings.reduced_motion_enabled = false

	var normal_cam: CameraRig = add_child_autofree(CameraRig.new())
	normal_cam.zoom_punch(0.08)
	normal_cam.advance(0.0)
	assert_almost_eq(normal_cam.zoom.x, 1.08, 0.001, "zoom punch applies at full strength by default")

	settings.reduced_motion_enabled = true
	var reduced_cam: CameraRig = add_child_autofree(CameraRig.new())
	reduced_cam.zoom_punch(0.08)
	reduced_cam.advance(0.0)
	assert_almost_eq(reduced_cam.zoom.x, 1.0, 0.001, "direct zoom punch is disabled under reduced motion")

	EventBus.zoom_punch_requested.emit(0.08)
	reduced_cam.advance(0.0)
	assert_almost_eq(reduced_cam.zoom.x, 1.0, 0.001, "signal zoom punch is disabled under reduced motion")

	var emitted := [0]
	var on_punch := func(_amount: float) -> void:
		emitted[0] = int(emitted[0]) + 1
	EventBus.zoom_punch_requested.connect(on_punch)
	var block := _make_block(ZoomPunchBlock.new(), {"amount": 0.06})
	block.start({"intensity": 1.0})
	EventBus.zoom_punch_requested.disconnect(on_punch)
	assert_eq(emitted[0], 0, "ZoomPunchBlock skips emitting under reduced motion")

	reduced_cam.add_trauma(1.0)
	assert_lte(reduced_cam.trauma, CameraRig.REDUCED_MOTION_SHAKE_CAP + 0.001,
		"reduced motion caps camera trauma at REDUCED_MOTION_SHAKE_CAP")


func test_screen_shake_setting_scales_trauma() -> void:
	var settings := Settings.instance()
	settings.reduced_motion_enabled = false

	settings.screen_shake = 1.0
	var full_cam: CameraRig = add_child_autofree(CameraRig.new())
	full_cam.add_trauma(0.8)
	assert_almost_eq(full_cam.trauma, 0.8, 0.001, "full screen_shake preserves trauma")

	settings.screen_shake = 0.5
	var half_cam: CameraRig = add_child_autofree(CameraRig.new())
	half_cam.add_trauma(0.8)
	assert_almost_eq(half_cam.trauma, 0.4, 0.001, "0.5 screen_shake halves trauma")
	half_cam.zoom_punch(0.08)
	half_cam.advance(0.0)
	assert_almost_eq(half_cam.zoom.x, 1.04, 0.001, "0.5 screen_shake halves zoom punch")

	settings.screen_shake = 0.0
	var zero_cam: CameraRig = add_child_autofree(CameraRig.new())
	zero_cam.add_trauma(1.0)
	zero_cam.advance(1.0 / 60.0)
	assert_almost_eq(zero_cam.trauma, 0.0, 0.001, "0.0 screen_shake suppresses trauma")
	assert_almost_eq(zero_cam.offset.length(), 0.0, 0.001, "0.0 screen_shake produces zero offset")
	zero_cam.zoom_punch(0.08)
	zero_cam.advance(0.0)
	assert_almost_eq(zero_cam.zoom.x, 1.0, 0.001, "0.0 screen_shake disables zoom punch")

	var shakes := [0]
	var on_shake := func(_amount: float) -> void:
		shakes[0] = int(shakes[0]) + 1
	EventBus.shake_requested.connect(on_shake)
	var shake_block := _make_block(ShakeEventBlock.new(), {"trauma": 0.5})
	shake_block.start({"intensity": 1.0})
	EventBus.shake_requested.disconnect(on_shake)
	assert_eq(shakes[0], 0, "ShakeEventBlock skips emitting when screen_shake is 0")
