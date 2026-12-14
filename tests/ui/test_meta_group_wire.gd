extends GutTest
## LoadoutPresets, DraftBalancer and GhostTrail reached from the title and a run.


const MAIN := preload("res://src/core/main.tscn")
const PRESETS := "user://test_meta_group_presets.json"
const GHOST := "user://test_meta_group_ghost.bin"


func before_each() -> void:
	_wipe()
	MetaShell.preset_path = PRESETS
	MetaShell.ghost_path = GHOST


func after_each() -> void:
	get_tree().paused = false
	MetaShell.preset_path = ""
	MetaShell.ghost_path = ""
	_wipe()


func test_title_loadout_applies_on_the_next_run() -> void:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	rc.world.set_physics_process(false)
	await get_tree().process_frame
	var shell := main.get_node("UI/MetaShell") as MetaShell
	assert_not_null(shell.group)
	assert_eq(shell.loadout_button.text, MetaShell.loc_key("meta.loadout"))
	assert_eq(shell.group.selected, "")
	shell.loadout_button.pressed.emit()
	assert_eq(shell.group.selected, "Standard")
	assert_eq(shell.loadout_button.text, MetaShell.loc_key("meta.loadout_named", {"name": "Standard"}))
	var key := InputEventKey.new()
	key.keycode = KEY_L
	key.pressed = true
	shell._unhandled_input(key)
	assert_eq(shell.group.selected, "Vanguard")
	var saved := MetaGroup.new()
	saved.preset_path = PRESETS
	saved.load_files()
	assert_eq(saved.selected, "Vanguard")
	rc.autoplay = false
	rc.start_run(4)
	assert_eq(rc.selected_deck_id, &"vanguard")
	assert_eq(rc.run.rules().s("shot_weapon"), "rail")
	assert_eq(rc.world.controller.receiver.bar.level(&"option"), 1)
	assert_eq(rc.world.controller.options.count, 1)
	assert_gt(rc.run.rules().f("fire_rate_mult"), 1.0)
	var ghost: GhostShip = rc.world.get_node_or_null("GhostShip") as GhostShip
	assert_not_null(ghost)
	rc.world.running = false


func test_balancer_drops_recent_and_off_theme_cards() -> void:
	var registry := UpgradeRegistry.load_dir()
	var vanilla := registry.roll_offer(SeededRng.new(4), [], 3)
	var plain := MetaGroup.new()
	var same: Array = plain.balance_offer(registry, [], 99, vanilla)
	assert_eq(same.size(), vanilla.size())
	for i in vanilla.size():
		assert_eq((same[i] as UpgradeDef).id, vanilla[i].id)
	var group := MetaGroup.new()
	group.balancer.note_offered([&"glass_cannon", &"extra_ship", &"phoenix_core"])
	var owned: Array = [&"arc_coil"]
	var offer: Array = group.balance_offer(registry, owned, 5, vanilla)
	assert_eq(offer.size(), 3)
	for item in offer:
		var def: UpgradeDef = item as UpgradeDef
		assert_true("weapon" in def.tags, String(def.id))
		assert_ne(String(def.id), "glass_cannon")
		assert_ne(String(def.id), "extra_ship")
		assert_ne(String(def.id), "phoenix_core")
		assert_ne(String(def.id), "arc_coil")
	var shop := MetaGroup.new()
	shop.balancer.note_offered([&"glass_cannon", &"extra_ship", &"phoenix_core", &"magnet_coil", &"hull_patch", &"slim_frame"])
	var run := RunState.new(3)
	run.add_upgrade(registry.get_def(&"arc_coil"))
	var meta := RunMeta.new()
	meta.shaper = shop
	meta.begin(run, null, registry)
	meta.scrap.earn(80, "test")
	meta.prepare_shop()
	assert_false(meta.stock.is_empty())
	for def in meta.stock:
		assert_true("weapon" in def.tags, "shop kept an off-theme card %s" % def.id)
		assert_ne(String(def.id), "glass_cannon")
		assert_ne(String(def.id), "extra_ship")
	meta.prepare_boon(SectorGraph.REST)
	var boon_ids: Array[String] = []
	for boon in meta.boons.current_offer():
		boon_ids.append(BoonOffer.boon_id(boon))
	assert_eq(boon_ids.size(), BoonOffer.DEFAULT_OFFER_COUNT)
	assert_false(boon_ids.has("magnet_coil"))
	assert_false(boon_ids.has("hull_patch"))
	assert_false(boon_ids.has("slim_frame"))
	var unique := {}
	for id in boon_ids:
		assert_false(unique.has(id), "duplicate boon %s" % id)
		unique[id] = true


func test_ghost_replays_the_best_run_and_draws_an_afterimage() -> void:
	var group := MetaGroup.new()
	group.ghost_path = GHOST
	var ship := GhostShip.new()
	ship.name = "GhostShip"
	add_child_autofree(ship)
	ship.live = group.live_trail
	for i in 8:
		ship.capture(GhostTrail.SAMPLE_DT, Vector2(30.0 * float(i), 80.0))
	assert_eq(ship.afterimage_count(), GhostShip.AFTERIMAGES)
	assert_true(group.keep_best())
	var loaded := MetaGroup.new()
	loaded.ghost_path = GHOST
	loaded.load_files()
	assert_not_null(loaded.best_trail)
	assert_gte(loaded.best_trail.sample_count(), 2)
	var replay := GhostShip.new()
	replay.name = "Replay"
	add_child_autofree(replay)
	replay.best = loaded.best_trail
	replay.live = GhostTrail.new()
	replay.elapsed = 3.0 * GhostTrail.SAMPLE_DT
	var at := replay.best_position()
	assert_lt(at.distance_to(Vector2(60.0, 80.0)), 1.0)
	replay.queue_redraw()
	await get_tree().process_frame


func _wipe() -> void:
	if FileAccess.file_exists(PRESETS):
		DirAccess.remove_absolute(PRESETS)
	if FileAccess.file_exists(GHOST):
		DirAccess.remove_absolute(GHOST)
