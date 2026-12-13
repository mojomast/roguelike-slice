extends GutTest
## DOC-12 guard: every module row in docs/MODULES.md points at a real script
## under src/ and the file declares the listed class_name. The doc may later
## mark a module "wired (where)"; that is fine, the guard only checks the file.

const DOC_PATH := "res://docs/MODULES.md"
const SRC_PREFIX := "src/"
const SCRIPT_SUFFIX := ".gd"


func test_modules_doc_lists_every_standalone_module() -> void:
	assert_true(FileAccess.file_exists(DOC_PATH), "docs/MODULES.md must exist")
	var file := FileAccess.open(DOC_PATH, FileAccess.READ)
	assert_not_null(file, "docs/MODULES.md must be readable")
	if file == null:
		return
	var doc := file.get_as_text()
	file.close()

	var rows := _module_rows(doc)
	assert_gt(rows.size(), 0, "MODULES.md must list at least one standalone module")

	for row: Dictionary in rows:
		var path := String(row["file"])
		var klass := String(row["class_name"])
		var res_path := "res://" + path
		assert_ne(klass, "", "%s row must name a class_name" % path)
		assert_true(FileAccess.file_exists(res_path), "%s must exist under src/" % path)
		var source := FileAccess.get_file_as_string(res_path)
		assert_string_contains(source, "class_name " + klass,
			"%s must declare class_name %s" % [path, klass])


func _module_rows(doc: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for raw_line: String in doc.split("\n"):
		var line := raw_line.strip_edges()
		if not line.begins_with("|"):
			continue
		var cells := line.split("|", false)
		if cells.size() < 2:
			continue
		var path := String(cells[0]).strip_edges().trim_prefix("`").trim_suffix("`")
		var klass := String(cells[1]).strip_edges().trim_prefix("`").trim_suffix("`")
		if not path.begins_with(SRC_PREFIX) or not path.ends_with(SCRIPT_SUFFIX):
			continue
		rows.append({"file": path, "class_name": klass})
	return rows
