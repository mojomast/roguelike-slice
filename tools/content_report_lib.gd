class_name ContentReportLib
extends RefCounted
## Read-only helpers for tools/content_report.gd: count .tres files in a folder
## and render the counts as a markdown table. No scene tree access, so the
## counting and formatting are unit-testable headless.

## Every content folder the report covers, in print order.
const DATA_FOLDERS := [
	"res://data/upgrades",
	"res://data/modifiers",
	"res://data/enemies",
	"res://data/bosses",
	"res://data/weapons",
	"res://data/fusion/recipes",
	"res://data/patterns",
	"res://data/levels",
	"res://data/typing/words",
]

const RESOURCE_EXTENSION := ".tres"
const TABLE_HEADER := "| Folder | Resources |"
const TABLE_DIVIDER := "| --- | ---: |"


## Content folders the report covers, in print order.
static func data_folders() -> PackedStringArray:
	return PackedStringArray(DATA_FOLDERS)


## Sorted .tres paths directly inside `dir`. Missing folders yield an empty
## list so a vanished content folder is reported as zero, not a crash.
static func resource_paths(dir: String) -> PackedStringArray:
	var paths := PackedStringArray()
	var access := DirAccess.open(dir)
	if access == null:
		return paths
	for file: String in access.get_files():
		if file.ends_with(RESOURCE_EXTENSION):
			paths.append(dir.path_join(file))
	paths.sort()
	return paths


## Number of .tres files directly inside `dir`; 0 if the folder is missing.
static func count_resources(dir: String) -> int:
	return resource_paths(dir).size()


## Markdown table for rows of `{folder: String, count: int}` dictionaries.
static func format_table(rows: Array) -> String:
	var lines := PackedStringArray()
	lines.append(TABLE_HEADER)
	lines.append(TABLE_DIVIDER)
	for row_value in rows:
		var row: Dictionary = row_value
		lines.append("| %s | %d |" % [
			String(row.get("folder", "")),
			int(row.get("count", 0)),
		])
	return "\n".join(lines)
