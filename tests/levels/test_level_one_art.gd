extends GutTest
## LVL-1: level 1 draws the full neon set from assets/level1 (hero, enemies,
## bosses, projectiles, effects, pickups, backgrounds, HUD, fonts and draft
## cards), and anything missing still falls back to the neon audition.

const LEVEL1_DIR := "res://assets/level1/"
const AUDITION_DIR := "res://assets/auditions/neon_synthwave/"
const Contract := preload("res://tests/skins/test_asset_contract.gd")
const BOSS := preload("res://data/bosses/core_warden.tres")
## Stage-default and optional layers that level 1 doesn't ship.
const NOT_IN_LEVEL1 := ["bg_layer_0", "bg_layer_1", "bg_layer_2", "bg_layer_3", "bg_layer_front"]


func before_each() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.activate(LevelLibrary.by_id(&"level_1"))


func after_all() -> void:
	SkinLibrary.select(SkinLibrary.LEVEL_STYLE)
	LevelLibrary.reset()


func _need_level1() -> bool:
	if DirAccess.dir_exists_absolute(LEVEL1_DIR):
		return true
	pending("assets/level1 has not landed")
	return false


func _path(key: String) -> String:
	return String(SkinLibrary.lookup(key).get("path", ""))


func test_every_contract_key_resolves_from_level1() -> void:
	if not _need_level1():
		return
	var checked := 0
	for key in Contract.data_keys():
		if key in NOT_IN_LEVEL1:
			continue
		assert_string_starts_with(_path(key), LEVEL1_DIR, "%s comes from assets/level1" % key)
		checked += 1
	assert_gt(checked, 60)


func test_backgrounds_resolve_from_level1() -> void:
	if not _need_level1():
		return
	var level := LevelLibrary.current()
	assert_false(level.boss_backgrounds.is_empty(), "level 1 has a boss-approach variant")
	for layer in level.backgrounds + level.boss_backgrounds:
		if layer.key in NOT_IN_LEVEL1:
			continue
		assert_string_starts_with(_path(layer.key), LEVEL1_DIR + "backgrounds/", layer.key)


func test_protagonist_ship_comes_from_level1() -> void:
	if not _need_level1():
		return
	var hero := LevelLibrary.current().protagonist
	for key in hero.only_keys:
		assert_string_starts_with(String(hero.lookup(key).get("path", "")), LEVEL1_DIR, key)
	assert_true(SkinLibrary.select("placeholder"))
	assert_string_starts_with(_path("player_ship"), LEVEL1_DIR + "player/", "the hero survives a style switch")
	assert_true(SkinLibrary.lookup("enemy_dart").is_empty(), "non-hero keys follow the style")
	assert_true(SkinLibrary.lookup("player_ship").texture is CanvasTexture, "the hero ship has its normal map")


func test_audition_answers_what_level1_lacks() -> void:
	var art: SkinDef = LevelLibrary.current().art
	assert_not_null(art.fallback, "level 1 falls back to the neon audition set")
	assert_has(art.folders(), AUDITION_DIR.trim_suffix("/"))
	var bare := SkinDef.new()
	bare.search_dirs = PackedStringArray(["user://no_level1_here"])
	bare.key_map = art.key_map
	bare.fallback = art.fallback
	var e := bare.lookup("enemy_weaver")
	if not DirAccess.dir_exists_absolute(AUDITION_DIR):
		assert_true(e.is_empty(), "no level art and no audition: placeholders")
		return
	assert_string_starts_with(String(e.path), AUDITION_DIR, "the audition's gunship stands in")
	assert_eq(int(e.frames), 1, "audition files keep their own (static) layout")
	assert_true(bare.lookup("hud_frame").is_empty(), "keys the audition lacks draw procedurally")


func test_enemy_strips_loop_idle_frames_and_flash_on_hits() -> void:
	if not _need_level1():
		return
	var e := SkinLibrary.lookup("enemy_dart")
	assert_eq(int(e.frames), 3)
	assert_eq(int(e.loop), 2)
	assert_eq(int(e.flash_frame), 2)
	var seen := {}
	for i in 30:
		seen[SkinnedSprite.frame_at(e, i / 30.0, 0, false)] = true
	assert_eq(seen.keys().size(), 2, "idle A and B loop")
	assert_false(seen.has(2), "the white frame only shows on hits")
	assert_eq(SkinnedSprite.frame_at(e, 0.0, 0, true), 2)


func test_boss_hull_holds_one_pose_per_phase() -> void:
	if not _need_level1():
		return
	var e := SkinLibrary.lookup(BOSS.sprite_key)
	assert_eq(int(e.frames), 3)
	for phase in 3:
		assert_eq(SkinnedSprite.frame_at(e, 0.37, phase, false), phase)
	assert_eq(SkinnedSprite.frame_at(e, 0.0, 7, false), 2, "extra phases clamp to the last pose")
	var boss := BossFactory.build(BOSS)
	add_child_autofree(boss)
	var brain := boss.get_component(BossBrain) as BossBrain
	brain.phase_changed.emit(2)
	assert_eq((boss.get_node("Hull") as SkinnedSprite).pose, 2)


func test_player_banks_with_the_bank_strips() -> void:
	if not _need_level1():
		return
	var p: Entity = preload("res://src/player/player.tscn").instantiate()
	add_child_autofree(p)
	var c := p.get_component(PlayerController) as PlayerController
	c._update_bank(0.05, -1.0)
	assert_eq(c.sprite.variant, PlayerController.BANK_UP_KEY)
	assert_eq(c.sprite.pose, 0, "slight bank first")
	c._update_bank(0.2, -1.0)
	assert_eq(c.sprite.pose, 1, "full bank when held")
	assert_string_contains(String(c.sprite.entry().path), "player_ship_bank_up")
	c._update_bank(0.05, 0.0)
	assert_eq(c.sprite.variant, "")
	assert_string_contains(String(c.sprite.entry().path), "/player_ship.png")


func test_score_font_reads_the_glyph_map() -> void:
	if not _need_level1():
		return
	var sheet := GlyphSheet.from_key(LevelLibrary.current().hud.score_font_key)
	assert_not_null(sheet)
	assert_eq(sheet.cell, Vector2(48, 64))
	assert_eq(sheet.cols, 16)
	assert_eq(sheet.glyph_index("0"), 0)
	assert_eq(sheet.glyph_index("a"), sheet.glyph_index("A"), "lower case falls back to upper")
	assert_eq(sheet.glyph_index(" "), -1)
	assert_almost_eq(sheet.text_width("0000", 32.0), 4.0 * 24.0 * sheet.tracking, 0.01)


func test_hud_draws_the_level_frame_and_widgets() -> void:
	if not _need_level1():
		return
	var hud: Hud = add_child_autofree(Hud.new())
	assert_eq(hud.layout, LevelLibrary.current().hud)
	assert_true(hud.uses_art())
	for key in [hud.layout.power_bar_key, hud.layout.life_icon_key, hud.layout.boss_bar_frame_key, "icon_laser"]:
		assert_false(hud.art(key).is_empty(), key)
	LevelLibrary.activate(null)
	assert_false(hud.uses_art(), "no level: the plain procedural HUD")


func test_draft_cards_use_rarity_frames_icons_and_back() -> void:
	if not _need_level1():
		return
	var picker: DraftPicker = add_child_autofree(preload("res://src/ui/draft_picker.tscn").instantiate())
	var reg := UpgradeRegistry.load_dir()
	var offer: Array = [reg.get_def(&"hair_trigger"), reg.get_def(&"arc_coil"), reg.get_def(&"rail_driver")]
	EventBus.upgrades_offered.emit(offer)
	var cards: Array[Button] = picker.get("_cards")
	assert_eq(cards.size(), 3)
	for i in 3:
		assert_true(cards[i].has_meta("frame"), "card %d uses frame art" % i)
		assert_eq(cards[i].custom_minimum_size, LevelLibrary.current().hud.card_size)
	assert_eq(DraftPicker.frame_key(offer[0]), "card_common")
	assert_eq(DraftPicker.frame_key(offer[2]), "card_rare")
	assert_string_contains(_path(DraftPicker.frame_key(offer[2])), "card_frame_legendary")
	assert_string_contains(_path(DraftPicker.icon_key(offer[1])), "mut_chain_lightning")
	var frame: TextureRect = cards[0].get_meta("frame")
	assert_eq(frame.texture, SkinLibrary.lookup("card_back").texture, "dealt face down")


func test_boss_warning_crossfades_to_the_boss_backgrounds() -> void:
	if not _need_level1():
		return
	var b: ParallaxBackdrop = add_child_autofree(ParallaxBackdrop.new())
	b.setup(LevelLibrary.current().stage)
	var sky := b.layers[0].get_child(0) as Sprite2D
	assert_string_contains(sky.texture.resource_path, "bg_l1a_sky")
	EventBus.boss_warning.emit("Core Warden")
	assert_true(b.boss_set)
	sky = b.layers[0].get_child(0) as Sprite2D
	assert_string_contains(sky.texture.resource_path, "bg_l1b_sky")
	assert_eq(b.visible_layer_count(), 4, "the four boss layers; no foreground art yet")
	EventBus.sector_started.emit(1, 3, "Neon Reef")
	assert_false(b.boss_set)
	sky = b.layers[0].get_child(0) as Sprite2D
	assert_string_contains(sky.texture.resource_path, "bg_l1a_sky")


func test_flipbook_block_plays_the_strip_once() -> void:
	if not _need_level1():
		return
	var bdef := VfxBlockDef.new()
	bdef.block = &"flipbook"
	bdef.params = {"key": "explosion_small", "duration": 0.4, "size": 64.0}
	var block: FlipbookBlock = VfxBlocks.create(&"flipbook")
	add_child_autofree(block)
	block.setup(bdef, VfxProfile.new())
	block.start({})
	assert_true(block.running)
	assert_eq(block.frame_at(0.0), 0)
	assert_eq(block.frame_at(0.999), 7)
	block.tick(0.5)
	assert_true(block.is_finished())
	bdef.params = {"key": "no_such_strip"}
	block.start({})
	assert_true(block.is_finished(), "missing art: nothing to play")


func test_sprite_beam_tiles_the_segment_and_fades_when_instant() -> void:
	if not _need_level1():
		return
	var bdef := VfxBlockDef.new()
	bdef.block = &"sprite_beam"
	bdef.params = {"key": "railgun_beam_segment", "instant": true, "hold": 0.05, "fade": 0.2}
	var block: SpriteBeamBlock = VfxBlocks.create(&"sprite_beam")
	add_child_autofree(block)
	block.setup(bdef, VfxProfile.new())
	block.start({"length": 600.0})
	assert_true(block.running)
	assert_true(block.visible)
	block.tick(0.4)
	assert_true(block.is_finished())
	bdef.params = {"key": "no_such_segment"}
	block.start({})
	assert_true(block.is_finished(), "missing art: beam_core alone draws the beam")


func test_skip_if_art_steps_aside_for_real_art() -> void:
	if not _need_level1():
		return
	var bdef := VfxBlockDef.new()
	bdef.block = &"glow_sprite"
	bdef.skip_if_art = "explosion_small"
	var block := VfxBlocks.create(&"glow_sprite")
	add_child_autofree(block)
	block.setup(bdef, VfxProfile.new())
	block.start({})
	assert_true(block.is_finished())
	assert_false(block.visible)
	bdef.skip_if_art = "no_such_strip"
	block.start({})
	assert_false(block.is_finished(), "procedural block plays when the art is missing")


func test_shield_bubble_uses_the_level1_sprite() -> void:
	if not _need_level1():
		return
	var shield: ShieldView = add_child_autofree(ShieldView.new())
	assert_true(shield.has_art())


func test_level_one_data_validates() -> void:
	assert_eq(LevelLibrary.current().validate(), PackedStringArray())
