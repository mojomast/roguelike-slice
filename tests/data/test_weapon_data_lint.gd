extends GutTest
## Weapon data lint: every data/weapons/*.tres loads as a WeaponDef with sane
## combat fields, and the bullet resource / sprite key it names resolves.
## Read-only over data: a bad resource fails CI here before it reaches a run.

const WEAPON_DIR := "res://data/weapons"
const BULLET_DIR := "res://data/bullets"
## File names exempt from a check because a shipped weapon truly fails it.
## Documented in docs/progress/TST-33.md. Empty unless a def genuinely fails.
const KNOWN_ISSUES: Array[String] = []


func _files() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(WEAPON_DIR)
	if dir == null:
		return out
	for f: String in dir.get_files():
		if f.ends_with(".tres"):
			out.append(f)
	out.sort()
	return out


func _load(file: String) -> WeaponDef:
	return load("%s/%s" % [WEAPON_DIR, file]) as WeaponDef


## Weapons may express their cadence as a fire rate instead of a cooldown;
## WeaponDef ships cooldown today, but read both so the lint is future-proof.
func _fire_rate(def: WeaponDef) -> float:
	var value: Variant = def.get("fire_rate")
	if value == null:
		return 0.0
	return float(value)


func test_every_weapon_def_loads_with_sane_fields() -> void:
	var files := _files()
	assert_gt(files.size(), 0, "weapon defs exist under %s" % WEAPON_DIR)
	for file: String in files:
		if file in KNOWN_ISSUES:
			continue
		var def := _load(file)
		assert_not_null(def, "%s loads as WeaponDef" % file)
		if def == null:
			continue
		assert_ne(String(def.id), "", "%s has a non-empty id" % file)
		assert_gt(def.damage, 0.0, "%s damage > 0 (got %.3f)" % [file, def.damage])
		assert_true(
			def.cooldown > 0.0 or _fire_rate(def) > 0.0,
			"%s has a fire rate or cooldown > 0 (cooldown %.3f)" % [file, def.cooldown])


func test_every_weapon_bullet_and_sprite_key_resolves() -> void:
	var files := _files()
	assert_gt(files.size(), 0, "weapon defs exist under %s" % WEAPON_DIR)
	for file: String in files:
		if file in KNOWN_ISSUES:
			continue
		var def := _load(file)
		if def == null:
			fail_test("%s failed to load" % file)
			continue
		var pattern: PatternDef = def.pattern
		if pattern == null:
			continue
		var bullet: BulletDef = pattern.bullet
		assert_not_null(bullet, "%s pattern %s has a bullet" % [file, String(pattern.id)])
		if bullet == null:
			continue
		assert_false(
			bullet.sprite_key.strip_edges().is_empty(),
			"%s bullet %s names a sprite key" % [file, String(bullet.id)])
		var path := bullet.resource_path
		if path.begins_with(BULLET_DIR + "/"):
			assert_true(ResourceLoader.exists(path), "%s bullet %s exists" % [file, path])
			assert_not_null(load(path), "%s bullet %s loads" % [file, path])


func test_weapon_ids_match_filenames_and_are_unique() -> void:
	var files := _files()
	assert_gt(files.size(), 0, "weapon defs exist under %s" % WEAPON_DIR)
	var seen := {}
	for file: String in files:
		if file in KNOWN_ISSUES:
			continue
		var def := _load(file)
		assert_not_null(def, "%s loads as WeaponDef" % file)
		if def == null:
			continue
		var expected := file.get_basename()
		assert_eq(String(def.id), expected, "%s id matches its file name" % file)
		assert_false(seen.has(String(def.id)), "%s id '%s' is unique" % [file, String(def.id)])
		seen[String(def.id)] = true
