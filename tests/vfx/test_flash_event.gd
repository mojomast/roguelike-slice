extends GutTest
## VFX-11: flash a target through the shared hit_flash instance uniform,
## dissolve from solid to gone and report completion, and let the shield
## shader hold eight independent ripple slots.


func test_flash_uses_instance_uniform() -> void:
	var target := Sprite2D.new()
	add_child_autofree(target)
	var shared: ShaderMaterial = load("res://assets/vfx/materials/hit_flash.tres")
	target.material = shared

	var block := FlashEventBlock.new()
	add_child_autofree(block)
	var bdef := VfxBlockDef.new()
	bdef.block = &"flash_event"
	bdef.params = {"duration": 0.1, "strength": 0.75}
	block.setup(bdef, null)
	block.start({"target": target})

	assert_same(target.material, shared, "the shared material is never swapped")
	assert_almost_eq(float(target.get_instance_shader_parameter(&"flash")), 0.75, 0.001)

	block.tick(0.1)
	assert_almost_eq(float(target.get_instance_shader_parameter(&"flash")), 0.0, 0.001)
	assert_true(block.is_finished())
	assert_same(target.material, shared, "the shared material is never duplicated")


func test_dissolve_completes() -> void:
	var block := DissolveBlock.new()
	add_child_autofree(block)
	var bdef := VfxBlockDef.new()
	bdef.block = &"dissolve"
	bdef.params = {"duration": 0.5}
	block.setup(bdef, null)
	watch_signals(block)
	block.start({})

	assert_false(block.is_finished())
	assert_almost_eq(block.progress, 0.0, 0.001)

	block.tick(0.25)
	assert_almost_eq(block.progress, 0.5, 0.01)
	assert_false(block.is_finished())

	block.tick(0.25)
	assert_almost_eq(block.progress, 1.0, 0.001)
	assert_true(block.is_finished(), "the pool may reclaim the instance")
	assert_signal_emitted(block, "completed")
	assert_almost_eq(float(block.get_instance_shader_parameter(&"dissolve")), 1.0, 0.001)


func test_shield_supports_eight_ripples() -> void:
	var shader: Shader = load("res://assets/vfx/shaders/shield.gdshader")
	assert_not_null(shader)
	var hits_entry: Dictionary = {}
	for entry in shader.get_shader_uniform_list():
		if String(entry.get("name", "")) == "hits":
			hits_entry = entry
	assert_false(hits_entry.is_empty(), "the shield exposes a ripple array")
	assert_eq(int(hits_entry.get("type", -1)), typeof(PackedVector4Array()),
		"ripples are vec4 (uv.x, uv.y, age, strength)")

	var source := FileAccess.get_file_as_string("res://assets/vfx/shaders/shield.gdshader")
	assert_true(source.contains("hits[8]"), "the shield declares eight slots")
	assert_true(source.contains("i < 8"), "the shield reads every slot")

	var mat: ShaderMaterial = (load("res://assets/vfx/materials/shield.tres") as ShaderMaterial).duplicate()
	var hits := PackedVector4Array()
	for i in 8:
		hits.append(Vector4(0.1 * i, 0.5, float(i), 1.0))
	mat.set_shader_parameter("hits", hits)
	var read: PackedVector4Array = mat.get_shader_parameter("hits")
	assert_eq(read.size(), 8)
	for i in 8:
		assert_almost_eq(read[i].x, 0.1 * i, 0.001, "ripple %d keeps its origin" % i)
		assert_almost_eq(read[i].z, float(i), 0.001, "ripple %d keeps its time" % i)
