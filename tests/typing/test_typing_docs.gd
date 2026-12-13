extends GutTest
## TYP-DOC contract tests: docs/TYPING.md exists, names every module under
## src/typing/ and every typing content folder, lists the four difficulties,
## and contains no absolute paths or hosts.

const DOC_PATH := "res://docs/TYPING.md"
const MODULE_DIR := "res://src/typing"
const CONTENT_FOLDERS: Array[String] = [
	"data/typing/difficulty",
	"data/typing/words",
	"data/typing/rewards",
	"assets/ui/typing",
]
const DIFFICULTY_NAMES: Array[String] = ["Super Easy", "Easy", "Medium", "Hard"]
const FORBIDDEN_PATTERNS: Array[String] = [
	"https?://",
	"ftp://",
	"localhost",
	"\\b\\d{1,3}(\\.\\d{1,3}){3}\\b",
	"/home/",
	"/Users/",
	"[A-Za-z]:[\\\\/]",
]


func _read_doc() -> String:
	assert_true(FileAccess.file_exists(DOC_PATH), "docs/TYPING.md exists")
	if not FileAccess.file_exists(DOC_PATH):
		return ""
	var file := FileAccess.open(DOC_PATH, FileAccess.READ)
	assert_not_null(file, "docs/TYPING.md opens for reading")
	if file == null:
		return ""
	var text := file.get_as_text()
	file.close()
	return text


func test_typing_doc_exists_and_names_every_module() -> void:
	var doc := _read_doc()
	assert_false(doc.is_empty(), "the typing guide is not empty")
	var dir := DirAccess.open(MODULE_DIR)
	assert_not_null(dir, "src/typing/ is readable")
	if dir == null:
		return
	var modules := 0
	for file_name in dir.get_files():
		if not file_name.ends_with(".gd"):
			continue
		modules += 1
		assert_true(
			doc.contains(file_name),
			"the module map names src/typing/%s" % file_name
		)
	assert_gte(modules, 10, "the doc covers every shipped typing module")
	for folder in CONTENT_FOLDERS:
		assert_true(doc.contains(folder), "the doc names %s" % folder)


func test_doc_lists_the_four_difficulties() -> void:
	var doc := _read_doc()
	for name in DIFFICULTY_NAMES:
		assert_true(doc.contains(name), "the difficulty table lists %s" % name)
	for id in ["super_easy", "easy", "medium", "hard"]:
		assert_true(doc.contains(id), "the doc names the %s id" % id)


func test_doc_has_no_absolute_paths_or_hosts() -> void:
	var doc := _read_doc()
	assert_false(doc.is_empty(), "the typing guide has content to scan")
	for pattern in FORBIDDEN_PATTERNS:
		var regex := RegEx.new()
		var compiled := regex.compile(pattern)
		assert_eq(compiled, OK, "pattern %s compiles" % pattern)
		if compiled != OK:
			continue
		var match_result := regex.search(doc)
		assert_null(
			match_result,
			"the doc contains no match for forbidden pattern %s" % pattern
		)
