extends GutTest
## Boss beam VfxDef uses the plasma shader material on its beam_core block
## and spawns/releases cleanly through the VFX pool in headless mode.

const Util := preload("res://tests/vfx/vfx_test_util.gd")
const BOSS_BEAM_DEF_PATH := "res://data/vfx/defs/boss_beam.tres"
const WARNING_BEAM_DEF_PATH := "res://data/vfx/defs/boss_beam_warning.tres"
const PLASMA_MATERIAL_PATH := "res://assets/vfx/materials/beam_plasma.tres"
const PLASMA_SHADER_PATH := "res://assets/vfx/shaders/plasma.gdshader"
const WARNING_MATERIAL_PATH := "res://assets/vfx/materials/beam_warning.tres"

const EXPECTED_WIDTH := 34.0
const EXPECTED_GROW := 0.08
const EXPECTED_LIFETIME := 0.4
const TEST_BEAM_LENGTH := 800.0
const TICK_RELEASE_SECONDS := 0.6


func _find_beam_core_block(def: VfxDef) -> VfxBlockDef:
	for b: VfxBlockDef in def.blocks:
		if b.block == &"beam_core":
			return b
	return null


func _instance_for_handle(bus: VfxBus, handle: int) -> VfxInstance:
	var slot: int = handle / 65536 - 1
	if slot < 0 or slot >= bus.get_child_count():
		return null
	return bus.get_child(slot) as VfxInstance


func test_boss_beam_uses_plasma_material() -> void:
	var def: VfxDef = load(BOSS_BEAM_DEF_PATH) as VfxDef
	assert_not_null(def, "boss_beam.tres loads as VfxDef")
	assert_eq(def.id, &"boss_beam", "def id is boss_beam")

	var beam_block: VfxBlockDef = _find_beam_core_block(def)
	assert_not_null(beam_block, "boss_beam defines a beam_core block")

	var mat: ShaderMaterial = beam_block.material as ShaderMaterial
	assert_not_null(mat, "beam_core block has a ShaderMaterial")
	assert_eq(mat.resource_path, PLASMA_MATERIAL_PATH,
		"boss_beam beam_core uses beam_plasma.tres")
	assert_not_null(mat.shader, "plasma material references a shader")
	assert_eq(mat.shader.resource_path, PLASMA_SHADER_PATH,
		"plasma material uses plasma.gdshader")

	assert_almost_eq(float(beam_block.params.get("width", 0.0)), EXPECTED_WIDTH, 0.001,
		"boss_beam preserves width")
	assert_almost_eq(float(beam_block.params.get("grow", -1.0)), EXPECTED_GROW, 0.001,
		"boss_beam preserves grow timing")
	assert_almost_eq(def.lifetime, EXPECTED_LIFETIME, 0.001,
		"boss_beam preserves lifetime")

	var warn_def: VfxDef = load(WARNING_BEAM_DEF_PATH) as VfxDef
	assert_not_null(warn_def, "boss_beam_warning.tres loads")
	var warn_block: VfxBlockDef = _find_beam_core_block(warn_def)
	assert_not_null(warn_block, "boss_beam_warning defines a beam_core block")
	assert_eq(warn_block.material.resource_path, WARNING_MATERIAL_PATH,
		"boss_beam_warning keeps beam_warning.tres")


func test_boss_beam_still_spawns_from_pool() -> void:
	var bus: VfxBus = VfxBus.new()
	add_child(bus)

	var handle: int = bus.play(&"boss_beam", Vector2(640.0, 360.0), {
		"rotation": PI,
		"length": TEST_BEAM_LENGTH,
	})
	assert_gt(handle, 0, "boss_beam spawns from pool with valid handle")
	assert_true(bus.is_alive(handle), "boss_beam handle is alive after spawn")

	var inst: VfxInstance = _instance_for_handle(bus, handle)
	assert_not_null(inst, "pooled VfxInstance node exists")
	assert_true(inst.active, "pooled VfxInstance is active")

	var beam: BeamCoreBlock = null
	for b: VfxBlock in inst.blocks:
		if b is BeamCoreBlock:
			beam = b as BeamCoreBlock
			break
	assert_not_null(beam, "spawned boss_beam contains a BeamCoreBlock")
	var mat: ShaderMaterial = beam.material as ShaderMaterial
	assert_not_null(mat, "runtime BeamCoreBlock has duplicated ShaderMaterial")
	assert_eq(mat.shader.resource_path, PLASMA_SHADER_PATH,
		"runtime BeamCoreBlock runs plasma.gdshader")
	assert_almost_eq(beam.scale.x, TEST_BEAM_LENGTH, 0.01,
		"runtime BeamCoreBlock applies requested length")
	assert_almost_eq(float(mat.get_shader_parameter("length_px")), TEST_BEAM_LENGTH, 0.01,
		"runtime plasma shader receives length_px")

	Util.tick_all(bus, TICK_RELEASE_SECONDS)
	assert_false(bus.is_alive(handle), "boss_beam releases back to pool after lifetime")
	assert_false(inst.active, "pooled VfxInstance becomes inactive after release")
	assert_eq(int(bus.stats().alive.get(&"boss_beam", 0)), 0,
		"pool reports zero live boss_beam instances after release")

	bus.free()
	assert_false(is_instance_valid(inst), "pooled VfxInstance frees cleanly with its bus")
