extends GutTest
## TOOL-1: the headless content report counts resources and formats a markdown
## table without writing anything. Fixtures live in user://.

const FIXTURE_DIR := "user://test_content_report_fixtures"


func before_each() -> void:
	_clear()


func after_each() -> void:
	_clear()


func test_count_resources_counts_tres_files() -> void:
	_make_dir(FIXTURE_DIR)
	_write(FIXTURE_DIR.path_join("alpha.tres"))
	_write(FIXTURE_DIR.path_join("beta.tres"))
	_write(FIXTURE_DIR.path_join("notes.txt"))
	assert_eq(ContentReportLib.count_resources(FIXTURE_DIR), 2, "only .tres files count")
	assert_eq(ContentReportLib.count_resources(FIXTURE_DIR.path_join("missing")), 0,
		"a missing folder counts zero")


func test_format_table_is_markdown() -> void:
	var rows: Array = [
		{"folder": "res://data/upgrades", "count": 3},
		{"folder": "res://data/enemies", "count": 0},
	]
	var table := ContentReportLib.format_table(rows)
	assert_string_contains(table, "| Folder | Resources |")
	assert_string_contains(table, "| --- | ---: |")
	assert_string_contains(table, "| res://data/upgrades | 3 |")
	assert_string_contains(table, "| res://data/enemies | 0 |")
	assert_eq(table.split("\n").size(), 4, "header, divider and two rows")


func test_every_data_folder_has_at_least_one_resource() -> void:
	for folder: String in ContentReportLib.data_folders():
		assert_gt(ContentReportLib.count_resources(folder), 0,
			"%s ships at least one .tres" % folder)


func _make_dir(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)


func _write(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	if file == null:
		return
	file.store_string("")
	file.close()


func _clear() -> void:
	if not DirAccess.dir_exists_absolute(FIXTURE_DIR):
		return
	for file: String in DirAccess.get_files_at(FIXTURE_DIR):
		DirAccess.remove_absolute(FIXTURE_DIR.path_join(file))
	DirAccess.remove_absolute(FIXTURE_DIR)
