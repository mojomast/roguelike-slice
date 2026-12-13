extends GutTest
## Pressure card lint: data/pressure/*.tres are UpgradeDefs whose ids, glyphs,
## effects and descriptions stay consistent with their file names and each other.

const PRESSURE_DIR := "res://data/pressure"
const SRC_DIR := "res://src"
const ID_PREFIX := "pressure_"
const GLYPH_PREFIX := "P"
const PRESSURE_TAG := "pressure"
const SCORE_KEY := "score_mult"
const SCORE_MULT_MIN_EXCLUSIVE := 1.0
const SCORE_MULT_MAX := 2.0
const NUMBER_TOLERANCE := 0.001
## File names (e.g. "p3_foo.tres") exempt from a check because a real card fails
## it. Documented in docs/progress/TST-32.md. Empty unless a card truly fails.
const KNOWN_ISSUES: Array[String] = []

var _name_re := RegEx.create_from_string("^p(\\d+)_([a-z0-9_]+)\\.tres$")
var _pct_re := RegEx.create_from_string("(\\d+(?:\\.\\d+)?)\\s*%")
var _sec_re := RegEx.create_from_string("(\\d+(?:\\.\\d+)?)\\s*s\\b")


func _files() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(PRESSURE_DIR)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".tres"):
			out.append(f)
	out.sort()
	return out


func _load(file: String) -> UpgradeDef:
	return load("%s/%s" % [PRESSURE_DIR, file]) as UpgradeDef


func _gd_sources(path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub: String in dir.get_directories():
		_gd_sources("%s/%s" % [path, sub], out)
	for f: String in dir.get_files():
		if f.ends_with(".gd"):
			var fa := FileAccess.open("%s/%s" % [path, f], FileAccess.READ)
			if fa != null:
				out.append(fa.get_as_text())


func test_pressure_defs_load_with_matching_ids_and_glyphs() -> void:
	var files := _files()
	assert_gt(files.size(), 0, "pressure cards exist")
	var ids := {}
	var glyphs := {}
	var numbers: Array[int] = []
	for file: String in files:
		if file in KNOWN_ISSUES:
			continue
		var m := _name_re.search(file)
		assert_not_null(m, "%s matches p<N>_<slug>.tres" % file)
		if m == null:
			continue
		var n := int(m.get_string(1))
		var slug := m.get_string(2)
		numbers.append(n)
		var def := _load(file)
		assert_not_null(def, "%s loads as UpgradeDef" % file)
		if def == null:
			continue
		assert_eq(String(def.id), "%s%d_%s" % [ID_PREFIX, n, slug], "%s id" % file)
		assert_eq(def.glyph, "%s%d" % [GLYPH_PREFIX, n], "%s glyph" % file)
		assert_false(ids.has(def.id), "%s id unique" % file)
		assert_false(glyphs.has(def.glyph), "%s glyph unique" % file)
		ids[def.id] = true
		glyphs[def.glyph] = true
		assert_true(PRESSURE_TAG in def.tags, "%s has pressure tag" % file)
		assert_false(def.stackable, "%s not stackable" % file)
		assert_ne(def.display_name.strip_edges(), "", "%s display_name" % file)
		assert_ne(def.description.strip_edges(), "", "%s description" % file)
	numbers.sort()
	if KNOWN_ISSUES.is_empty():
		for i in numbers.size():
			assert_eq(numbers[i], i + 1, "pressure numbers are 1..count with no gaps")


func test_every_pressure_trades_risk_for_score() -> void:
	var sources: Array[String] = []
	_gd_sources(SRC_DIR, sources)
	assert_gt(sources.size(), 0, "src .gd files found")
	var blob := "\n".join(sources)
	for file: String in _files():
		if file in KNOWN_ISSUES:
			continue
		var def := _load(file)
		if def == null:
			fail_test("%s failed to load" % file)
			continue
		assert_true(def.effects.has(SCORE_KEY), "%s has %s" % [file, SCORE_KEY])
		var score := float(def.effects.get(SCORE_KEY, 0.0))
		assert_gt(score, SCORE_MULT_MIN_EXCLUSIVE, "%s score_mult > 1" % file)
		assert_lte(score, SCORE_MULT_MAX, "%s score_mult <= max" % file)
		var others := 0
		for key: Variant in def.effects.keys():
			var k := String(key)
			if k == SCORE_KEY:
				continue
			others += 1
			var found := blob.contains("\"%s\"" % k) or blob.contains("&\"%s\"" % k)
			assert_true(found, "%s effect key '%s' is read somewhere in src" % [file, k])
		assert_gte(others, 1, "%s has a non-score effect" % file)


func _has_match(def: UpgradeDef, pred: Callable) -> bool:
	for key: Variant in def.effects.keys():
		if String(key) == SCORE_KEY:
			continue
		if pred.call(float(def.effects[key])):
			return true
	return false


func test_pressure_descriptions_match_effect_numbers() -> void:
	for file: String in _files():
		if file in KNOWN_ISSUES:
			continue
		var def := _load(file)
		if def == null:
			fail_test("%s failed to load" % file)
			continue
		for m: RegExMatch in _pct_re.search_all(def.description):
			var p := float(m.get_string(1)) / 100.0
			var ok := _has_match(def, func(v: float) -> bool:
				return (
					abs(v - (1.0 + p)) < NUMBER_TOLERANCE
					or abs(v - (1.0 - p)) < NUMBER_TOLERANCE
					or abs(abs(v) - p) < NUMBER_TOLERANCE
				))
			assert_true(ok, "%s: '%s' matches an effect value" % [file, m.get_string(0)])
		for m: RegExMatch in _sec_re.search_all(def.description):
			var x := float(m.get_string(1))
			var ok := _has_match(def, func(v: float) -> bool: return abs(abs(v) - x) < NUMBER_TOLERANCE)
			assert_true(ok, "%s: '%s s' matches an effect value" % [file, m.get_string(1)])
