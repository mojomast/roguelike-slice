extends GutTest
## Every sprite key the game asks for is documented in the asset contract,
## so art workers know exactly which files to render.

const CONTRACT := "res://docs/ASSET_CONTRACT.md"
const CODE_KEYS := ["player_ship", "option", "capsule", "bullet_missile", "bg_layer_0", "bg_layer_1",
	"bg_layer_2", "bg_layer_3", PlayerController.BANK_UP_KEY, PlayerController.BANK_DOWN_KEY,
	TitleScreen.HERO_KEY, ShieldView.ART_KEY]
const ART_BLOCKS := [&"flipbook", &"sprite_beam"]


## Keys named by data: enemies, bosses, bullets, level layers, HUD layouts,
## draft cards, power bar slot icons and effect blocks.
static func data_keys() -> Array[String]:
	var keys: Array[String] = []
	keys.append_array(CODE_KEYS)
	for e: EnemyDef in ResourceDirectory.load_all("res://data/enemies"):
		keys.append(e.sprite_key)
	for b: BossDef in ResourceDirectory.load_all("res://data/bosses"):
		keys.append_array([b.sprite_key, b.core_sprite_key])
	for bullet: BulletDef in ResourceDirectory.load_all("res://data/bullets"):
		keys.append(bullet.sprite_key)
	var layouts: Array[HudLayoutDef] = [HudLayoutDef.new()]
	for level: LevelDef in ResourceDirectory.load_all("res://data/levels"):
		for layer in level.backgrounds + level.boss_backgrounds:
			keys.append(layer.key)
		if level.hud:
			layouts.append(level.hud)
	var bar: PowerBarDef = load("res://data/power_bar/classic.tres")
	for ui in layouts:
		for k in [ui.frame_key, ui.score_font_key, ui.mult_font_key, ui.life_icon_key, ui.power_bar_key,
				ui.power_slot_lit_key, ui.boss_bar_frame_key, ui.boss_bar_fill_key, ui.card_back_key]:
			if k != "":
				keys.append(k)
		for rarity: String in UpgradeDef.Rarity.keys():
			keys.append(ui.card_frame_prefix + rarity.to_lower())
		for slot in bar.slots:
			keys.append(ui.slot_icon_prefix + String(slot.id))
		for u: UpgradeDef in ResourceDirectory.load_all("res://data/upgrades"):
			keys.append(ui.upgrade_icon_prefix + String(u.id))
	for v: VfxDef in ResourceDirectory.load_all("res://data/vfx/defs"):
		for b in v.blocks:
			if b.block in ART_BLOCKS:
				keys.append(String(b.params.get("key", "")))
			if b.skip_if_art != "":
				keys.append(b.skip_if_art)
	return keys


## The contract names prefixed families once ("card_icon_<upgrade id>").
static func documented(text: String, key: String) -> bool:
	if text.contains("`%s" % key):
		return true
	for family in ["card_icon_", "icon_"]:
		if key.begins_with(family) and text.contains("`%s<" % family):
			return true
	return false


func test_contract_lists_every_key_in_use() -> void:
	var text := FileAccess.get_file_as_string(CONTRACT)
	assert_ne(text, "", "contract exists")
	for k in data_keys():
		assert_true(documented(text, k), "contract documents %s" % k)


func test_slot_icons_are_listed_one_by_one() -> void:
	var text := FileAccess.get_file_as_string(CONTRACT)
	var bar: PowerBarDef = load("res://data/power_bar/classic.tres")
	for slot in bar.slots:
		assert_string_contains(text, "`icon_%s`" % slot.id)


func test_auditions_folder_is_a_style_root() -> void:
	assert_has(SkinLibrary.STYLE_ROOTS, "res://assets/auditions")


func test_contract_documents_level_one_folders() -> void:
	var text := FileAccess.get_file_as_string(CONTRACT)
	var level := LevelLibrary.by_id(&"level_1")
	for dir in level.art.folders():
		assert_string_contains(text, "`%s`" % dir, "contract names %s" % dir)
