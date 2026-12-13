extends GutTest
## Bestiary discovery tracking: first sighting, kill counts, ordering, the
## completion ratio, and tolerant save/load. Every test uses a temp file, never
## user://bestiary.cfg.

const TEMP := "user://test_bestiary_state.cfg"


func before_each() -> void:
	_wipe()


func after_each() -> void:
	_wipe()


func _wipe() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP))


func test_first_sighting_and_kill_counts() -> void:
	var b := Bestiary.new()
	assert_true(b.seen(&"antibody", 1))
	assert_false(b.seen(&"antibody", 3), "the first sighting keeps its sector")
	assert_false(b.seen(&"", 2), "empty ids are ignored")
	assert_eq(b.discovered_count(), 1)
	var first: Dictionary = b.entry(&"antibody")
	assert_eq(int(first["sector"]), 1)
	assert_eq(int(first["order"]), 0)
	assert_eq(int(first["kills"]), 0)
	assert_eq(b.killed(&"antibody"), 1)
	assert_eq(b.killed(&"antibody"), 2)
	assert_eq(int(b.entry(&"antibody")["kills"]), 2)
	assert_eq(b.discovered_count(), 1, "killing a known enemy is not a new discovery")
	# A kill before the first sighting still counts and registers the enemy.
	assert_eq(b.killed(&"spectre"), 1)
	assert_eq(b.discovered_count(), 2)
	assert_eq(int(b.entry(&"spectre")["sector"]), Bestiary.UNKNOWN_SECTOR)
	var ids: Array = []
	for row: Dictionary in b.entries():
		ids.append(String(row["id"]))
	assert_eq(ids, ["antibody", "spectre"], "entries follow first-seen order")
	# The marker is the discovery-count watermark taken before new sightings.
	var marker := b.discovered_count()
	b.seen(&"lancer", 4)
	var fresh: Array = b.newly_seen_since(marker)
	assert_eq(fresh.size(), 1)
	var fresh_row: Dictionary = fresh[0]
	assert_eq(String(fresh_row["id"]), "lancer")
	assert_eq(b.newly_seen_since(0).size(), 3)


func test_state_round_trip() -> void:
	var b := Bestiary.new()
	b.seen(&"antibody", 2)
	b.seen(&"bomber", 1)
	b.killed(&"antibody")
	b.killed(&"antibody")
	b.seen(&"lancer", 3)
	assert_eq(b.save(TEMP), OK)
	var q := Bestiary.new()
	assert_eq(q.load(TEMP), OK)
	assert_eq(q.to_dict(), b.to_dict())
	assert_eq(q.discovered_count(), 3)
	var ids: Array = []
	for row: Dictionary in q.entries():
		ids.append(String(row["id"]))
	assert_eq(ids, ["antibody", "bomber", "lancer"], "order survives the round trip")
	assert_eq(int(q.entry(&"antibody")["kills"]), 2)
	assert_eq(int(q.entry(&"bomber")["sector"]), 1)
	# A fresh instance overrides whatever it held before with the saved state.
	var r := Bestiary.new()
	r.seen(&"hive_cell", 9)
	assert_eq(r.load(TEMP), OK)
	assert_eq(r.discovered_count(), 3)
	assert_eq(r.entry(&"hive_cell"), {}, "stale entries are cleared on load")


func test_completion_ratio() -> void:
	var b := Bestiary.new()
	assert_eq(b.completion(10), 0.0)
	assert_eq(b.completion(0), 0.0)
	assert_eq(b.completion(-5), 0.0, "a non-positive total means nothing to complete")
	b.seen(&"antibody", 1)
	assert_almost_eq(b.completion(4), 0.25, 0.0001)
	b.seen(&"bomber", 1)
	b.seen(&"lancer", 1)
	assert_almost_eq(b.completion(3), 1.0, 0.0001)
	assert_almost_eq(b.completion(2), 1.0, 0.0001, "ratios above 1 are clamped")


func test_load_garbage_is_empty() -> void:
	# A readable ConfigFile whose payload is the wrong type must not crash.
	var cfg := ConfigFile.new()
	cfg.set_value(Bestiary.SECTION, Bestiary.STATE_KEY, "not a dictionary")
	cfg.set_value(Bestiary.SECTION, "entries", [1, 2, 3])
	assert_eq(cfg.save(TEMP), OK)
	var b := Bestiary.new()
	assert_eq(b.load(TEMP), OK)
	assert_eq(b.discovered_count(), 0)
	assert_eq(b.entries(), [])
	assert_eq(b.completion(10), 0.0)
	# Raw non-ConfigFile bytes: the log stays empty even if parsing is lenient.
	var f := FileAccess.open(TEMP, FileAccess.WRITE)
	assert_not_null(f)
	f.store_string("this is not a config file\n")
	f.close()
	var q := Bestiary.new()
	q.seen(&"ghost", 1)
	q.load(TEMP)
	assert_eq(q.discovered_count(), 0)
	assert_eq(q.entries(), [])
	# A missing file is a real error and also leaves an empty log.
	var missing := Bestiary.new()
	missing.seen(&"ghost", 1)
	assert_ne(missing.load(TEMP + ".absent"), OK)
	assert_eq(missing.discovered_count(), 0)
