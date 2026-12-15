extends SceneTree

const ReportLib = preload("res://tools/campaign_report_lib.gd")
const BaseReport = preload("res://tools/campaign_report.gd")
const POLICY_BASELINE := "baseline"
const POLICY_DUAL := "dual"
const DEFAULT_POLICY := POLICY_BASELINE
const POLICIES: Array[String] = [POLICY_BASELINE, POLICY_DUAL]
const META_POLICY := ReportLib.POLICY_GREEDY_COST
const SIM_POLICY_PATH := "res://src/sim/policies/sim_policy.gd"
const DUAL_POLICY_PATH := "res://src/sim/policies/dual_weapon_policy.gd"
const RACK_SCRIPT_PATH := "res://src/weapons/weapon_rack.gd"
const USAGE := "usage: godot --headless --path . -s tools/campaign_report_policies.gd -- --seeds=0-1 [--policy=baseline|dual] [--sectors=1-5]"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var parsed := parse_args(OS.get_cmdline_user_args())
	var error := String(parsed.get("error", ""))
	if not error.is_empty():
		printerr(error)
		printerr(USAGE)
		quit(2)
		return
	var policy_name := String(parsed.get("policy", DEFAULT_POLICY))
	var sector_start := int(parsed.get("sector_start", 1))
	var sector_end := int(parsed.get("sector_end", ReportLib.TOTAL_SECTORS))
	var seeds: Array[int] = []
	for seed_value: Variant in parsed.get("seeds", []):
		seeds.append(int(seed_value))
	var settings_script: Script = load(BaseReport.SETTINGS_SCRIPT)
	var settings: Variant = settings_script.call("instance")
	var was_typing_enabled := bool(settings.get("typing_segments_enabled"))
	settings.set("typing_segments_enabled", false)
	var events: Array = []
	for seed_value: int in seeds:
		events.append_array(play_campaign(root, seed_value, policy_name, sector_start, sector_end))
	settings.set("typing_segments_enabled", was_typing_enabled)
	print(ReportLib.format_report(events, {
		"seeds": seeds.duplicate(),
		"policy": policy_name,
		"sector_start": sector_start,
		"sector_end": sector_end,
	}))
	quit()


static func parse_args(args: PackedStringArray) -> Dictionary:
	var policy := DEFAULT_POLICY
	var forwarded := PackedStringArray()
	for arg: String in args:
		if arg.begins_with("--policy="):
			policy = arg.trim_prefix("--policy=").strip_edges()
		else:
			forwarded.append(arg)
	forwarded.append("--policy=" + ReportLib.POLICY_FIRST)
	var parsed := ReportLib.parse_args(forwarded)
	if String(parsed.get("error", "")).is_empty() and not POLICIES.has(policy):
		parsed["error"] = "unknown policy: %s" % policy
		policy = DEFAULT_POLICY
	parsed["policy"] = policy
	return parsed


static func make_policy(policy_name: String) -> RefCounted:
	if not POLICIES.has(policy_name):
		return null
	var path := DUAL_POLICY_PATH if policy_name == POLICY_DUAL else SIM_POLICY_PATH
	var script := load(path) as Script
	return script.new() as RefCounted if script != null else null


static func play_campaign(parent: Node, run_seed: int, policy_name: String,
		sector_start: int, sector_end: int) -> Array:
	var events: Array = []
	var policy := make_policy(policy_name)
	if policy == null:
		return events
	var world_script: Script = load(BaseReport.WORLD_SCRIPT)
	var run_script: Script = load(BaseReport.RUN_SCRIPT)
	var meta_script: Script = load(BaseReport.META_SCRIPT)
	var registry_script: Script = load(BaseReport.REGISTRY_SCRIPT)
	var modifier_script: Script = load(BaseReport.MODIFIER_SCRIPT)
	var flow_script: Script = load(BaseReport.FLOW_SCRIPT)
	var autopilot_script: Script = load(BaseReport.AUTOPILOT_SCRIPT)
	var world := world_script.new() as Node2D
	parent.add_child(world)
	world.set_physics_process(false)
	var run := run_script.new(run_seed) as RefCounted
	var meta := meta_script.new() as RefCounted
	var registry: Variant = registry_script.call("load_dir")
	meta.call("begin", run, null, registry)
	modifier_script.call("assign_to_map", run.get("sector_map"), run_seed)
	var layout: Variant = load(BaseReport.LAYOUT_PATH)
	world.call("setup_run", layout, run.call("rules"), int(run.call("start_lives")),
		autopilot_script.new())
	var rack := run.get("rack") as RefCounted
	if policy_name == POLICY_DUAL:
		_bind_rack(world, rack)
	var policy_rng := ReportLib.make_policy_rng(run_seed)
	var outcome: Array = [null]
	var on_finished := func(won: bool) -> void: outcome[0] = won
	world.connect("sector_finished", on_finished)
	var event_bus: Node = parent.get_node_or_null("EventBus")
	var on_kill := func(_enemy_id: StringName, _at: Vector2, _points: int) -> void:
		meta.call("on_kill")
	if event_bus != null:
		event_bus.connect("enemy_destroyed", on_kill)
	var campaign_won := false
	var sectors_reached := 0
	for sector_number: int in range(sector_start, sector_end + 1):
		sectors_reached = sector_number
		var start_scrap := int(BaseReport._scrap(meta))
		var start_lives := int(world.get("lives"))
		var start_tick := int(world.get("tick_count"))
		events.append({
			"kind": ReportLib.KIND_SECTOR_START,
			"campaign": run_seed,
			"sector": sector_number,
			"scrap": start_scrap,
			"lives": start_lives,
		})
		var rules: Variant = _sector_rules(run, meta, flow_script)
		var level: Variant = flow_script.call("level_for_sector", run, int(run.get("sector")), &"")
		var stage: Variant = level.get("stage")
		var track: Variant = level.get("track")
		outcome[0] = null
		world.call("begin_sector", stage, rules, run.call("sector_rng"),
			int(run.call("sector_rank")), track, int(run.get("sector")))
		var cap := BaseReport.MAX_SECTOR_TICKS * (BaseReport.TRACK_TICK_MULTIPLIER if track != null else 1)
		for _tick: int in cap:
			world.call("step", BaseReport.DT)
			if outcome[0] != null:
				break
			if policy_name == POLICY_DUAL:
				_advance_policy(policy, run, meta, world, flow_script)
		var cleared: bool = outcome[0] == true
		var lives_lost := maxi(0, start_lives - int(world.get("lives")))
		var score: Variant = world.get("score")
		run.call("record_sector", world.get("stats"), int(score.get("score")),
			int(score.get("max_chain")), cleared)
		if cleared:
			meta.call("on_sector_cleared", int(run.get("sector")))
		var end_scrap := int(BaseReport._scrap(meta))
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
		take_draft(events, run, registry, world, policy, run_seed, sector_number)
		var route_index := int(BaseReport.take_route(events, run, META_POLICY, policy_rng, run_seed))
		var kind: Variant = meta.call("commit", route_index)
		run.call("advance")
		if bool(meta.call("needs_prompt", kind)):
			BaseReport.resolve_prompt(events, meta, world, kind, META_POLICY, policy_rng, run_seed)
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


static func take_draft(events: Array, run: RefCounted, registry: Variant,
		world: Node2D, policy: RefCounted, campaign: int, sector: int) -> void:
	var offer: Array = run.call("roll_draft", registry)
	if offer.is_empty():
		return
	var ids: Array[String] = []
	for def_value: Variant in offer:
		ids.append(String(def_value.get("id")))
	BaseReport._record_offer(events, campaign, sector, ReportLib.SOURCE_DRAFT, ids)
	var rack := run.get("rack") as RefCounted
	var choice: Dictionary = policy.call("pick_upgrade", offer, rack)
	var chosen: Variant = choice.get("def")
	if chosen == null or not offer.has(chosen):
		return
	var slot := int(choice.get("slot", 0))
	var gained := 0
	if slot == int(rack.get("active")):
		var rules: Variant = run.call("rules")
		var before := int(rules.call("i", "extra_lives"))
		run.call("add_upgrade", chosen)
		rules = run.call("rules")
		gained = int(rules.call("i", "extra_lives")) - before
	elif not bool(rack.call("install", slot, chosen)):
		return
	else:
		var effects: Dictionary = chosen.get("effects")
		gained = int(effects.get("extra_lives", 0))
	if gained > 0:
		world.set("lives", int(world.get("lives")) + gained)
	BaseReport._record_pick(events, campaign, sector, ReportLib.SOURCE_DRAFT, String(chosen.get("id")))


static func _advance_policy(policy: RefCounted, run: RefCounted, meta: RefCounted,
		world: Node2D, flow_script: Script) -> void:
	var controller: Variant = world.get("controller")
	if controller == null:
		return
	var weapons: Variant = controller.get("weapons")
	if weapons == null:
		return
	var rack := run.get("rack") as RefCounted
	var weave: Variant = weapons.get("weave")
	var summary := String(weave.call("compact")) if weave != null else ""
	var ctx: Variant = world.get("ctx")
	var enemies: Array = ctx.get("enemies")
	var boss_active := _alive(world.get("boss")) or _alive(world.get("mid_boss"))
	var state := {
		"rack": rack,
		"core": weapons.get("fusion"),
		"time": float(ctx.get("time")),
		"boss_active": boss_active,
		"enemy_count": enemies.size(),
		"weave_summary": summary,
	}
	if not bool(policy.call("try_swap", state)):
		return
	var rack_script: Script = load(RACK_SCRIPT_PATH)
	rack_script.call("rebind", run)
	weapons.set("swap_volleys", int(rack.get("bonus_volleys")))
	weapons.call("bind_rack", rack)
	world.call("apply_swapped_rules", _sector_rules(run, meta, flow_script))


static func _sector_rules(run: RefCounted, meta: RefCounted, flow_script: Script) -> Variant:
	var rules: Variant = meta.call("apply_relics", run.call("rules"))
	var node: Variant = run.get("current_route")
	if node != null and node.has_meta(&"sector_modifier"):
		rules = flow_script.call("rules_with_modifier", rules, node.get_meta(&"sector_modifier"))
	return rules


static func _bind_rack(world: Node2D, rack: RefCounted) -> void:
	world.set("weapon_rack", rack)
	var controller: Variant = world.get("controller")
	if controller != null:
		var weapons: Variant = controller.get("weapons")
		if weapons != null:
			weapons.call("bind_rack", rack)


static func _alive(entity: Variant) -> bool:
	return entity != null and not bool(entity.get("dead"))
