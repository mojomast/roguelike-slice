class_name StringTable
extends RefCounted
## Standalone localisation lookup. No UI, no autoload, headless-safe.
##
## A table holds one Dictionary per locale code (key -> template String) and an
## active locale. `tr_key` resolves a key through the active locale, then
## DEFAULT_LOCALE, then the key itself. Templates support `{name}` placeholders
## and simple plurals: when the args carry `count`, the key is looked up as
## `key#one` / `key#other` according to the locale's plural rule.
##
## The plural rule hook is `PLURAL_RULES`: a locale code maps to either a rule
## id (`one_other`, `always_other`) or a Callable taking the count and returning
## `one` / `other`. Locales without an entry use English rules (one for |n| == 1).
##
## JSON files are a top-level object of locale code -> key -> template String.
## Non-string values are rejected (skipped on load, refused on save).

const DEFAULT_LOCALE := "en"
const PLURAL_ONE := "one"
const PLURAL_OTHER := "other"
const PLURAL_RULE_ONE_OTHER := "one_other"
const PLURAL_RULE_ALWAYS_OTHER := "always_other"

## Locale -> rule id or Callable. Extend this to teach the table another rule.
const PLURAL_RULES := {
	"en": PLURAL_RULE_ONE_OTHER,
	"ja": PLURAL_RULE_ALWAYS_OTHER,
	"zh": PLURAL_RULE_ALWAYS_OTHER,
}

const PLURAL_SEPARATOR := "#"
const JSON_INDENT := "  "

var _locales: Dictionary = {}
var _active: String = DEFAULT_LOCALE
var _missing: Array[String] = []


## Adds or merges entries into a locale. Only String keys and values are kept;
## anything else is ignored so a bad content file cannot poison the table.
func add_locale(code: String, entries: Dictionary) -> void:
	var table := _table(code)
	for key in entries:
		var value: Variant = entries[key]
		if typeof(value) != TYPE_STRING:
			continue
		table[String(key)] = value


## Switches the active locale. Unknown codes are allowed: lookups fall through
## to DEFAULT_LOCALE and then to the key itself.
func set_locale(code: String) -> void:
	_active = code


func active_locale() -> String:
	return _active


func has_locale(code: String) -> bool:
	return _locales.has(code)


## Translates `key` in the active locale with `{name}` substitution and plural
## selection via the `count` arg. Records a miss when nothing resolves.
func tr_key(key: String, args: Dictionary = {}) -> String:
	var template: Variant = _resolve_template(key, args)
	if template == null:
		_record_missing(key)
		return key
	return _format(String(template), args)


## Every key that fell all the way through since the last clear, in first-seen
## order and without duplicates.
func missing_keys() -> Array[String]:
	return _missing.duplicate()


func clear_missing_keys() -> void:
	_missing.clear()


## Fraction of DEFAULT_LOCALE's keys that `code` also provides, 0..1.
## A locale without a default to compare against reports 1.0.
func coverage(code: String) -> float:
	var base: Dictionary = _locales.get(DEFAULT_LOCALE, {})
	if base.is_empty():
		return 1.0
	if not _locales.has(code):
		return 0.0
	var other: Dictionary = _locales[code]
	var hits := 0
	for key in base:
		if other.has(key):
			hits += 1
	return float(hits) / float(base.size())


## Loads a locale JSON file, merging its entries into the table. Returns OK on
## success, ERR_FILE_NOT_FOUND, ERR_PARSE_ERROR or ERR_INVALID_DATA (the
## top-level shape is not locale -> entries).
func load_json(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	var err := json.parse(text)
	if err != OK:
		return err
	var data: Variant = json.data
	if typeof(data) != TYPE_DICTIONARY:
		return ERR_INVALID_DATA
	for code in data:
		var entries: Variant = data[code]
		if typeof(entries) != TYPE_DICTIONARY:
			continue
		add_locale(String(code), entries)
	return OK


## Writes every locale as sorted, indented JSON. Non-string templates (never
## stored by add_locale) make this refuse with ERR_INVALID_DATA.
func save_json(path: String) -> Error:
	for code in _locales:
		var entries: Dictionary = _locales[code]
		for key in entries:
			if typeof(entries[key]) != TYPE_STRING:
				return ERR_INVALID_DATA
	var dir := path.get_base_dir()
	if dir != "" and not DirAccess.dir_exists_absolute(dir):
		var made := DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			return made
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(_locales, JSON_INDENT, true))
	file.close()
	return OK


## Plural category for a locale and count. Reads the PLURAL_RULES hook, so a
## Callable rule can replace the built-in ids.
static func plural_category(locale: String, count: int) -> String:
	var rule: Variant = PLURAL_RULES.get(locale, PLURAL_RULES.get(DEFAULT_LOCALE))
	if typeof(rule) == TYPE_CALLABLE:
		return String((rule as Callable).call(count))
	var rule_id := String(rule)
	if rule_id == PLURAL_RULE_ALWAYS_OTHER:
		return PLURAL_OTHER
	if rule_id == PLURAL_RULE_ONE_OTHER:
		return PLURAL_ONE if absi(count) == 1 else PLURAL_OTHER
	return PLURAL_ONE if absi(count) == 1 else PLURAL_OTHER


func _resolve_template(key: String, args: Dictionary) -> Variant:
	var candidates: Array[String] = []
	if args.has("count"):
		var category := plural_category(_active, int(args["count"]))
		candidates.append(_plural_key(key, category))
		if category != PLURAL_OTHER:
			candidates.append(_plural_key(key, PLURAL_OTHER))
	candidates.append(key)

	var locales: Array[String] = [_active]
	if _active != DEFAULT_LOCALE:
		locales.append(DEFAULT_LOCALE)
	for locale in locales:
		for candidate in candidates:
			var found: Variant = _lookup(locale, candidate)
			if found != null:
				return found
	return null


func _lookup(locale: String, key: String) -> Variant:
	if not _locales.has(locale):
		return null
	var table: Dictionary = _locales[locale]
	if not table.has(key):
		return null
	var value: Variant = table[key]
	return value if typeof(value) == TYPE_STRING else null


func _table(code: String) -> Dictionary:
	if not _locales.has(code):
		_locales[code] = {}
	var table: Dictionary = _locales[code]
	return table


func _plural_key(key: String, category: String) -> String:
	return key + PLURAL_SEPARATOR + category


func _format(template: String, args: Dictionary) -> String:
	var out := template
	for name in args:
		out = out.replace("{%s}" % String(name), _stringify(args[name]))
	return out


func _stringify(value: Variant) -> String:
	if typeof(value) == TYPE_STRING_NAME:
		return String(value)
	return str(value)


func _record_missing(key: String) -> void:
	if _missing.has(key):
		return
	_missing.append(key)
