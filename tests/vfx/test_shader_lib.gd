extends GutTest

const SHADER_DIR := "res://assets/vfx/shaders"
const LIB_DIR := "res://assets/vfx/shaders/lib"
const MATERIAL_DIR := "res://assets/vfx/materials"


func test_includes_are_guarded() -> void:
	var files := DirAccess.get_files_at(LIB_DIR)
	assert_gte(files.size(), 6)
	for f in files:
		if f.ends_with(".gdshaderinc"):
			var text := FileAccess.get_file_as_string(LIB_DIR + "/" + f)
			assert_true(text.contains("#ifndef") and text.contains("#endif"), "%s has include guards" % f)


func test_every_shader_parses_and_exposes_uniforms() -> void:
	for f in DirAccess.get_files_at(SHADER_DIR):
		if not f.ends_with(".gdshader"):
			continue
		var shader: Shader = load(SHADER_DIR + "/" + f)
		assert_not_null(shader, f)
		assert_gt(shader.get_shader_uniform_list().size(), 0, "%s compiled with uniforms" % f)


func test_materials_reference_shaders() -> void:
	for f in DirAccess.get_files_at(MATERIAL_DIR):
		if f.ends_with(".tres"):
			var mat: ShaderMaterial = load(MATERIAL_DIR + "/" + f)
			assert_not_null(mat.shader, "%s has a shader" % f)
