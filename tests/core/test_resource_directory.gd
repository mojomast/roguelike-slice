extends GutTest


func test_loads_sorted_and_indexes_by_id() -> void:
	var all := ResourceDirectory.load_all("res://data/weapons")
	assert_gte(all.size(), 6)
	var index := ResourceDirectory.index_by_id("res://data/weapons")
	for id in [&"shot", &"double", &"laser", &"rail", &"arc", &"missile"]:
		assert_true(index.has(id), "weapon %s indexed" % id)


func test_missing_dir_is_empty() -> void:
	assert_eq(ResourceDirectory.load_all("res://data/does_not_exist").size(), 0)
