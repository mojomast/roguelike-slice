extends GutTest
## BeamCoreBlock: dynamic length updates, instant beam fade-out/afterimage,
## and mode-driven shader uniforms (continuous, pulse, wavy, charge).

const Util := preload("res://tests/vfx/vfx_test_util.gd")
const LASER_MAT: ShaderMaterial = preload("res://assets/vfx/materials/beam_laser.tres")
const RAIL_MAT: ShaderMaterial = preload("res://assets/vfx/materials/beam_rail.tres")
const PLASMA_MAT: ShaderMaterial = preload("res://assets/vfx/materials/beam_plasma.tres")


func _make_beam(params: Dictionary, mat: ShaderMaterial = LASER_MAT) -> BeamCoreBlock:
	var bdef := VfxBlockDef.new()
	bdef.block = &"beam_core"
	bdef.params = params
	bdef.material = mat
	var profile := VfxProfile.new()
	var beam: BeamCoreBlock = add_child_autofree(BeamCoreBlock.new())
	beam.setup(bdef, profile)
	return beam


func _beam_block_of(bus: VfxBus, handle: int) -> BeamCoreBlock:
	var slot := handle / 65536 - 1
	if slot < 0 or slot >= bus.get_children().size():
		return null
	var inst := bus.get_child(slot) as VfxInstance
	if inst == null:
		return null
	for b in inst.blocks:
		if b is BeamCoreBlock:
			return b as BeamCoreBlock
	return null


func test_beam_length_param_updates() -> void:
	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var target: Node2D = add_child_autofree(Node2D.new())
	var handle := bus.attach(&"laser_beam", target)
	assert_ne(handle, 0, "laser_beam attaches")
	var beam := _beam_block_of(bus, handle)
	assert_not_null(beam, "laser_beam builds a beam_core block")
	var mat := beam.material as ShaderMaterial
	assert_not_null(mat, "beam has a ShaderMaterial")

	bus.set_param(handle, &"length", 320.0)
	assert_almost_eq(beam.scale.x, 320.0, 0.01, "scale.x tracks length param")
	assert_almost_eq(float(mat.get_shader_parameter("length_px")), 320.0, 0.01,
		"length_px uniform tracks length param")

	bus.set_param(handle, &"length", 780.0)
	Util.tick_all(bus, 1.0 / 60.0)
	assert_almost_eq(beam.scale.x, 780.0, 0.01, "scale.x updates on subsequent set_param")
	assert_almost_eq(float(mat.get_shader_parameter("length_px")), 780.0, 0.01,
		"length_px uniform updates on subsequent set_param")

	bus.set_param(handle, &"length", 0.0)
	assert_almost_eq(beam.scale.x, 1.0, 0.01, "length clamps to >= 1.0")
	bus.stop(handle)


func test_instant_beam_fades_out() -> void:
	var beam := _make_beam({
		"instant": true,
		"width": 26.0,
		"afterimage_width": 3.0,
		"hold": 0.07,
		"fade": 0.4,
		"grow": 0.0,
	}, RAIL_MAT)
	beam.start({})
	assert_false(beam.is_finished(), "instant beam starts active")
	assert_almost_eq(beam.modulate.a, 1.0, 0.001, "full alpha at start")
	assert_almost_eq(beam.scale.y, 26.0, 0.01, "full width at start")

	beam.tick(0.03)
	assert_almost_eq(beam.modulate.a, 1.0, 0.001, "full alpha during hold")
	assert_false(beam.is_finished(), "still active during hold")

	beam.tick(0.20)
	assert_lt(beam.modulate.a, 1.0, "alpha drops during fade")
	assert_gt(beam.modulate.a, 0.0, "alpha still visible mid-fade")
	assert_lt(beam.scale.y, 26.0, "width collapses toward afterimage")
	assert_false(beam.is_finished(), "still active mid-fade")

	beam.tick(0.30)
	assert_almost_eq(beam.modulate.a, 0.0, 0.001, "alpha reaches 0 at end of fade")
	assert_almost_eq(beam.scale.y, 3.0, 0.01, "width settles to afterimage_width")
	assert_true(beam.is_finished(), "instant beam finishes after hold + fade")

	var bus: VfxBus = add_child_autofree(VfxBus.new())
	var rail_handle := bus.play(&"rail_shot", Vector2.ZERO)
	assert_true(bus.is_alive(rail_handle), "rail_shot plays on bus")
	Util.tick_all(bus, 0.65)
	assert_false(bus.is_alive(rail_handle), "rail_shot releases after fading out")


func test_beam_modes_set_shader_uniforms() -> void:
	# Default continuous mode leaves pulse and charge uniforms off.
	var cont := _make_beam({"width": 16.0})
	cont.start({})
	var cont_mat := cont.material as ShaderMaterial
	assert_almost_eq(float(cont_mat.get_shader_parameter("pulse_depth")), 0.0, 0.001,
		"continuous mode disables pulse_depth")
	assert_almost_eq(float(cont_mat.get_shader_parameter("charge_glow")), 0.0, 0.001,
		"continuous mode disables charge_glow")

	# Pulse mode activates travelling pulse uniforms.
	var pulse := _make_beam({
		"mode": BeamCoreBlock.MODE_PULSE,
		"pulse_speed": 22.0,
		"pulse_freq": 0.04,
		"pulse_depth": 0.75,
	})
	pulse.start({})
	var pulse_mat := pulse.material as ShaderMaterial
	assert_almost_eq(float(pulse_mat.get_shader_parameter("pulse_speed")), 22.0, 0.001,
		"pulse mode sets pulse_speed")
	assert_almost_eq(float(pulse_mat.get_shader_parameter("pulse_freq")), 0.04, 0.001,
		"pulse mode sets pulse_freq")
	assert_almost_eq(float(pulse_mat.get_shader_parameter("pulse_depth")), 0.75, 0.001,
		"pulse mode sets pulse_depth")
	assert_almost_eq(float(pulse_mat.get_shader_parameter("charge_glow")), 0.0, 0.001,
		"pulse mode keeps charge_glow off")

	# Wavy mode activates sine-wave UV displacement uniforms.
	var wavy := _make_beam({"mode": BeamCoreBlock.MODE_WAVY})
	wavy.start({})
	var wavy_mat := wavy.material as ShaderMaterial
	assert_gt(float(wavy_mat.get_shader_parameter("wave_amp")), 0.0, "wavy mode sets wave_amp")
	assert_gt(float(wavy_mat.get_shader_parameter("wave_freq")), 0.0, "wavy mode sets wave_freq")
	assert_gt(float(wavy_mat.get_shader_parameter("wave_speed")), 0.0, "wavy mode sets wave_speed")
	assert_almost_eq(float(wavy_mat.get_shader_parameter("pulse_depth")), 0.0, 0.001,
		"wavy mode keeps pulse_depth off")

	# Charge mode activates charge_glow and ramps charge_progress over charge_time.
	var charge := _make_beam({
		"mode": BeamCoreBlock.MODE_CHARGE,
		"charge_time": 0.5,
		"charge_glow": 1.4,
		"grow": 0.0,
		"width": 20.0,
	})
	charge.start({})
	var charge_mat := charge.material as ShaderMaterial
	assert_almost_eq(float(charge_mat.get_shader_parameter("charge_glow")), 1.4, 0.001,
		"charge mode sets charge_glow")
	assert_almost_eq(float(charge_mat.get_shader_parameter("charge_progress")), 0.0, 0.001,
		"charge_progress starts at 0")
	var start_w := charge.scale.y
	charge.tick(0.25)
	assert_almost_eq(float(charge_mat.get_shader_parameter("charge_progress")), 0.5, 0.01,
		"charge_progress advances halfway at half charge_time")
	assert_gt(charge.scale.y, start_w, "beam widens as charge_progress rises")
	charge.tick(0.25)
	assert_almost_eq(float(charge_mat.get_shader_parameter("charge_progress")), 1.0, 0.01,
		"charge_progress reaches 1.0 at charge_time")

	# Switching mode via set_param clears previous mode uniforms.
	charge.set_param(&"mode", BeamCoreBlock.MODE_PULSE)
	assert_almost_eq(float(charge_mat.get_shader_parameter("charge_glow")), 0.0, 0.001,
		"switching away from charge clears charge_glow")
	assert_gt(float(charge_mat.get_shader_parameter("pulse_depth")), 0.0,
		"switching to pulse enables pulse_depth")

	# Plasma material compiles and exposes shader uniforms.
	assert_not_null(PLASMA_MAT.shader, "beam_plasma.tres references plasma.gdshader")
	assert_gt(PLASMA_MAT.shader.get_shader_uniform_list().size(), 0,
		"plasma.gdshader exposes uniforms")
