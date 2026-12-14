class_name RunFlowHelpers
extends RefCounted
## Pure run-flow decisions and reward maths extracted from RunController.


class FusionDiscovery extends RefCounted:
	var discovered := false
	var display_name := ""


static func load_starting_decks(decks: Dictionary, power_bar_dir: String, fallback_path: String,
		default_deck_id: StringName) -> PowerBarDef:
	decks.clear()
	for res in ResourceDirectory.load_all(power_bar_dir):
		if res is PowerBarDef:
			var bar: PowerBarDef = res
			var id: StringName = bar.id
			if id == &"":
				id = StringName(bar.resource_path.get_file().get_basename())
			decks[id] = bar
	if decks.has(default_deck_id):
		return decks[default_deck_id] as PowerBarDef
	return load(fallback_path) as PowerBarDef


static func valid_start_level(level_id: String) -> StringName:
	var start_level := StringName(level_id)
	if start_level != &"" and LevelLibrary.by_id(start_level) == null:
		push_warning("Unknown level '%s'" % start_level)
		return &""
	return start_level


static func random_seed() -> int:
	return int(Time.get_unix_time_from_system() * 1000.0 + Time.get_ticks_usec()) % 1000000


static func resolve_run_seed(requested_seed: int, cli_seed: int, daily: bool) -> Dictionary:
	var seed := requested_seed
	var next_cli_seed := cli_seed
	if seed < 0:
		seed = cli_seed if cli_seed >= 0 else random_seed()
		next_cli_seed = -1
	var date := RunOptions.today() if daily else ""
	if daily:
		seed = RunOptions.daily_seed(date)
	return {"seed": seed, "cli_seed": next_cli_seed, "date": date}


static func create_run(run_seed: int, start_level: StringName, deck_id: StringName,
		pressure: int, daily: bool, date: String, registry: UpgradeRegistry,
		campaign_start: int = 1) -> RunState:
	var new_run := RunState.new(run_seed, start_level, deck_id, campaign_start)
	new_run.set_pressure(pressure)
	new_run.daily_date = date
	var gift: UpgradeDef = RunOptions.daily_gift(registry, date) if daily else null
	if gift != null:
		new_run.add_upgrade(gift)
	return new_run


static func level_for_sector(run: RunState, sector: int, start_level: StringName) -> LevelDef:
	var desired_id := run.current_level_id() if run != null else &""
	var next: LevelDef = LevelLibrary.by_id(desired_id) if desired_id != &"" else null
	if next == null:
		next = LevelLibrary.for_sector(sector, start_level)
	if next == null:
		push_error("No LevelDef in %s" % LevelLibrary.DIR)
	return next


## Sector rules are run.rules() plus the chosen route's modifier for this sector
## only. The patch is rebuilt every call and never written back to the run.
static func rules_with_modifier(base: RuleSet, modifier: ModifierDef) -> RuleSet:
	if modifier == null or modifier.effects.is_empty():
		return base
	var patched := RuleSet.new()
	patched.values = base.values.duplicate()
	var patch := UpgradeDef.new()
	patch.id = modifier.id
	patch.effects = modifier.effects
	patched.apply(patch)
	return patched


static func apply_upgrade_choice(run: RunState, offer: Array[UpgradeDef], id: StringName) -> int:
	var before := run.rules().i("extra_lives")
	for def in offer:
		if def.id == id:
			run.add_upgrade(def)
			break
	return run.rules().i("extra_lives") - before


static func choose_route_or_first(run: RunState, route_id: StringName,
		offer: Array[RunState.RouteNode]) -> RunState.RouteNode:
	var chosen := run.choose_route(route_id)
	if chosen == null and not offer.is_empty():
		chosen = run.choose_route(offer[0].id)
	return chosen


static func copy_upgrade_defs_from(cards: Array, out: Array[UpgradeDef]) -> void:
	out.clear()
	for card in cards:
		if card is UpgradeDef:
			var def: UpgradeDef = card
			out.append(def)


## Skip is a real choice: spend shards on extra ships and move on without a
## card. Autoplay never calls the picker, so the bot still only ever picks.
static func spend_skip_shards(picker: DraftPicker) -> int:
	var ships := picker.shards_to_lives()
	if ships > 0:
		picker.shards -= ships * DraftPicker.SHARDS_PER_SHIP
	return ships


static func choose_first_offered_route(run: RunState) -> void:
	var routes := run.offered_routes()
	if not routes.is_empty():
		run.choose_route(routes[0].id)


## The bot's draft taste: weapon rewiring first (it films best), then rare.
static func autoplay_pick(offer: Array[UpgradeDef]) -> UpgradeDef:
	var best: UpgradeDef = null
	var best_score := -INF
	for def in offer:
		var s := float(def.rarity) + (10.0 if "weapon" in def.tags else 0.0) + (2.0 if "power" in def.tags else 0.0)
		if s > best_score:
			best_score = s
			best = def
	return best


## Autoplay always takes the first offered route.
static func autoplay_pick_route(offer: Array[RunState.RouteNode]) -> RunState.RouteNode:
	return offer[0] if not offer.is_empty() else null


static func end_run_stats(run: RunState, mode: String, is_best: bool,
		discoveries: Array[String]) -> Dictionary:
	var names: Array[String] = []
	for def in run.upgrades:
		names.append(def.display_name)
	var stats := run.stats.duplicate()
	stats.merge({"seed": run.run_seed, "score": run.score, "sector": run.sector + 1,
		"total_sectors": RunState.TOTAL_SECTORS, "upgrades": names, "mode": mode,
		"mode_label": RunOptions.mode_label(run.pressure, run.is_daily(), run.daily_date),
		"new_best": is_best, "discovered": discoveries.duplicate()})
	return stats


## Folds the run into the profile. Bot runs leave it untouched.
static func record_run(profile: Profile, run: RunState, won: bool, autoplay: bool) -> bool:
	if autoplay or profile == null:
		return false
	var is_best := profile.record_run(run.mode(), run.score, won, run.pressure, run.daily_date)
	profile.save()
	return is_best


static func record_fusion_discovery(profile: Profile, recipe_id: StringName) -> FusionDiscovery:
	var out := FusionDiscovery.new()
	if profile == null:
		return out
	profile.fusions_ignited += 1
	if profile.discover(recipe_id):
		var recipe := FusionLibrary.recipe(recipe_id)
		out.discovered = true
		out.display_name = recipe.display_name if recipe != null else String(recipe_id)
		profile.save()
	return out
