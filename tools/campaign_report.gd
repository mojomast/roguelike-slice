extends SceneTree
## Headless campaign and economy measurement: plays full campaigns (sectors
## 1-5 in order, the same GameWorld/RunState/RunMeta flow a real run uses) with
## the Autopilot, and prints a Markdown report. Every draft, route, shop and
## boon decision comes from a seeded policy whose RNG is independent of the
## game RNG, so one seed always reproduces the same run and the same choices.
##
## Read-only: writes no files. Argument parsing, the policy and every table
## live in tools/campaign_report_lib.gd so they can be unit tested with
## synthetic events.
##
## usage: godot --headless --path . -s tools/campaign_report.gd -- \
##   --seeds=0-1 [--policy=random|first|greedy_cost] [--sectors=1-5]
##
## Game scripts are loaded at run time (not compile time) exactly like the
## other headless tools: a `-s` MainLoop is compiled before the project
## autoloads exist, so a static reference to EventBus/VFX would not resolve.

const ReportLib = preload("res://tools/campaign_report_lib.gd")
const LAYOUT_PATH := "res://data/power_bar/classic.tres"
const DT := 1.0 / 60.0
## Same per-sector budget tests/helpers/run_sim.gd uses. Track sectors compose
## a longer stage, hence the multiplier.
const MAX_SECTOR_TICKS := 60 * 150
const TRACK_TICK_MULTIPLIER := 3
const USAGE := "usage: godot --headless --path . -s tools/campaign_report.gd -- --seeds=0-1 [--policy=random|first|greedy_cost] [--sectors=1-5]"

const WORLD_SCRIPT := "res://src/core/game_world.gd"
const RUN_SCRIPT := "res://src/core/run_state.gd"
const META_SCRIPT := "res://src/run/run_meta.gd"
const REGISTRY_SCRIPT := "res://src/upgrades/upgrade_registry.gd"
const MODIFIER_SCRIPT := "res://src/run/modifier_def.gd"
const FLOW_SCRIPT := "res://src/core/run_flow_helpers.gd"
const AUTOPILOT_SCRIPT := "res://src/player/autopilot.gd"
const SETTINGS_SCRIPT := "res://src/core/settings.gd"
const BOON_SCRIPT := "res://src/upgrades/boon_offer.gd"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var parsed := ReportLib.parse_args(OS.get_cmdline_user_args())
	var error := String(parsed.get("error", ""))
	if not error.is_empty():
		printerr(error)
		printerr(USAGE)
		quit(2)
		return
	var policy := String(parsed.get("policy", ReportLib.DEFAULT_POLICY))
	var sector_start := int(parsed.get("sector_start", 1))
	var sector_end := int(parsed.get("sector_end", ReportLib.TOTAL_SECTORS))
	var seeds: Array[int] = []
	for seed_value in parsed.get("seeds", []):
		seeds.append(int(seed_value))
	var settings_script: Script = load(SETTINGS_SCRIPT)
	var settings: Variant = settings_script.call("instance")
	var was_typing_enabled := bool(settings.get("typing_segments_enabled"))
	settings.set("typing_segments_enabled", false)
	var events: Array = []
	for seed_value in seeds:
		events.append_array(play_campaign(root, seed_value, policy, sector_start, sector_end))
	settings.set("typing_segments_enabled", was_typing_enabled)
	var meta := {
		"seeds": seeds.duplicate(),
		"policy": policy,
		"sector_start": sector_start,
		"sector_end": sector_end,
	}
	print(ReportLib.format_report(events, meta))
	quit()


## Plays one campaign. Returns the flat event list the lib summarises.
static func play_campaign(parent: Node, run_seed: int, policy: String,
		sector_start: int, sector_end: int) -> Array:
	var events: Array = []
	var world_script: Script = load(WORLD_SCRIPT)
	var run_script: Script = load(RUN_SCRIPT)
	var meta_script: Script = load(META_SCRIPT)
	var registry_script: Script = load(REGISTRY_SCRIPT)
	var modifier_script: Script = load(MODIFIER_SCRIPT)
	var flow_script: Script = load(FLOW_SCRIPT)
	var autopilot_script: Script = load(AUTOPILOT_SCRIPT)
	var world := world_script.new() as Node2D
	parent.add_child(world)
	world.set_physics_process(false)
	var run := run_script.new(run_seed) as RefCounted
	var meta := meta_script.new() as RefCounted
	var registry: Variant = registry_script.call("load_dir")
	meta.call("begin", run, null, registry)
	modifier_script.call("assign_to_map", run.get("sector_map"), run_seed)
	var layout: Variant = load(LAYOUT_PATH)
	world.call("setup_run", layout, run.call("rules"), int(run.call("start_lives")),
		autopilot_script.new())
	var policy_rng := ReportLib.make_policy_rng(run_seed)
	var outcome: Array = [null]
	var on_finished := func(won: bool) -> void: outcome[0] = won
	world.connect("sector_finished", on_finished)
	# Loot scrap and relic drops, the same hook RunController installs.
	var event_bus: Node = parent.get_node_or_null("EventBus")
	var on_kill := func(_enemy_id: StringName, _at: Vector2, _points: int) -> void:
		meta.call("on_kill")
	if event_bus != null:
		event_bus.connect("enemy_destroyed", on_kill)
	var campaign_won := false
	var sectors_reached := 0
	for sector_number in range(sector_start, sector_end + 1):
		sectors_reached = sector_number
		var start_scrap := _scrap(meta)
		var start_lives := int(world.get("lives"))
		var start_tick := int(world.get("tick_count"))
		events.append({
			"kind": ReportLib.KIND_SECTOR_START,
			"campaign": run_seed,
			"sector": sector_number,
			"scrap": start_scrap,
			"lives": start_lives,
		})
		var rules: Variant = meta.call("apply_relics", run.call("rules"))
		var node: Variant = run.get("current_route")
		if node != null and node.has_meta(&"sector_modifier"):
			rules = flow_script.call("rules_with_modifier", rules,
				node.get_meta(&"sector_modifier"))
		var level: Variant = flow_script.call("level_for_sector", run,
			int(run.get("sector")), &"")
		var stage: Variant = level.get("stage")
		var track: Variant = level.get("track")
		outcome[0] = null
		world.call("begin_sector", stage, rules, run.call("sector_rng"),
			int(run.call("sector_rank")), track, int(run.get("sector")))
		var cap := MAX_SECTOR_TICKS * (TRACK_TICK_MULTIPLIER if track != null else 1)
		for _tick in cap:
			world.call("step", DT)
			if outcome[0] != null:
				break
		var cleared: bool = outcome[0] == true
		var lives_lost := maxi(0, start_lives - int(world.get("lives")))
		var score: Variant = world.get("score")
		run.call("record_sector", world.get("stats"), int(score.get("score")),
			int(score.get("max_chain")), cleared)
		if cleared:
			meta.call("on_sector_cleared", int(run.get("sector")))
		var end_scrap := _scrap(meta)
		events.append({
			"kind": ReportLib.KIND_SECTOR_END,
			"campaign": run_seed,
			"sector": sector_number,
			"cleared": cleared,
			"ticks": int(world.get("tick_count")) - start_tick,
			"lives_lost": lives_lost,
			"earned": maxi(0, end_scrap - start_scrap),
			"scrap": end_scrap,
		})
		if not cleared:
			break
		if sector_number == sector_end:
			campaign_won = true
			break
		take_draft(events, run, registry, world, policy, policy_rng, run_seed, sector_number)
		var route_index := take_route(events, run, policy, policy_rng, run_seed)
		var kind: Variant = meta.call("commit", route_index)
		run.call("advance")
		if bool(meta.call("needs_prompt", kind)):
			resolve_prompt(events, meta, world, kind, policy, policy_rng, run_seed)
	events.append({
		"kind": ReportLib.KIND_CAMPAIGN,
		"campaign": run_seed,
		"won": campaign_won,
		"sectors_reached": sectors_reached,
	})
	if world.is_connected("sector_finished", on_finished):
		world.disconnect("sector_finished", on_finished)
	if event_bus != null and event_bus.is_connected("enemy_destroyed", on_kill):
		event_bus.disconnect("enemy_destroyed", on_kill)
	world.free()
	return events


## Rolls the between-sector draft and applies the policy's pick.
static func take_draft(events: Array, run: RefCounted, registry: Variant,
		world: Node2D, policy: String, policy_rng: RandomNumberGenerator,
		campaign: int, sector: int) -> void:
	var offer: Array = run.call("roll_draft", registry)
	if offer.is_empty():
		return
	var ids: Array[String] = []
	var candidates: Array = []
	for def_value in offer:
		var id := String(def_value.get("id"))
		ids.append(id)
		candidates.append({"id": id, "score": float(def_value.get("rarity"))})
	_record_offer(events, campaign, sector, ReportLib.SOURCE_DRAFT, ids)
	var index := ReportLib.policy_choice(policy, policy_rng, candidates)
	if index < 0 or index >= offer.size():
		return
	var chosen: Variant = offer[index]
	var rules: Variant = run.call("rules")
	var before := int(rules.call("i", "extra_lives"))
	run.call("add_upgrade", chosen)
	rules = run.call("rules")
	var gained := int(rules.call("i", "extra_lives")) - before
	if gained > 0:
		world.set("lives", int(world.get("lives")) + gained)
	_record_pick(events, campaign, sector, ReportLib.SOURCE_DRAFT, String(chosen.get("id")))


## Offers the run's next routes and records each route's optional modifier.
## Returns the chosen index for RunMeta.commit (the controller contract).
static func take_route(events: Array, run: RefCounted, policy: String,
		policy_rng: RandomNumberGenerator, campaign: int) -> int:
	var routes: Array = run.call("offered_routes")
	if routes.is_empty():
		return -1
	var ids: Array[String] = []
	var candidates: Array = []
	for i in routes.size():
		var node: Variant = routes[i]
		if node.has_meta(&"sector_modifier"):
			var modifier: Variant = node.get_meta(&"sector_modifier")
			ids.append(String(modifier.get("id")))
		candidates.append({
			"id": String(node.get("id")),
			"score": float(node.get("rank_delta")) + float(node.get("rarity_bonus")),
		})
	if not ids.is_empty():
		_record_offer(events, campaign, int(run.get("sector")) + 1,
			ReportLib.SOURCE_ROUTE, ids)
	var index := ReportLib.policy_choice(policy, policy_rng, candidates)
	if index < 0 or index >= routes.size():
		index = 0
	var chosen: Variant = routes[index]
	run.call("choose_route", chosen.get("id"))
	if chosen.has_meta(&"sector_modifier"):
		var modifier: Variant = chosen.get_meta(&"sector_modifier")
		_record_pick(events, campaign, int(run.get("sector")) + 1,
			ReportLib.SOURCE_ROUTE, String(modifier.get("id")))
	return index


## Resolves a shop/elite/rest/boon stop with the policy instead of the UI.
static func resolve_prompt(events: Array, meta: RefCounted, world: Node2D,
		kind: Variant, policy: String, policy_rng: RandomNumberGenerator,
		campaign: int) -> void:
	var sector := _sector(meta)
	var which := String(meta.call("present", kind, world))
	if which == "shop":
		resolve_shop(events, meta, world, policy, policy_rng, campaign, sector)
		meta.call("close_shop")
	else:
		resolve_boon(events, meta, policy, policy_rng, campaign, sector)


static func resolve_shop(events: Array, meta: RefCounted, world: Node2D,
		policy: String, policy_rng: RandomNumberGenerator, campaign: int,
		sector: int) -> void:
	events.append({
		"kind": ReportLib.KIND_SHOP_ENTRY,
		"campaign": campaign,
		"sector": sector,
		"scrap": _scrap(meta),
	})
	var stock: Array = meta.get("stock")
	var prices: Array = meta.get("prices")
	var scrap: Variant = meta.get("scrap")
	var ids: Array[String] = []
	var candidates: Array = []
	for i in stock.size():
		var def: Variant = stock[i]
		var price := int(prices[i])
		ids.append(String(def.get("id")))
		if bool(scrap.call("can_buy", price)):
			candidates.append({"id": String(def.get("id")), "price": price,
				"score": float(price)})
	_record_offer(events, campaign, sector, ReportLib.SOURCE_SHOP, ids)
	var choice := ReportLib.policy_choice(policy, policy_rng, candidates)
	if choice < 0 or choice >= candidates.size():
		return
	var entry: Dictionary = candidates[choice]
	var bought_id := String(entry.get("id", ""))
	var price := int(entry.get("price", 0))
	var index := _stock_index(stock, bought_id)
	if index < 0:
		return
	if bool(meta.call("buy", index, world)):
		_record_pick(events, campaign, sector, ReportLib.SOURCE_SHOP, bought_id)
		events.append({
			"kind": ReportLib.KIND_BUY,
			"campaign": campaign,
			"sector": sector,
			"id": bought_id,
			"cost": price,
		})


static func resolve_boon(events: Array, meta: RefCounted, policy: String,
		policy_rng: RandomNumberGenerator, campaign: int, sector: int) -> void:
	var boons: Variant = meta.get("boons")
	if boons == null:
		return
	var offers: Array = boons.call("current_offer")
	if offers.is_empty():
		return
	var boon_script: Script = load(BOON_SCRIPT)
	var ids: Array[String] = []
	var candidates: Array = []
	for i in offers.size():
		var boon: Dictionary = offers[i]
		var id := String(boon.get("id", ""))
		ids.append(id)
		candidates.append({
			"id": id,
			"score": float(boon_script.call("rarity_rank",
				String(boon.get("rarity", "common")))),
		})
	_record_offer(events, campaign, sector, ReportLib.SOURCE_BOON, ids)
	var choice := ReportLib.policy_choice(policy, policy_rng, candidates)
	if choice < 0 or choice >= candidates.size():
		return
	var picked: Dictionary = meta.call("pick_boon", choice)
	if picked.is_empty():
		return
	_record_pick(events, campaign, sector, ReportLib.SOURCE_BOON,
		String(picked.get("id", "")))


static func _scrap(meta: RefCounted) -> int:
	var scrap: Variant = meta.get("scrap")
	return int(scrap.get("scrap"))


static func _sector(meta: RefCounted) -> int:
	var run: Variant = meta.get("run")
	return int(run.get("sector")) + 1


static func _stock_index(stock: Array, id: String) -> int:
	for i in stock.size():
		var def: Variant = stock[i]
		if String(def.get("id")) == id:
			return i
	return -1


static func _record_offer(events: Array, campaign: int, sector: int,
		source: String, ids: Array) -> void:
	if ids.is_empty():
		return
	events.append({
		"kind": ReportLib.KIND_OFFER,
		"campaign": campaign,
		"sector": sector,
		"source": source,
		"ids": ids.duplicate(),
	})


static func _record_pick(events: Array, campaign: int, sector: int,
		source: String, id: String) -> void:
	events.append({
		"kind": ReportLib.KIND_PICK,
		"campaign": campaign,
		"sector": sector,
		"source": source,
		"id": id,
	})
