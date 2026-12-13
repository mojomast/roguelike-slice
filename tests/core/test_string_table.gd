extends GutTest
## StringTable: locale fallback, placeholders/plurals, missing-key tracking and
## coverage. Every test builds a fresh table; JSON round-trips use a temp file.

const TEMP := "user://test_string_table.json"


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func test_lookup_falls_back_to_default_locale() -> void:
	var table := StringTable.new()
	table.add_locale("en", {"greeting": "Hello", "only_en": "English only"})
	table.add_locale("fr", {"greeting": "Bonjour"})

	table.set_locale("fr")
	assert_eq(table.tr_key("greeting"), "Bonjour", "active locale wins")
	assert_eq(table.tr_key("only_en"), "English only", "falls back to the default locale")
	assert_eq(table.tr_key("nowhere"), "nowhere", "unknown keys render themselves")

	table.set_locale("de")
	assert_eq(table.tr_key("greeting"), "Hello", "unregistered locales use the default locale")
	assert_eq(table.tr_key("nowhere"), "nowhere", "the key is the last resort")

	table.set_locale("en")
	assert_eq(table.tr_key("greeting"), "Hello")

	var dirty := StringTable.new()
	dirty.add_locale("en", {"good": "Keep", "bad": 7})
	dirty.set_locale("en")
	assert_eq(dirty.tr_key("good"), "Keep")
	assert_eq(dirty.tr_key("bad"), "bad", "non-string values are rejected")


func test_format_placeholders_and_plurals() -> void:
	var table := StringTable.new()
	table.add_locale("en", {
		"hello": "Hello, {name}!",
		"score": "{who} scored {points}",
		"ship#one": "{count} ship",
		"ship#other": "{count} ships",
	})
	table.add_locale("fr", {
		"ship#one": "{count} vaisseau",
		"ship#other": "{count} vaisseaux",
	})
	table.set_locale("en")
	assert_eq(table.tr_key("hello", {"name": "Ada"}), "Hello, Ada!")
	assert_eq(table.tr_key("score", {"who": "Ada", "points": 3}), "Ada scored 3")
	assert_eq(table.tr_key("hello"), "Hello, {name}!", "unknown placeholders stay put")
	assert_eq(table.tr_key("ship", {"count": 1}), "1 ship")
	assert_eq(table.tr_key("ship", {"count": 0}), "0 ships")
	assert_eq(table.tr_key("ship", {"count": 5}), "5 ships")
	assert_eq(table.tr_key("ship", {"count": -1}), "-1 ship", "English rule uses |n| == 1")

	table.set_locale("fr")
	assert_eq(table.tr_key("ship", {"count": 1}), "1 vaisseau")
	assert_eq(table.tr_key("ship", {"count": 2}), "2 vaisseaux")

	table.add_locale("es", {"hello": "Hola, {name}!"})
	table.set_locale("es")
	assert_eq(table.tr_key("hello", {"name": "Ana"}), "Hola, Ana!")
	assert_eq(table.tr_key("ship", {"count": 1}), "1 ship", "plurals fall back to the default")
	assert_eq(table.tr_key("ship", {"count": 3}), "3 ships")

	table.add_locale("ja", {"ship#other": "{count} ships (ja)"})
	table.set_locale("ja")
	assert_eq(table.tr_key("ship", {"count": 1}), "1 ships (ja)", "PLURAL_RULES hook picks other")


func test_missing_keys_are_reported() -> void:
	var table := StringTable.new()
	table.add_locale("en", {"known": "Known", "only_en": "English"})
	table.add_locale("fr", {"known": "Connu"})
	table.set_locale("fr")

	assert_eq(table.missing_keys(), [] as Array[String])
	table.tr_key("missing_a")
	table.tr_key("missing_a")
	table.tr_key("only_en")
	table.tr_key("known")
	table.tr_key("missing_b")

	var expected: Array[String] = ["missing_a", "missing_b"]
	assert_eq(table.missing_keys(), expected, "only fully-missed keys, once each")

	table.clear_missing_keys()
	assert_eq(table.missing_keys(), [] as Array[String], "clearing starts a new window")

	table.set_locale("en")
	table.tr_key("only_en")
	assert_eq(table.missing_keys(), [] as Array[String], "default-locale hits are not misses")


func test_coverage_ratio() -> void:
	var table := StringTable.new()
	table.add_locale("en", {"a": "A", "b": "B", "c": "C", "d": "D"})
	table.add_locale("fr", {"a": "A", "c": "C"})

	assert_eq(table.coverage("en"), 1.0)
	assert_eq(table.coverage("fr"), 0.5)
	assert_eq(table.coverage("de"), 0.0, "unregistered locales cover nothing")
	assert_eq(StringTable.new().coverage("fr"), 1.0, "no default to measure against")

	assert_eq(table.save_json(TEMP), OK)
	var loaded := StringTable.new()
	assert_eq(loaded.load_json(TEMP), OK)
	loaded.set_locale("fr")
	assert_eq(loaded.coverage("fr"), 0.5, "round-tripped through JSON")
	assert_eq(loaded.tr_key("a"), "A")
	assert_eq(loaded.tr_key("b"), "B", "loaded table keeps the default fallback")
	assert_eq(loaded.load_json("user://definitely_missing_locale.json"), ERR_FILE_NOT_FOUND)
