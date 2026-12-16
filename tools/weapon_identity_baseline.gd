extends SceneTree
## Observes one real main.tscn/RunController autoplay campaign at fixed 60 Hz.
## No gameplay resource, intent, draft, route, typing or loadout is substituted.
## Run with --headless --path . -s res://tools/weapon_identity_baseline.gd --
##   --autoplay --seed=7 --max-steps=120000 --output=res://...json

const Metrics = preload("res://tools/weapon_identity_baseline_metrics.gd")
const DT := 1.0 / 60.0

var main: Node
var world: Variant
var controller: Variant
var bus: Node
var report: Dictionary
var sector: Dictionary = {}
var tunnel: Dictionary = {}
var perf_samples: Array = []
var max_entities := 0
var max_bullets := 0
var max_pickups := 0
var started_wall_us := 0
var last_charge_shots := 0
var last_charge_bullets := 0
var last_reflect_s := 0.0
var overdrive_was_active := false
var last_rack_active := 0
var health_before: Dictionary = {}
var observed_health: Dictionary = {}
var boss_rows_by_entity: Dictionary = {}
var owned_shop: Dictionary = {}
var driver_iterations := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := _args()
	var run_seed := int(args.get("seed", 7))
	var max_steps := maxi(1, int(args.get("max-steps", 120000)))
	report = Metrics.new_report(run_seed, max_steps)
	started_wall_us = Time.get_ticks_usec()
	var scene: PackedScene = load("res://src/core/main.tscn") as PackedScene
	if scene == null:
		_finish(args, "main_scene_load_failed")
		return
	main = scene.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	world = main.get_node("World")
	controller = main.get_node("RunController")
	bus = root.get_node("EventBus")
	world.set_physics_process(false)
	controller.set_process(false)
	_connect_events()
	for step_index in max_steps:
		if bool(report.get("run_ended", false)):
			break
		driver_iterations += 1
		var before_mode: Variant = world.tunnel.mode
		var rail_before: Dictionary = _rail_before(before_mode)
		var running: bool = world.running
		var tick_start := Time.get_ticks_usec()
		if running:
			world.step(DT)
		if not bool(report.get("run_ended", false)):
			controller._process(DT)
		if running:
			perf_samples.append(float(Time.get_ticks_usec() - tick_start) * 0.001)
		_observe_step(before_mode, rail_before)
		if driver_iterations % 6000 == 0:
			print("WI-BASELINE progress steps=", driver_iterations, " world_ticks=", world.tick_count,
				" state=", controller.state, " sector=", controller.run.sector + 1 if controller.run != null else 0)
		if step_index + 1 >= max_steps:
			report["timed_out"] = not bool(report.get("run_ended", false))
	_finalize_sector()
	report["driver_steps_taken"] = driver_iterations
	report["performance"]["sampled_world_steps"] = perf_samples.size()
	report["performance"] = Metrics.perf_summary(perf_samples)
	report["performance"]["scope"] = "headless world.step plus RunController._process; observation excluded; not rendered frame time"
	report["performance"]["max_entities"] = max_entities
	report["performance"]["max_bullets"] = max_bullets
	report["performance"]["max_pickups"] = max_pickups
	report["wall_time_ms"] = float(Time.get_ticks_usec() - started_wall_us) * 0.001
	report = Metrics.classify(report)
	_finish(args, "")


func _args() -> Dictionary:
	var out: Dictionary = {}
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--") and arg.contains("="):
			var pair := arg.trim_prefix("--").split("=", true, 1)
			out[pair[0]] = pair[1]
	return out


func _finish(args: Dictionary, forced_invalid: String) -> void:
	if not forced_invalid.is_empty():
		report["invalid_reason"] = forced_invalid
		report["status"] = Metrics.STATUS_INVALID
	var run_seed := int(report.get("seed", 7))
	var path := String(args.get("output", "res://docs/integration/weapon_identity/baseline_seed%d.json" % run_seed))
	report["output_path"] = path
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("WI-BASELINE output open failed: ", path, " error=", FileAccess.get_open_error())
		quit(2)
		return
	file.store_string(JSON.stringify(report, "\t", true))
	file.close()
	print("WI-BASELINE ", path, " status=", report.get("status"), " reason=", report.get("invalid_reason"),
		" counts=", JSON.stringify(report.get("counts", {})))
	if is_instance_valid(main):
		main.free()
	quit(1 if report.get("status") in [Metrics.STATUS_INVALID, Metrics.STATUS_TIMEOUT] else 0)


func _connect_events() -> void:
	bus.connect("run_started", _on_run_started)
	bus.connect("run_ended", _on_run_ended)
	bus.connect("sector_started", _on_sector_started)
	bus.connect("sector_cleared", _on_sector_cleared)
	bus.connect("boss_spawned", _on_boss_spawned)
	bus.connect("boss_defeated", _on_boss_defeated)
	bus.connect("boss_escaped", _on_boss_escaped)
	bus.connect("player_died", _on_player_died)
	bus.connect("typing_segment_started", _on_typing_started)
	bus.connect("typing_segment_ended", _on_typing_ended)
	bus.connect("typing_word_completed", _on_typing_word)
	bus.connect("typing_letter", _on_typing_letter)
	bus.connect("typing_mistake", _on_typing_mistake)
	bus.connect("upgrades_offered", _on_upgrades_offered)
	bus.connect("upgrade_chosen", _on_upgrade_chosen)
	bus.connect("route_offered", _on_route_offered)
	bus.connect("route_chosen", _on_route_chosen)
	bus.connect("power_activated", _on_power_activated)
	bus.connect("weapon_rack_changed", _on_rack_changed)
	bus.connect("weapon_swap_requested", _on_swap_requested)
	bus.connect("overdrive_changed", _on_overdrive_changed)
	bus.connect("overdrive_finished", _on_overdrive_finished)
	world.sector_finished.connect(_on_world_finished)


func _on_run_started(run_seed: int) -> void:
	last_charge_shots = 0
	last_charge_bullets = 0
	last_reflect_s = 0.0
	last_rack_active = 0
	var settings_script: Script = load("res://src/core/settings.gd")
	var settings: Variant = settings_script.call("instance")
	var accessibility_script: Script = load("res://src/core/accessibility_options.gd")
	var accessibility: Variant = accessibility_script.get("live")
	var difficulty_script: Script = load("res://src/core/difficulty_level.gd")
	report["config"] = {
		"scene": "res://src/core/main.tscn", "run_controller": true,
		"seed": run_seed, "autoplay": controller.autoplay,
		"profile_read_only": controller.profile.read_only,
		"pressure": controller.run.pressure, "daily": controller.run.is_daily(),
		"type_pew": controller.run_typing, "typing_segments": settings.typing_segments_enabled,
		"typing_difficulty": controller.run_typing_difficulty,
		"difficulty": difficulty_script.call("id_name", controller.run_difficulty),
		"dynamic_difficulty": world.difficulty.director.enabled,
		"steady_difficulty": world._steady_difficulty,
		"game_speed": accessibility.game_speed if accessibility != null else 1.0,
		"deck": String(controller.selected_deck_id), "campaign_start": controller.run.campaign_start,
		"start_lives": world.lives, "auto_fire": settings.auto_fire,
		"reduced_motion": settings.reduced_motion_enabled,
	}


func _on_run_ended(won: bool, stats: Dictionary) -> void:
	report["run_ended"] = true
	report["run_won"] = won
	report["final_lives"] = world.lives
	report["end_stats"] = stats.duplicate(true)
	_finalize_sector()


func _on_sector_started(index: int, _total: int, stage_name: String) -> void:
	sector = {
		"sector": index + 1, "stage": stage_name, "start_tick": world.tick_count,
		"start_driver_samples": perf_samples.size(), "start_lives": world.lives,
		"start_score": world.score.score, "cleared": false, "world_won": null,
		"scrap": controller.meta.scrap.scrap if controller.meta != null else 0,
		"route_kind": controller.meta.beats.back() if controller.meta != null and not controller.meta.beats.is_empty() else "start",
		"difficulty": {},
	}
	report["sectors"].append(sector)


func _on_sector_cleared(index: int) -> void:
	_count("sector_clears")
	if not sector.is_empty() and int(sector.get("sector", -1)) == index + 1:
		sector["cleared"] = true


func _on_world_finished(won: bool) -> void:
	if not sector.is_empty():
		sector["world_won"] = won
		sector["end_tick"] = world.tick_count
		sector["end_driver_samples"] = perf_samples.size()
		sector["end_lives"] = world.lives
		sector["end_score"] = world.score.score
		sector["world_ticks"] = world.tick_count - int(sector.get("start_tick", 0))


func _finalize_sector() -> void:
	if not sector.is_empty():
		sector["end_lives"] = world.lives
		sector["end_score"] = world.score.score
		sector["end_driver_samples"] = perf_samples.size()


func _boss_is_end(boss_name: String) -> bool:
	return is_instance_valid(world.boss) and world.boss.def != null and world.boss.def.display_name == boss_name


func _on_boss_spawned(boss_name: String) -> void:
	var is_end := _boss_is_end(boss_name)
	var entity: Variant = world.boss if is_end else world.mid_boss
	var row := {
		"sector": int(sector.get("sector", 0)), "name": boss_name,
		"kind": "end" if is_end else "mid",
		"start_tick": world.tick_count, "outcome": "active",
		"entity_instance_id": entity.get_instance_id() if entity != null else 0,
		"damage_scope": "root_and_descendant_health",
	}
	report["bosses"].append(row)
	if entity != null:
		boss_rows_by_entity[entity.get_instance_id()] = row


func _on_boss_defeated(boss_name: String, _at: Vector2) -> void:
	var row := _boss_row(boss_name)
	if row.is_empty():
		return
	row["outcome"] = "kill"
	row["duration_s"] = float(world.tick_count - int(row.get("start_tick", 0))) / 60.0
	_count("end_boss_kills" if String(row.get("kind")) == "end" else "mid_boss_kills")


func _on_boss_escaped(boss_name: String) -> void:
	var row := _boss_row(boss_name)
	if not row.is_empty():
		row["outcome"] = "escape"
		row["duration_s"] = float(world.tick_count - int(row.get("start_tick", 0))) / 60.0
	_count("boss_escapes")


func _boss_row(boss_name: String) -> Dictionary:
	var bosses: Array = report["bosses"]
	for index in range(bosses.size() - 1, -1, -1):
		var row: Dictionary = bosses[index]
		if String(row.get("name")) == boss_name and String(row.get("outcome")) == "active":
			return row
	return {}


func _on_player_died(_at: Vector2, _lives_left: int) -> void:
	_count("player_deaths")


func _on_typing_started(segment_id: StringName) -> void:
	_count("typing_segments")
	report["typing"].append({"sector": int(sector.get("sector", 0)), "id": String(segment_id), "ended": false})


func _on_typing_ended(_segment_id: StringName, stats: Dictionary) -> void:
	var rows: Array = report["typing"]
	if not rows.is_empty():
		var row: Dictionary = rows.back()
		row["ended"] = true
		row["stats"] = stats.duplicate(true)


func _on_typing_word(_target: int, _word: String, _chips: int, _at: Vector2) -> void:
	_count("typing_words")


func _on_typing_letter(_target: int, _index: int, _ch: String) -> void:
	_count("typing_letters")


func _on_typing_mistake(_target: int, _expected: String, _got: String) -> void:
	_count("typing_mistakes")


func _on_upgrades_offered(options: Array) -> void:
	report["drafts"].append({"sector": int(sector.get("sector", 0)), "offered": Metrics.ids(options), "chosen": ""})


func _on_upgrade_chosen(id: StringName) -> void:
	var rows: Array = report["drafts"]
	if not rows.is_empty():
		rows.back()["chosen"] = String(id)


func _on_route_offered(options: Array) -> void:
	var rows: Array[Dictionary] = []
	for option: Variant in options:
		rows.append({"id": String(option.id), "kind": String(option.kind), "rank_delta": option.rank_delta})
	report["routes"].append({"sector": int(sector.get("sector", 0)), "offered": rows, "chosen": ""})


func _on_route_chosen(id: StringName) -> void:
	var rows: Array = report["routes"]
	if not rows.is_empty():
		rows.back()["chosen"] = String(id)


func _on_power_activated(slot_id: StringName, level: int, _at: Vector2) -> void:
	_count("power_activations")
	report["power_choices"].append({"sector": int(sector.get("sector", 0)), "slot": String(slot_id), "level": level})


func _on_swap_requested() -> void:
	_count("swap_requests")


func _on_rack_changed(active: int, slot_a: String, slot_b: String, _flash: float) -> void:
	if active != last_rack_active:
		_count("actual_swaps")
		last_rack_active = active
	report["rack"] = {"active": active, "slot_a": slot_a, "slot_b": slot_b}


func _on_overdrive_changed(_energy: int, active_ticks: int, _converted: int) -> void:
	var active := active_ticks > 0
	if active and not overdrive_was_active:
		_count("overdrive_activations")
	overdrive_was_active = active


func _on_overdrive_finished(_at: Vector2, converted: int, archetype: StringName) -> void:
	_count("overdrive_finishes")
	report["overdrive_finales"].append({"sector": int(sector.get("sector", 0)), "archetype": String(archetype), "converted": converted})


func _count(key: String, amount: int = 1) -> void:
	var counts: Dictionary = report["counts"]
	counts[key] = int(counts.get(key, 0)) + amount


func _observe_step(before_mode: Variant, rail_before: Dictionary) -> void:
	_observe_health()
	_observe_combat_counters()
	_observe_economy()
	_observe_difficulty()
	_observe_entities()
	_rail_after(before_mode, rail_before)
	var after_mode: Variant = world.tunnel.mode
	if before_mode == null and after_mode != null:
		tunnel = {"sector": int(sector.get("sector", 0)), "level": String(world.tunnel.level_id),
			"start_tick": world.tick_count, "charge_rewarded": false, "reflected": false}
		report["tunnels"].append(tunnel)
		_count("tunnel_entries")
	if before_mode != null and after_mode == null and not tunnel.is_empty():
		tunnel["end_tick"] = world.tick_count
		tunnel["duration_s"] = float(int(tunnel["end_tick"]) - int(tunnel["start_tick"])) / 60.0
		tunnel["route"] = world.tunnel.route
		tunnel["return_lives"] = world.lives
		_count("tunnel_returns")


func _rail_before(mode: Variant) -> Dictionary:
	if mode == null or mode.flight == null:
		return {}
	return {"mode": mode, "damage": mode.flight.damage_total,
		"kills": mode.flight.kills, "hp": mode.flight.target_hp.duplicate()}


func _rail_after(before_mode: Variant, before: Dictionary) -> void:
	if before_mode == null or before.is_empty() or before_mode.flight == null:
		return
	var flight: Variant = before_mode.flight
	var accepted := maxf(0.0, flight.damage_total - float(before["damage"]))
	var kill_delta := maxi(0, flight.kills - int(before["kills"]))
	var previous_hp: Dictionary = before["hp"]
	var tick := Metrics.rail_tick(previous_hp, flight.target_hp, accepted, kill_delta)
	report["damage"]["rail"] = Metrics.accumulate_rail_tick(report["damage"]["rail"], tick)
	if not tunnel.is_empty():
		if flight._charge >= 60 and not bool(tunnel.get("charge_rewarded", false)):
			tunnel["charge_rewarded"] = true
			_count("rail_charge_rewards")
		if flight._reflected and not bool(tunnel.get("reflected", false)):
			tunnel["reflected"] = true
			_count("rail_reflections")


func _observe_combat_counters() -> void:
	if world.feel == null or world.feel.kit == null:
		return
	var kit: Variant = world.feel.kit
	var shots := maxi(0, kit.charge_shots - last_charge_shots)
	var bullets := maxi(0, kit.charge_bullets - last_charge_bullets)
	_count("side_charge_volleys", shots)
	_count("side_charge_bullets", bullets)
	last_charge_shots = kit.charge_shots
	last_charge_bullets = kit.charge_bullets
	var reflect_s: float = kit.reflect_chain.last_reflect_s
	if reflect_s > 0.0 and not is_equal_approx(reflect_s, last_reflect_s):
		_count("side_reflections")
		if int(kit.last_reflect.get("hitstop_frames", 0)) > 0:
			_count("side_perfect_reflections")
	last_reflect_s = reflect_s


func _observe_health() -> void:
	for entity: Variant in world.ctx.enemies.duplicate():
		_observe_entity(entity)


func _observe_entity(entity: Variant, root_boss: Variant = null) -> void:
	if root_boss == null and (entity == world.boss or entity == world.mid_boss):
		root_boss = entity
	var health: Variant = entity.health()
	if health != null and not observed_health.has(health.get_instance_id()):
		observed_health[health.get_instance_id()] = true
		health_before[health.get_instance_id()] = health.hp
		var boss_entity_id: int = root_boss.get_instance_id() if root_boss != null else 0
		health.damaged.connect(_on_health_damaged.bind(health, boss_entity_id))
	for child: Node in entity.get_children():
		if child.has_method("health") and child.has_method("get_components"):
			_observe_entity(child, root_boss)


func _on_health_damaged(amount: float, remaining: float, health: Variant, boss_entity_id: int) -> void:
	var key: int = health.get_instance_id()
	var before := float(health_before.get(key, remaining + amount))
	var effective := maxf(0.0, before - remaining)
	health_before[key] = remaining
	var damage: Dictionary = report["damage"]["side"]
	damage["accepted_amount"] = float(damage["accepted_amount"]) + amount
	damage["effective_hp"] = float(damage["effective_hp"]) + effective
	damage["overkill"] = float(damage["overkill"]) + maxf(0.0, amount - effective)
	damage["hits"] = int(damage["hits"]) + 1
	Metrics.attribute_boss_damage(boss_rows_by_entity, boss_entity_id, amount, effective)


func _observe_economy() -> void:
	if controller.meta == null:
		return
	var economy: Variant = controller.meta.scrap
	for id: StringName in economy.owned_ids:
		if owned_shop.has(id):
			continue
		owned_shop[id] = true
		_count("shop_purchases")
		report["purchases"].append({"sector": int(sector.get("sector", 0)), "id": String(id),
			"paid": int(economy.to_dict().get("paid", {}).get(String(id), 0))})
	if driver_iterations % 60 == 0 or bool(report.get("run_ended", false)):
		report["economy"] = economy.to_dict()
		report["economy"]["beats"] = controller.meta.beats.duplicate()
		report["economy"]["relics"] = controller.meta.relics.items().duplicate(true)
		report["economy"]["boons"] = controller.meta.boon_ids.duplicate()


func _observe_difficulty() -> void:
	if driver_iterations % 15 != 0:
		return
	var resolved: Dictionary = world.ctx.resolved_difficulty
	if resolved.is_empty() or sector.is_empty():
		return
	var summary: Dictionary = sector["difficulty"]
	var breakdown: Dictionary = resolved.get("breakdown", {})
	for channel: String in breakdown:
		var value := float(resolved[channel])
		if not summary.has(channel):
			summary[channel] = {"min": value, "max": value, "last": value}
		else:
			summary[channel]["min"] = minf(float(summary[channel]["min"]), value)
			summary[channel]["max"] = maxf(float(summary[channel]["max"]), value)
			summary[channel]["last"] = value
	if summary.has("spawn_rate"):
		sector["build_power_last"] = float(resolved["breakdown"]["enemy_hp"]["build_power"])


func _observe_entities() -> void:
	var entities: int = world.ctx.enemies.size()
	var bullets := 0
	for pool: Variant in world.bullets.pools:
		bullets += pool.count
	var pickups: int = world.pickups.get_child_count()
	max_entities = maxi(max_entities, entities)
	max_bullets = maxi(max_bullets, bullets)
	max_pickups = maxi(max_pickups, pickups)
	if not sector.is_empty():
		sector["max_entities"] = maxi(int(sector.get("max_entities", 0)), entities)
		sector["max_bullets"] = maxi(int(sector.get("max_bullets", 0)), bullets)
		sector["max_pickups"] = maxi(int(sector.get("max_pickups", 0)), pickups)
