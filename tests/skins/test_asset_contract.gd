extends GutTest
## Every sprite key the game asks for is documented in the asset contract,
## so art workers know exactly which files to render.

const CONTRACT := "res://docs/ASSET_CONTRACT.md"
const CODE_KEYS := ["player_ship", "option", "capsule", "bullet_missile", "bg_layer_0", "bg_layer_1",
	"bg_layer_2", "bg_layer_3"]


func test_contract_lists_every_key_in_use() -> void:
	var text := FileAccess.get_file_as_string(CONTRACT)
	assert_ne(text, "", "contract exists")
	var keys: Array[String] = []
	keys.append_array(CODE_KEYS)
	for e: EnemyDef in ResourceDirectory.load_all("res://data/enemies"):
		keys.append(e.sprite_key)
	for b: BossDef in ResourceDirectory.load_all("res://data/bosses"):
		keys.append_array([b.sprite_key, b.core_sprite_key])
	for bullet: BulletDef in ResourceDirectory.load_all("res://data/bullets"):
		keys.append(bullet.sprite_key)
	for level: LevelDef in ResourceDirectory.load_all("res://data/levels"):
		for layer in level.backgrounds:
			keys.append(layer.key)
	for k in keys:
		assert_string_contains(text, "`%s" % k, "contract documents %s" % k)


func test_auditions_folder_is_a_style_root() -> void:
	assert_has(SkinLibrary.STYLE_ROOTS, "res://assets/auditions")


func test_contract_documents_level_one_folders() -> void:
	var text := FileAccess.get_file_as_string(CONTRACT)
	var level := LevelLibrary.by_id(&"level_1")
	for dir in level.art.folders():
		assert_string_contains(text, "`%s`" % dir, "contract names %s" % dir)
