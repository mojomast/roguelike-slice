extends GutTest
## TST-34: read-only lint over the shipped upgrade and sector-modifier data.
## Every .tres must load as the definition class the upgrade tests use, keep an
## id that matches its file name, carry readable text, use a real rarity member
## and, when a cost/weight field exists, keep it non-negative.

const UPGRADE_DIR := "res://data/upgrades"
const MODIFIER_DIR := "res://data/modifiers"
## File names exempt from a check because real data fails it. Documented in
## docs/progress/TST-34.md. Empty unless a shipped file truly violates the
## contract (the data is never edited from this ticket).
const KNOWN_ISSUES: Array[String] = []


func _files(dir: String) -> Array[String]:
	var out: Array[String] = []
	var access := DirAccess.open(dir)
	if access == null:
		return out
	for file: String in access.get_files():
		if file.ends_with(".tres"):
			out.append(file)
	out.sort()
	return out


func _load(dir: String, file: String) -> Resource:
	var path := "%s/%s" % [dir, file]
	assert_true(ResourceLoader.exists(path), "%s exists" % path)
	return load(path)


func _assert_non_negative_cost(label: String, def: Resource) -> void:
	for field: String in ["cost", "weight"]:
		for prop: Dictionary in def.get_property_list():
			if String(prop["name"]) != field:
				continue
			var value: Variant = def.get(field)
			if value is int or value is float:
				assert_gte(float(value), 0.0, "%s %s is not negative" % [label, field])
			break


func test_every_upgrade_def_loads_with_a_unique_id() -> void:
	var files := _files(UPGRADE_DIR)
	assert_gt(files.size(), 0, "shipped upgrades exist")
	var seen := {}
	for file: String in files:
		if file in KNOWN_ISSUES:
			continue
		var res := _load(UPGRADE_DIR, file)
		assert_not_null(res, "%s loads" % file)
		if res == null:
			continue
		assert_true(res is UpgradeDef, "%s loads as UpgradeDef" % file)
		var def := res as UpgradeDef
		if def == null:
			continue
		var stem := file.get_basename()
		assert_ne(String(def.id).strip_edges(), "", "%s has a non-empty id" % file)
		assert_eq(String(def.id), stem, "%s id equals its basename" % file)
		assert_false(seen.has(def.id),
			"%s id '%s' is unique (also in %s)" % [file, def.id, seen.get(def.id, "")])
		seen[def.id] = file


func test_every_upgrade_has_text_and_a_valid_rarity() -> void:
	var rarities: Array = UpgradeDef.Rarity.values()
	for file: String in _files(UPGRADE_DIR):
		if file in KNOWN_ISSUES:
			continue
		var res := _load(UPGRADE_DIR, file)
		if res == null:
			fail_test("%s failed to load" % file)
			continue
		var def := res as UpgradeDef
		if def == null:
			fail_test("%s is not an UpgradeDef" % file)
			continue
		assert_ne(def.display_name.strip_edges(), "", "%s has a display name" % file)
		assert_ne(def.description.strip_edges(), "", "%s has a description" % file)
		assert_true(rarities.has(def.rarity),
			"%s rarity %d is a valid UpgradeDef.Rarity member" % [file, def.rarity])
		_assert_non_negative_cost(file, def)


func test_every_modifier_def_loads() -> void:
	var files := _files(MODIFIER_DIR)
	assert_gt(files.size(), 0, "shipped modifiers exist")
	var seen := {}
	for file: String in files:
		if file in KNOWN_ISSUES:
			continue
		var res := _load(MODIFIER_DIR, file)
		assert_not_null(res, "%s loads" % file)
		if res == null:
			continue
		assert_true(res is ModifierDef, "%s loads as ModifierDef" % file)
		var def := res as ModifierDef
		if def == null:
			continue
		assert_ne(String(def.id).strip_edges(), "", "%s has a non-empty id" % file)
		assert_false(seen.has(def.id),
			"%s id '%s' is unique (also in %s)" % [file, def.id, seen.get(def.id, "")])
		seen[def.id] = file
