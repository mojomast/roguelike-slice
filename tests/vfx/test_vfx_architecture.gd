extends GutTest
## VFX-GREP: gameplay code names effect ids and goes through VFX (VfxBus).
## Only the VFX system (src/vfx/) and the cloud-GPU field (src/gpu_fx/) may
## construct VfxInstance or raw *Particles2D nodes; everywhere else that would
## bypass pooling, the tint and the event binder.

const SRC := "res://src"
const SKIP_DIRS: Array[String] = ["res://src/vfx", "res://src/gpu_fx"]
const FORBIDDEN: Array[String] = ["VfxInstance.new", "GPUParticles2D.new", "CPUParticles2D.new"]
const MIN_SCANNED := 100

var _scanned: Array[String] = []


func _walk(dir: String) -> void:
	var subs := DirAccess.get_directories_at(dir)
	subs.sort()
	for sub: String in subs:
		var path := dir.path_join(sub)
		if path in SKIP_DIRS:
			continue
		_walk(path)
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for file: String in files:
		if file.ends_with(".gd"):
			_scanned.append(dir.path_join(file))


## Every .gd path under res://src that gameplay code may own.
func _scan() -> PackedStringArray:
	_scanned.clear()
	_walk(SRC)
	var hits := PackedStringArray()
	for path: String in _scanned:
		var text := FileAccess.get_file_as_string(path)
		var lines := text.split("\n")
		for i in lines.size():
			for token: String in FORBIDDEN:
				if lines[i].contains(token):
					hits.append("%s:%d: %s" % [path, i + 1, lines[i].strip_edges()])
	return hits


func test_scan_covers_src() -> void:
	_scan()
	assert_gt(_scanned.size(), MIN_SCANNED,
		"the walker only found %d .gd files under %s; expected more than %d so an empty scan cannot pass"
		% [_scanned.size(), SRC, MIN_SCANNED])


func test_gameplay_never_instances_vfx_nodes() -> void:
	var hits := _scan()
	assert_gt(_scanned.size(), MIN_SCANNED,
		"scan visited %d .gd files, expected more than %d" % [_scanned.size(), MIN_SCANNED])
	assert_eq(hits.size(), 0,
		"gameplay outside src/vfx/ and src/gpu_fx/ must use VfxBus, not raw VFX nodes:\n%s"
		% "\n".join(hits))
