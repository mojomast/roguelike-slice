extends GutTest
## GORE-3: the fluid blood layer. The metaball pass only draws on a blood
## level, it reads the live GoreParticles batch, the flow shader compiles with
## its flow uniforms, and the droplet/buffer budgets stay hard-capped.

const STEP_DT := 1.0 / 60.0

var _settings: Settings
var _old_intensity: int
var _old_tint: VfxTintProfile
var _gore: GoreSystem


func before_each() -> void:
	_settings = Settings.instance()
	_old_intensity = _settings.gore_intensity
	_old_tint = VfxBus.tint
	LevelLibrary.reset()


func after_each() -> void:
	_settings.gore_intensity = _old_intensity
	LevelLibrary.reset()
	VFX.use_tint(_old_tint)


func _blood_tint() -> VfxTintProfile:
	var tint := VfxTintProfile.new()
	tint.id = &"test_blood"
	tint.color_roles = {
		&"blood": Color(0.7, 0.03, 0.04, 1.0),
		&"blood_dark": Color(0.32, 0.015, 0.02, 1.0),
	}
	return tint


func _add_gore() -> GoreSystem:
	if _gore == null or not is_instance_valid(_gore):
		_gore = add_child_autofree(GoreSystem.new())
	return _gore


func _add_fluid() -> GoreFluid:
	return add_child_autofree(GoreFluid.new())


func _uniform_names(shader: Shader) -> Array[String]:
	var out: Array[String] = []
	for entry: Dictionary in shader.get_shader_uniform_list():
		out.append(String(entry["name"]))
	return out


func test_fluid_layer_only_on_blood_level() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(VfxTintProfile.new())
	LevelLibrary.reset()
	var fluid := _add_fluid()

	assert_false(fluid.is_fluid_active(), "no blood role keeps the fluid layer off")
	assert_false(fluid.refresh(), "refresh reports inactive without a blood level")
	assert_false(fluid.layer_visible(), "the composite stays hidden on levels 1 and 2")
	assert_eq(fluid.fluid_drop_count(), 0, "no blobs are drawn without blood")

	var level := LevelDef.new()
	level.id = &"level_3"
	level.vfx_tint = _blood_tint()
	LevelLibrary.activate(level)
	assert_true(fluid.is_fluid_active(), "the blood level's tint opens the fluid gate")
	assert_true(fluid.refresh(), "refresh draws on the blood level")
	assert_true(fluid.layer_visible(), "the composite becomes visible on the blood level")

	_settings.gore_intensity = 0
	fluid.refresh()
	assert_false(fluid.is_fluid_active(), "gore intensity 0 turns the fluid layer off")
	assert_false(fluid.layer_visible(), "the composite hides when gore is off")


func test_metaball_pass_reads_gore_particles() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()
	var fluid := _add_fluid()

	fluid.refresh()
	assert_eq(fluid.particle_source(), gore.particles, "the fluid reads the gore particle store")
	assert_eq(fluid.fluid_drop_count(), 0, "no blobs before anything bleeds")
	assert_not_null(fluid.metaball_viewport(), "the half-res buffer exists")
	assert_not_null(fluid.metaball_material(), "the metaball material exists")
	var buffer_param: Variant = fluid.metaball_material().get_shader_parameter("buffer_tex")
	assert_true(buffer_param is ViewportTexture, "the metaball shader samples the offscreen buffer")
	assert_eq(buffer_param, fluid.metaball_texture(), "the shader reads the buffer's own texture")

	EventBus.enemy_destroyed.emit(&"dart", Vector2(420, 200), 10)
	gore.particles.advance(STEP_DT)
	assert_true(fluid.refresh(), "the fluid layer refreshes after a death")
	assert_not_null(fluid.source_multimesh(), "the pass found the rendered gore MultiMesh")
	assert_gt(fluid.fluid_drop_count(), 0, "live droplets become metaball blobs")
	assert_eq(fluid.fluid_drop_count(), mini(gore.particles.live_count(), fluid.drop_budget()),
		"the pass copies the live gore batch up to its budget")


func test_flow_shader_compiles_and_has_flow_params() -> void:
	var flow: Shader = load(GoreFluid.FLOW_SHADER)
	assert_not_null(flow, "blood_flow.gdshader loads and compiles")
	var flow_uniforms := _uniform_names(flow)
	for required in ["blood_color", "blood_dark", "flow_dir", "flow_speed", "noise_scale",
			"gloss", "pulse_speed", "pulse_amount", "opacity"]:
		assert_has(flow_uniforms, required, "blood_flow exposes %s" % required)

	var metaball: Shader = load(GoreFluid.METABALL_SHADER)
	assert_not_null(metaball, "blood_metaball.gdshader loads and compiles")
	var metaball_uniforms := _uniform_names(metaball)
	for required in ["buffer_tex", "blood_color", "blood_dark", "threshold",
			"edge_softness", "gloss", "specular"]:
		assert_has(metaball_uniforms, required, "blood_metaball exposes %s" % required)


func test_fluid_stays_within_budget() -> void:
	_settings.gore_intensity = 3
	VFX.use_tint(_blood_tint())
	var gore := _add_gore()
	var fluid := _add_fluid()

	for i in 120:
		EventBus.enemy_destroyed.emit(&"dart", Vector2(200 + (i % 7) * 40, 180), 10)
	gore.particles.advance(STEP_DT)
	fluid.refresh()

	assert_eq(fluid.drop_budget(), GoreFluid.MAX_FLUID_DROPS, "high intensity uses the full cap")
	assert_lte(fluid.fluid_drop_count(), GoreFluid.MAX_FLUID_DROPS,
		"fluid blobs never exceed the hard cap")
	assert_lte(fluid.fluid_drop_count(), fluid.drop_budget(), "blobs stay inside the scaled budget")

	var size := fluid.buffer_size()
	assert_lte(size.x, GoreFluid.MAX_BUFFER_WIDTH, "buffer width is bounded")
	assert_lte(size.y, GoreFluid.MAX_BUFFER_HEIGHT, "buffer height is bounded")

	_settings.gore_intensity = 2
	fluid.refresh()
	assert_eq(fluid.drop_budget(), int(floor(float(GoreFluid.MAX_FLUID_DROPS) * 0.6)),
		"medium intensity scales the fluid cap")
	assert_lte(fluid.fluid_drop_count(), fluid.drop_budget(), "medium blobs stay inside budget")

	_settings.gore_intensity = 1
	fluid.refresh()
	assert_eq(fluid.drop_budget(), int(floor(float(GoreFluid.MAX_FLUID_DROPS) * 0.25)),
		"low intensity scales the fluid cap")
	assert_lte(fluid.fluid_drop_count(), fluid.drop_budget(), "low blobs stay inside budget")
