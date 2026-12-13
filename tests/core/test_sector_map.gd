extends GutTest
## RUN-1 contract tests: seeded branching sector map, route effects on rank and
## rules, EventBus route signals, SectorMap UI instantiation, and autoplay pick.


func test_map_is_seeded() -> void:
	var a := RunState.new(42)
	var b := RunState.new(42)
	assert_eq(a.sector_map.size(), RunState.MAP_COLUMNS, "map has one column per sector")
	for col_any in a.sector_map:
		var col: Array = col_any
		assert_between(col.size(), RunState.MIN_NODES_PER_COLUMN, RunState.MAX_NODES_PER_COLUMN,
			"each column has 2-3 nodes")
		for node_any in col:
			var node: RunState.RouteNode = node_any
			assert_not_null(LevelLibrary.by_id(node.level_id), "node level resolves in LevelLibrary")
	assert_eq(a.map_signature(), b.map_signature(), "same seed yields identical map")
	assert_eq(a.offered_routes().size(), RunState.ROUTE_CHOICES, "two routes offered after first draft")
	var seen := {}
	for s in 16:
		seen["|".join(RunState.new(s).map_signature())] = true
	assert_gt(seen.size(), 1, "different seeds produce different maps")


func test_route_choice_changes_rank() -> void:
	var hot_run := RunState.new(7)
	var calm_run := RunState.new(7)
	var offer := hot_run.offered_routes()
	assert_eq(offer.size(), RunState.ROUTE_CHOICES)
	var hot_node: RunState.RouteNode = null
	var calm_node: RunState.RouteNode = null
	for node in offer:
		if node.rank_delta > 0:
			hot_node = node
		else:
			calm_node = node
	assert_not_null(hot_node, "offer includes a rank-raising route (Hot Sector)")
	assert_not_null(calm_node, "offer includes a non-rank-raising route")

	assert_not_null(hot_run.choose_route(hot_node.id))
	hot_run.advance()
	assert_not_null(calm_run.choose_route(calm_node.id))
	calm_run.advance()
	assert_gt(hot_run.sector_rank(), calm_run.sector_rank(), "Hot Sector increases sector_rank")
	assert_gt(hot_node.rarity_bonus, 0.0, "Hot Sector boosts draft card rarity")

	# Verify the rank difference reaches GameWorld.ctx.rank.
	var layout: PowerBarDef = load("res://data/power_bar/classic.tres")
	var lvl := LevelLibrary.for_sector(1)
	var w_hot: GameWorld = add_child_autofree(GameWorld.new())
	w_hot.set_physics_process(false)
	w_hot.setup_run(layout, hot_run.rules(), hot_run.start_lives(), Autopilot.new())
	w_hot.begin_sector(lvl.stage, hot_run.rules(), hot_run.sector_rng(), hot_run.sector_rank())

	var w_calm: GameWorld = add_child_autofree(GameWorld.new())
	w_calm.set_physics_process(false)
	w_calm.setup_run(layout, calm_run.rules(), calm_run.start_lives(), Autopilot.new())
	w_calm.begin_sector(lvl.stage, calm_run.rules(), calm_run.sector_rng(), calm_run.sector_rank())

	assert_gt(w_hot.ctx.rank, w_calm.ctx.rank, "Hot Sector raises GameWorld rank")

	# Verify Salvage Run rule modifiers apply cleanly through RunState.rules().
	var salvage_found := false
	for s in 12:
		var probe := RunState.new(s)
		for opt in probe.offered_routes():
			if opt.kind == &"salvage_run":
				probe.choose_route(opt.id)
				assert_gt(probe.rules().f("capsule_drop_bonus"), 0.0)
				assert_lt(probe.rules().f("score_mult"), 1.0)
				salvage_found = true
				break
		if salvage_found:
			break
	assert_true(salvage_found, "Salvage Run appears in seeded offers and modifies rules")


func test_autoplay_picks_first_route() -> void:
	watch_signals(EventBus)
	var main: Node = add_child_autofree(preload("res://src/core/main.tscn").instantiate())
	var rc := main.get_node("RunController") as RunController
	var sector_map := main.get_node_or_null("UI/SectorMap") as SectorMap
	assert_not_null(sector_map, "RunController instantiates SectorMap under UI")
	assert_eq(rc.selected_deck_id, RunController.DEFAULT_DECK_ID, "first run defaults to classic deck")
	assert_true(rc.starting_decks.has(&"vanguard"), "PWR-1 vanguard deck loaded")
	assert_true(rc.starting_decks.has(&"salvo"), "PWR-1 salvo deck loaded")

	rc.autoplay = true
	EventBus.start_requested.emit(13)
	assert_eq(rc.state, RunController.State.PLAYING)

	rc._on_sector_finished(true)
	assert_eq(rc.state, RunController.State.DRAFT)
	var draft_offer: Array = rc.get("_offer")
	assert_false(draft_offer.is_empty())
	EventBus.upgrade_chosen.emit((draft_offer[0] as UpgradeDef).id)

	assert_eq(rc.state, RunController.State.ROUTE)
	assert_signal_emitted(EventBus, "route_offered")
	var offered := rc.run.offered_routes()
	assert_eq(offered.size(), RunState.ROUTE_CHOICES)
	var first_route := offered[0]
	assert_eq(RunController.autoplay_pick_route(offered), first_route)

	rc._process(RunController.AUTOPLAY_ROUTE_DELAY + 0.1)
	assert_signal_emitted_with_parameters(EventBus, "route_chosen", [first_route.id])
	assert_eq(rc.state, RunController.State.PLAYING)
	assert_eq(rc.run.sector, 1)
	assert_eq(rc.run.current_route.id, first_route.id)
	main.get_tree().paused = false
