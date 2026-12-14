extends GutTest
## The Web export has no RenderingDevice (Compatibility renderer, no Vulkan compute), so any
## script that names RenderingDevice, the RD* classes, Texture2DRD or
## RenderingServer.get_rendering_device() fails to compile in a browser and takes every script
## that depends on it down with it. The only places allowed to name them are the compute backend
## (loaded by path, and only when RenderDeviceProbe.has_device() is true) and the probe itself.
## Use RenderDeviceProbe.has_device() everywhere else. See docs/RELEASING.md.

const ALLOWED := [
	"res://src/gpu_fx/gpu_field_compute.gd",
	"res://src/gpu_fx/render_device_probe.gd",
]
const FORBIDDEN := ["RenderingDevice", "get_rendering_device", "Texture2DRD", "RDShaderFile", "RDShaderSPIRV", "RDUniform", "RDTextureFormat", "RDSamplerState", "RDPipeline"]
## GpuFieldCompute extends the RenderingDevice code, so naming it statically has the same effect.
const FORBIDDEN_CLASS_REFS := ["GpuFieldCompute"]


func _gd_files(dir: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_gd_files(dir.path_join(d)))
	return out


func _code_lines(path: String) -> PackedStringArray:
	var lines := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var code := line.split("#")[0]
		if code.strip_edges() != "":
			lines.append(code)
	return lines


func test_only_the_compute_backend_names_renderingdevice_types() -> void:
	var offenders: Array[String] = []
	for path in _gd_files("res://src"):
		if path in ALLOWED:
			continue
		for line in _code_lines(path):
			for token in FORBIDDEN:
				if line.contains(token):
					offenders.append("%s: %s" % [path, token])
	assert_eq(offenders, [], "These scripts name RenderingDevice APIs and will not compile in the Web export; use RenderDeviceProbe.has_device() (docs/RELEASING.md)")


func test_nothing_but_the_compute_backend_names_it_statically() -> void:
	var offenders: Array[String] = []
	for path in _gd_files("res://src"):
		if path in ALLOWED:
			continue
		for line in _code_lines(path):
			for token in FORBIDDEN_CLASS_REFS:
				if line.contains(token):
					offenders.append("%s: %s" % [path, token])
	assert_eq(offenders, [], "Load gpu_field_compute.gd by path instead of naming GpuFieldCompute (docs/RELEASING.md)")


func test_probe_is_false_without_a_rendering_device() -> void:
	if DisplayServer.get_name() == "headless":
		assert_false(RenderDeviceProbe.has_device(), "headless has no RenderingDevice")
	else:
		assert_typeof(RenderDeviceProbe.has_device(), TYPE_BOOL)


func test_web_preset_is_single_threaded_and_embeds_nothing_extra() -> void:
	var cfg := ConfigFile.new()
	assert_eq(cfg.load("res://export_presets.cfg"), OK, "export_presets.cfg loads")
	var names := {}
	for section in cfg.get_sections():
		if cfg.has_section_key(section, "name"):
			names[cfg.get_value(section, "name")] = section
	for needed in ["Windows Desktop", "Linux", "Web"]:
		assert_true(names.has(needed), "export preset '%s' exists" % needed)
	if names.has("Web"):
		var opts: String = str(names["Web"]) + ".options"
		assert_false(bool(cfg.get_value(opts, "variant/thread_support", true)), "Web is exported single-threaded (no SharedArrayBuffer or COOP/COEP headers needed)")
		assert_false(bool(cfg.get_value(opts, "variant/extensions_support", true)), "Web has no GDExtension support")
