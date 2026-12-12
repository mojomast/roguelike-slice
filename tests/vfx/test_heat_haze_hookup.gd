extends GutTest

const Util := preload("res://tests/vfx/vfx_test_util.gd")

const BOSS_NAME := "Core Warden"
const STEP_DT := 1.0 / 60.0
const BEAM_LENGTH := 480.0
const BEAM_CAP_LIMIT := 2
const BEAM_OVERFLOW_COUNT := 4

var _prev_reduced_motion := false


func before_each() -> void:
	_prev_reduced_motion = Settings.instance().reduced_motion_enabled
	Settings.instance().reduced_motion_enabled = false
	VFX.clear_all()


func after_each() -> void:
	VFX.clear_all()
	Settings.instance().reduced_motion_enabled = _prev_reduced_motion


func _stack() -> PostStack:
	var s := PostStack.new()
	s.profile = VfxProfile.for_method("forward_plus")
	return add_child_autofree(s)


func test_laser_beam_registers_heat_haze() -> void:
	var def: VfxDef = VFX.get_def(&"laser_beam")
	assert_not_null(def, "laser_beam VfxDef exists")
	assert_has(Util.block_kinds(def), &"heat_haze",
		"laser_beam includes a heat_haze block")

	var s := _stack()
	var haze_pass: ColorRect = s.passes[&"heat_haze"]
	var haze_mat: ShaderMaterial = haze_pass.material
	assert_eq(s.active_haze_regions(), 0, "no haze regions before laser fires")
	assert_false(haze_pass.visible, "heat haze pass is hidden when idle")

	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var target: Node2D = add_child_autofree(Node2D.new())
	target.global_position = Vector2(240.0, 360.0)
	var handle := bus.attach(&"laser_beam", target)
	assert_ne(handle, 0, "laser_beam attaches")
	bus.set_param(handle, &"length", BEAM_LENGTH)
	s.advance(STEP_DT)
	assert_eq(s.active_haze_regions(), 1, "active laser_beam registers one haze region")
	assert_true(haze_pass.visible, "heat haze pass becomes visible for laser_beam")
	assert_eq(int(haze_mat.get_shader_parameter("region_count")), 1,
		"shader receives laser_beam haze region")

	bus.stop(handle)
	s.advance(STEP_DT)
	assert_eq(s.active_haze_regions(), 0, "stopping laser_beam unregisters its haze region")
	assert_false(haze_pass.visible, "heat haze pass hides once laser stops")

	s.max_haze_regions = BEAM_CAP_LIMIT
	var handles: Array[int] = []
	for i in BEAM_OVERFLOW_COUNT:
		handles.append(bus.attach(&"laser_beam", target))
	s.advance(STEP_DT)
	assert_eq(s.active_haze_regions(), BEAM_CAP_LIMIT,
		"laser_beam haze respects PostStack region cap")
	for h in handles:
		bus.stop(h)
	s.advance(STEP_DT)
	assert_eq(s.active_haze_regions(), 0, "stopping all beams clears all haze regions")


func test_boss_engine_haze_bound_to_boss_spawn() -> void:
	var map: VfxEventMap = load(VfxEventBinder.DEFAULT_MAP)
	assert_not_null(map, "event_map.tres loads")
	assert_eq(String(map.bindings.get("boss_spawned", "")), "boss_engine_haze",
		"boss_spawned is bound to boss_engine_haze in event_map.tres")
	assert_true(VFX.has_def(&"boss_engine_haze"), "boss_engine_haze VfxDef exists")
	assert_has(Util.block_kinds(VFX.get_def(&"boss_engine_haze")), &"heat_haze",
		"boss_engine_haze includes a heat_haze block")

	var s := _stack()
	var haze_pass: ColorRect = s.passes[&"heat_haze"]
	var haze_mat: ShaderMaterial = haze_pass.material
	var binder: VfxEventBinder = add_child_autofree(VfxEventBinder.new())
	assert_eq(s.active_haze_regions(), 0, "no haze regions before boss spawns")

	EventBus.boss_spawned.emit(BOSS_NAME)
	s.advance(STEP_DT)
	assert_eq(int(binder.played.get(&"boss_engine_haze", 0)), 1,
		"boss_spawned triggers boss_engine_haze via VfxEventBinder")
	assert_eq(s.active_haze_regions(), 1, "boss_engine_haze registers a haze region")
	assert_true(haze_pass.visible, "heat haze pass is visible while boss engine haze is active")
	assert_eq(int(haze_mat.get_shader_parameter("region_count")), 1,
		"shader receives boss engine haze region")

	VFX.clear_all()
	s.advance(STEP_DT)
	assert_eq(s.active_haze_regions(), 0, "clearing VFX releases boss engine haze region")
	assert_false(haze_pass.visible, "heat haze pass hides once boss engine haze releases")


func test_haze_off_under_reduced_motion() -> void:
	Settings.instance().reduced_motion_enabled = true
	var s := _stack()
	var haze_pass: ColorRect = s.passes[&"heat_haze"]
	var haze_mat: ShaderMaterial = haze_pass.material
	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var binder: VfxEventBinder = add_child_autofree(VfxEventBinder.new())
	var target: Node2D = add_child_autofree(Node2D.new())
	target.global_position = Vector2(240.0, 360.0)

	var handle := bus.attach(&"laser_beam", target)
	EventBus.boss_spawned.emit(BOSS_NAME)
	s.advance(STEP_DT)
	assert_eq(int(binder.played.get(&"boss_engine_haze", 0)), 1)
	assert_false(haze_pass.visible, "heat haze pass stays hidden under reduced motion")
	assert_eq(int(haze_mat.get_shader_parameter("region_count")), 0,
		"shader receives zero regions under reduced motion")

	Settings.instance().reduced_motion_enabled = false
	s.advance(STEP_DT)
	assert_true(haze_pass.visible, "heat haze resumes when reduced motion is disabled")
	assert_gt(int(haze_mat.get_shader_parameter("region_count")), 0,
		"shader receives active regions once reduced motion is disabled")

	bus.stop(handle)
	VFX.clear_all()
	s.advance(STEP_DT)
	assert_eq(s.active_haze_regions(), 0)
	assert_false(haze_pass.visible)
