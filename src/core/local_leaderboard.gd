class_name LocalLeaderboard
extends RefCounted
## Per-mode local top-N score table. Standalone and autoload-free: a later
## wiring ticket decides where it lives. Persistence is plain JSON through
## injectable paths so tests can use temp files and never touch user://.

const MAX_ENTRIES := 10
const NAME_MAX_LEN := 12
const DEFAULT_NAME := "PILOT"
const FORMAT_VERSION := 1

## mode -> Array[Dictionary], highest score first, ties oldest first.
var _modes: Dictionary = {}


## Inserts `entry` into `mode`'s table. Returns the 1-based rank when it
## placed, or -1 when it did not beat the current table.
func submit(mode: String, entry: Dictionary) -> int:
	var cleaned := _clean_entry(entry)
	var table: Array = _modes.get(mode, [])
	var at := _insert_index(table, cleaned)
	if at >= MAX_ENTRIES:
		return -1
	table.insert(at, cleaned)
	if table.size() > MAX_ENTRIES:
		table.resize(MAX_ENTRIES)
	_modes[mode] = table
	return at + 1


## The top `n` entries for `mode`, highest score first. Equal scores are
## ordered by older timestamp first. Returns copies so callers cannot mutate
## the live table.
func top(mode: String, n: int = MAX_ENTRIES) -> Array:
	var out: Array = []
	if n <= 0 or not _modes.has(mode):
		return out
	var table: Array = _modes[mode]
	var limit := mini(n, mini(table.size(), MAX_ENTRIES))
	for i in limit:
		var row: Dictionary = table[i]
		out.append(row.duplicate())
	return out


## The best entry for `mode`, or an empty Dictionary when it has none.
func personal_best(mode: String) -> Dictionary:
	var rows := top(mode, 1)
	if rows.is_empty():
		return {}
	var best: Dictionary = rows[0]
	return best


## Writes every mode's table as JSON. Returns false when the file cannot be
## opened for writing.
func save_json(path: String) -> bool:
	var payload := {"version": FORMAT_VERSION, "modes": _modes}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload))
	file.close()
	return true


## Loads tables from JSON, replacing the live ones only after the whole
## payload validates. A missing, unreadable, corrupt or wrongly-typed file
## returns false and keeps the existing entries untouched.
func load_json(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		return false
	var json := JSON.new()
	if json.parse(text) != OK:
		return false
	var parsed: Variant = json.data
	if not (parsed is Dictionary):
		return false
	var root: Dictionary = parsed
	var modes_value: Variant = root.get("modes", null)
	if not (modes_value is Dictionary):
		return false
	var modes: Dictionary = modes_value
	var staged: Dictionary = {}
	for mode_value: Variant in modes:
		if not (mode_value is String):
			return false
		var mode := String(mode_value)
		var rows_value: Variant = modes[mode_value]
		if not (rows_value is Array):
			return false
		var rows: Array = rows_value
		var staged_rows: Array = []
		for row_value: Variant in rows:
			if not (row_value is Dictionary):
				return false
			var row: Dictionary = row_value
			if not _is_valid_row(row):
				return false
			var cleaned := _clean_entry(row)
			staged_rows.insert(_insert_index(staged_rows, cleaned), cleaned)
		if staged_rows.size() > MAX_ENTRIES:
			staged_rows.resize(MAX_ENTRIES)
		staged[mode] = staged_rows
	_modes = staged
	return true


## Trims surrounding whitespace, drops control characters, caps the length and
## falls back to DEFAULT_NAME when nothing printable is left.
static func sanitise_name(raw: String) -> String:
	var cleaned := ""
	for i in raw.length():
		var ch := raw[i]
		var code := ch.unicode_at(0)
		if code < 32 or code == 127:
			continue
		cleaned += ch
	cleaned = cleaned.strip_edges()
	if cleaned.is_empty():
		return DEFAULT_NAME
	return cleaned.left(NAME_MAX_LEN)


static func _clean_entry(entry: Dictionary) -> Dictionary:
	return {
		"score": _as_int(entry.get("score", 0)),
		"seed": _as_int(entry.get("seed", 0)),
		"depth": _as_int(entry.get("depth", 0)),
		"timestamp": _as_int(entry.get("timestamp", 0)),
		"name": sanitise_name(str(entry.get("name", DEFAULT_NAME))),
		"difficulty": _difficulty_name(entry.get("difficulty", "normal")),
	}


static func _difficulty_name(value: Variant) -> String:
	if value is String or value is StringName:
		return DifficultyLevel.id_name(DifficultyLevel.from_name(String(value)))
	return DifficultyLevel.id_name(DifficultyLevel.Id.NORMAL)


static func _as_int(value: Variant) -> int:
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return int(value)
	return 0


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_valid_row(row: Dictionary) -> bool:
	for key: String in ["score", "seed", "depth", "timestamp"]:
		if not _is_number(row.get(key, null)):
			return false
	return typeof(row.get("name", null)) == TYPE_STRING


static func _insert_index(table: Array, entry: Dictionary) -> int:
	for i in table.size():
		var other: Dictionary = table[i]
		if _outranks(entry, other):
			return i
	return table.size()


static func _outranks(a: Dictionary, b: Dictionary) -> bool:
	var a_score := int(a.get("score", 0))
	var b_score := int(b.get("score", 0))
	if a_score != b_score:
		return a_score > b_score
	var a_time := int(a.get("timestamp", 0))
	var b_time := int(b.get("timestamp", 0))
	return a_time < b_time
