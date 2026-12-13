extends GutTest
## Data contract lint: content ids stay unique and snake_case per data kind,
## fusion recipes only name essences that exist, and every .tres under data/
## loads headless.

const DATA_ROOT := "res://data"
const ESSENCES_DIR := "res://data/fusion/essences"
const RECIPES_DIR := "res://data/fusion/recipes"

const ID_DIRS: Array[String] = [
	"res://data/enemies",
	"res://data/bosses",
	"res://data/upgrades",
	"res://data/modifiers",
	"res://data/fusion/essences",
	"res://data/fusion/recipes",
	"res://data/weapons",
	"res://data/pressure",
]


func test_ids_are_unique_within_each_data_dir() -> void:
	var snake := RegEx.create_from_string("^[a-z][a-z0-9_]*$")
	for dir: String in ID_DIRS:
		var seen := {}
		for res: Resource in ResourceDirectory.load_all(dir):
			var raw: Variant = res.get("id")
			var id := StringName(raw)
			assert_ne(String(id), "", "%s has an id" % res.resource_path)
			assert_false(seen.has(id), "duplicate id %s also in %s" % [id, seen.get(id, "")])
			seen[id] = res.resource_path
			assert_not_null(snake.search(String(id)), "%s id %s is snake_case" % [dir, id])


func test_fusion_recipes_reference_existing_essences() -> void:
	var essences := {}
	for res: Resource in ResourceDirectory.load_all(ESSENCES_DIR):
		essences[StringName(res.get("id"))] = true
	assert_gt(essences.size(), 0, "at least one essence exists")
	for res: Resource in ResourceDirectory.load_all(RECIPES_DIR):
		var recipe := res as FusionRecipeDef
		assert_not_null(recipe, "%s is a FusionRecipeDef" % res.resource_path)
		if recipe == null:
			continue
		for essence: String in recipe.requires:
			assert_true(essences.has(StringName(essence)), "%s requires unknown essence %s" % [recipe.id, essence])
		for essence: String in recipe.bonus_essences:
			assert_true(essences.has(StringName(essence)), "%s bonus names unknown essence %s" % [recipe.id, essence])


func test_no_resource_in_data_fails_to_load() -> void:
	var files := _tres_files(DATA_ROOT)
	assert_gt(files.size(), 0, "data/ has resources")
	for path: String in files:
		var res: Resource = load(path)
		assert_not_null(res, "%s loads as a Resource" % path)


func _tres_files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	var files := DirAccess.get_files_at(dir)
	files.sort()
	for file: String in files:
		if file.ends_with(".tres"):
			out.append(dir.path_join(file))
	var dirs := DirAccess.get_directories_at(dir)
	dirs.sort()
	for sub: String in dirs:
		out.append_array(_tres_files(dir.path_join(sub)))
	return out
