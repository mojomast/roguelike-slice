extends GutTest
## The run loop actually reaches the meta modules: five levels, the sector
## graph, scrap shop, boons, relics, loot, unlocks and endless.


const MAIN := preload("res://src/core/main.tscn")
const TEMP := "user://test_run_loop_wiring.cfg"


func after_each() -> void:
	if FileAccess.file_exists(TEMP):
		DirAccess.remove_absolute(TEMP)
	get_tree().paused = false


func test_normal_run_covers_all_five_levels() -> void:
	assert_eq(RunState.TOTAL_SECTORS, 5, "a normal run has five sectors")
	var seen: Array[String] = []
	for sector in RunState.TOTAL_SECTORS:
		var level := LevelLibrary.for_sector(sector)
		assert_not_null(level)
		assert_eq(level.order, sector + 1, "sector %d plays the matching level" % sector)
		seen.append(String(level.id))
	assert_eq(seen, ["level_1", "level_2", "level_3", "level_4", "level_5"])
	var run := RunState.new(3)
	assert_eq(run.sector_map.size(), 5, "the route map has a column per level")
	assert_false(run.is_final_sector())
	run.sector = RunState.TOTAL_SECTORS - 1
	assert_true(run.is_final_sector())


func test_controller_reaches_shop_boon_relic_loot_and_graph() -> void:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	rc.autoplay = true
	EventBus.start_requested.emit(4)
	assert_not_null(rc.meta, "the run builds RunMeta")
	assert_eq(rc.meta.graph.layers, RunState.TOTAL_SECTORS)
	assert_eq(String(rc.meta.node_id), "L0_0")
	assert_lt(float(rc.meta.rarity_scales["rare"]), float(rc.meta.rarity_scales["common"]),
		"loot weights use RarityRoller tier weights")
	var before := rc.meta.scrap.scrap
	EventBus.enemy_destroyed.emit(&"dart", Vector2.ZERO, 10)
	assert_eq(rc.meta.loot_rolls, 1, "a kill rolls LootRoller")
	assert_ne(rc.meta.last_drop, "", "a kill rolls RarityRoller")
	assert_gt(rc.meta.scrap.scrap, before, "the roll pays ScrapEconomy")
	_autopilot_through_draft(rc)
	assert_eq(rc.state, RunController.State.PLAYING)
	assert_eq(rc.run.sector, 1)
	assert_eq(rc.meta.beats[0], "shop", "the first branch opens the scrap shop")
	assert_not_null(rc.meta.shop_inv, "the shop is a ShopInventory")
	assert_gt(rc.meta.shop_buys, 0, "autoplay buys from ScrapEconomy")
	assert_true(rc.world.running)
	_autopilot_through_draft(rc)
	assert_eq(rc.run.sector, 2)
	assert_eq(rc.meta.beats[1], "rest", "the next branch is a rest stop")
	assert_gt(rc.meta.relics.size(), 0, "the rest boon is kept in RelicInventory")
	assert_false(rc.meta.boon_ids.is_empty(), "BoonOffer.pick ran")
	assert_eq(String(rc.meta.node_id), "L2_0")
	assert_eq(int(rc.meta.checkpoints.latest().get("level_index", -1)), 2,
		"cleared sectors record a CheckpointPlanner boundary")
	get_tree().paused = false


func test_human_shop_prompt_buys_then_launches() -> void:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	rc.autoplay = false
	EventBus.start_requested.emit(4)
	rc.world.set_physics_process(false)
	rc._on_sector_finished(true)
	var offer: Array = rc.get("_offer")
	EventBus.upgrade_chosen.emit((offer[0] as UpgradeDef).id)
	assert_eq(rc.state, RunController.State.ROUTE)
	var route: RunState.RouteNode = rc.run.offered_routes()[0]
	EventBus.route_chosen.emit(route.id)
	var panel := main.get_node("UI/RunMetaPanel") as RunMetaPanel
	assert_true(panel.prompt_open, "the shop is on screen before the next sector")
	assert_eq(rc.state, RunController.State.PLAYING)
	assert_eq(rc.run.sector, 1)
	assert_false(rc.world.running, "the sector waits until the shop closes")
	assert_false(rc.meta.stock.is_empty())
	var bought := rc.meta.stock[0].id
	rc._on_meta_pick(0)
	assert_false(rc.meta.shop_inv.has_id(String(bought)), "ShopInventory drops the bought card")
	assert_true(rc.run.upgrade_ids.has(bought),
		"the purchase goes through ScrapEconomy into the run")
	var scrap_after_buy := rc.meta.scrap.scrap
	rc._on_meta_continue()
	assert_false(panel.prompt_open)
	assert_true(rc.world.running, "continuing launches the next sector")
	assert_gte(rc.meta.scrap.scrap, scrap_after_buy, "closing the shop pays interest")
	get_tree().paused = false


func test_unlocks_persist_in_the_profile() -> void:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	rc.autoplay = false
	rc.profile = Profile.load_from(TEMP)
	rc.profile.path = TEMP
	EventBus.start_requested.emit(9)
	watch_signals(EventBus)
	rc.run.score = 50
	rc.world.score.score = 50
	rc._on_sector_finished(false)
	assert_signal_emitted(EventBus, "run_ended")
	var stats: Dictionary = get_signal_parameters(EventBus, "run_ended")[1]
	var unlocked: Array = stats.get("unlocks", [])
	assert_has(unlocked, "Launch Day", "the end screen names the new unlock")
	var saved := Profile.load_from(TEMP)
	assert_true(saved.unlock_ids.has("first_run"), "UnlockTracker writes the profile")
	get_tree().paused = false


func test_endless_director_spawns_after_the_final_sector() -> void:
	var main: Node = add_child_autofree(MAIN.instantiate())
	var rc := main.get_node("RunController") as RunController
	rc.autoplay = true
	rc.want_endless = true
	EventBus.start_requested.emit(6)
	rc.world.set_physics_process(false)
	rc.run.sector = RunState.TOTAL_SECTORS - 1
	rc._on_sector_finished(true)
	assert_true(rc.meta.endless_active, "clearing sector five enters endless")
	assert_true(rc.meta.campaign_cleared)
	assert_true(rc.world.step_hook.is_valid(), "GameWorld steps the EndlessDirector")
	assert_true(rc.world.hold_victory)
	rc.world._finish(true, 0.0)
	assert_false(rc.world.finished, "a boss kill does not end endless")
	rc.world.step(GameWorld.DT)
	assert_gt(rc.world.ctx.enemies.size(), 0, "the director's spawn_wave reaches the world")
	assert_gt(rc.meta.endless_waves, 0)
	rc._on_sector_finished(false)
	assert_eq(rc.state, RunController.State.ENDED)
	get_tree().paused = false


func _autopilot_through_draft(rc: RunController) -> void:
	rc._on_sector_finished(true)
	assert_eq(rc.state, RunController.State.DRAFT)
	var offer: Array = rc.get("_offer")
	assert_false(offer.is_empty())
	EventBus.upgrade_chosen.emit((offer[0] as UpgradeDef).id)
	assert_eq(rc.state, RunController.State.ROUTE)
	rc._process(RunController.AUTOPLAY_ROUTE_DELAY + 0.1)
