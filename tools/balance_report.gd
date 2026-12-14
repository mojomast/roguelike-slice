extends SceneTree

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const DT := 1.0 / 60.0
const MAX_TICKS := 60 * 240
const USAGE := "usage: godot --headless --path . -s tools/balance_report.gd -- --level=<id|number> --seeds=<a-b|a,b,c> [--detail]"
const TABLE_HEADER := "| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |"
const TABLE_DIVIDER := "|---:|---|---:|---:|---:|---:|---:|---:|---:|"
const Detail = preload("res://tools/balance_detail_lib.gd")


class DetailRecorder extends RefCounted:
	const SAMPLE_TICKS := 60
	const STEP_SECONDS := 1.0 / 60.0
	const ENEMY_TEAM := 1
	const ENEMY_HURT_LAYER := 2
	const COLLISION_EPSILON := 0.0001
	const CONTACT_QUERY_EXTRA_RADIUS := 6.0
	const CONTACT_QUERY_LIMIT := 8
	const BulletMath = preload("res://src/bullets/bullet_field_math.gd")

	var world: Node2D
	var event_bus: Node
	var records: Dictionary
	var _next_sample_tick := SAMPLE_TICKS
	var _bullet_steps: Array[Dictionary] = []
	var _beam_cause := ""


	func _init(p_world: Node2D, run_seed: int) -> void:
		world = p_world
		records = {"seed": run_seed, "kills": 0, "score": 0, "deaths": [], "shield_hits": [],
			"density": [], "bosses": [], "end_s": 0.0}


	func connect_events(bus: Node) -> void:
		event_bus = bus
		event_bus.connect("boss_spawned", _on_boss_spawned)
		event_bus.connect("boss_defeated", _on_boss_defeated)
		event_bus.connect("shield_hit", _on_shield_hit)
		event_bus.connect("player_died", _on_player_died)


	func disconnect_events() -> void:
		event_bus.disconnect("boss_spawned", _on_boss_spawned)
		event_bus.disconnect("boss_defeated", _on_boss_defeated)
		event_bus.disconnect("shield_hit", _on_shield_hit)
		event_bus.disconnect("player_died", _on_player_died)


	func before_step(dt: float) -> void:
		_bullet_steps.clear()
		var bullet_field: Variant = world.get("bullets")
		var pools: Array = bullet_field.get("pools")
		if pools.size() <= ENEMY_TEAM:
			return
		var pool: Variant = pools[ENEMY_TEAM]
		var defs: Array = bullet_field.get("_defs")
		var positions: PackedVector2Array = pool.get("pos")
		var velocities: PackedVector2Array = pool.get("vel")
		var ages: PackedFloat32Array = pool.get("age")
		var phases: PackedFloat32Array = pool.get("phase")
		var def_indices: PackedInt32Array = pool.get("def_index")
		for index in int(pool.get("count")):
			var def := defs[def_indices[index]] as Resource
			var velocity := BulletMath.step_velocity(velocities[index], float(def.get("turn_rate")),
				float(def.get("accel")), float(def.get("min_speed")), dt) as Vector2
			var motion := velocity * dt
			if float(def.get("wave_amplitude")) != 0.0:
				motion += BulletMath.wave_motion(velocity, float(def.get("wave_amplitude")),
					float(def.get("wave_frequency")), phases[index], ages[index], dt) as Vector2
			_bullet_steps.append({"position": positions[index] + motion, "radius": float(def.get("radius")),
				"cause": "bullet:%s" % String(def.get("id"))})


	func sample_start() -> void:
		_sample(0.0)


	func sample_due() -> void:
		var tick := int(world.get("tick_count"))
		if tick < _next_sample_tick:
			return
		_sample(float(tick) * STEP_SECONDS)
		_next_sample_tick += SAMPLE_TICKS


	func finish() -> Dictionary:
		var stats := world.get("stats") as Dictionary
		var score_keeper: Variant = world.get("score")
		records["kills"] = int(stats.get("kills", 0))
		records["score"] = int(score_keeper.get("score"))
		records["end_s"] = float(int(world.get("tick_count"))) * STEP_SECONDS
		return records


	func _sample(time_s: float) -> void:
		var context: Variant = world.get("ctx")
		var enemies: Array = context.get("enemies")
		var live_count := 0
		for enemy_value in enemies:
			var enemy := enemy_value as Node2D
			if enemy != null and not bool(enemy.get("dead")):
				live_count += 1
		records["density"].append({"time_s": time_s, "enemies": live_count, "boss_alive": _boss_alive()})


	func _boss_alive() -> bool:
		var boss := world.get("boss") as Node2D
		var mid_boss := world.get("mid_boss") as Node2D
		return (boss != null and not bool(boss.get("dead"))) or (mid_boss != null and not bool(mid_boss.get("dead")))


	func _on_boss_spawned(boss_name: String) -> void:
		records["bosses"].append({"name": boss_name, "role": _boss_role(boss_name),
			"spawn_s": _time(), "defeat_s": BalanceDetailLib.UNRECORDED_TIME})
		_wire_boss_beam(_boss_entity(boss_name))


	func _on_boss_defeated(boss_name: String, _at: Vector2) -> void:
		var bosses: Array = records["bosses"]
		for index in range(bosses.size() - 1, -1, -1):
			var boss: Dictionary = bosses[index]
			if String(boss.get("name", "")) == boss_name and float(boss.get("defeat_s", -1.0)) < 0.0:
				boss["defeat_s"] = _time()
				return


	func _on_shield_hit(_at: Vector2) -> void:
		records["shield_hits"].append({"time_s": _time(), "cause": _find_damage_source()})


	func _on_player_died(_at: Vector2, _lives_left: int) -> void:
		records["deaths"].append({"time_s": _time(), "cause": _find_damage_source()})


	func _wire_boss_beam(entity: Node2D) -> void:
		if entity == null:
			return
		var brain_script: Script = load("res://src/boss/boss_brain.gd")
		var brain: Variant = entity.call("get_component", brain_script)
		if brain == null:
			return
		var world_hit := Callable(world, "_player_hit")
		if brain.is_connected("beam_hit_player", world_hit):
			brain.disconnect("beam_hit_player", world_hit)
		brain.connect("beam_hit_player", _on_beam_hit.bind(entity))


	func _on_beam_hit(at: Vector2, entity: Node2D) -> void:
		_beam_cause = _enemy_cause(entity)
		world.call("_player_hit", at)
		_beam_cause = ""


	func _find_damage_source() -> String:
		if not _beam_cause.is_empty():
			return _beam_cause
		var player := world.get("player") as Node2D
		var controller: Variant = world.get("controller")
		var hitbox: Variant = controller.get("hitbox")
		var player_pos := player.global_position
		var hitbox_radius := float(hitbox.get("radius"))
		var track: Variant = world.get("track")
		if track != null and bool(track.call("touches_terrain", player_pos, hitbox_radius)):
			return _terrain_cause(track)
		for step_value in _bullet_steps:
			var step_data: Dictionary = step_value
			var next_pos: Vector2 = step_data["position"]
			var reach := hitbox_radius + float(step_data["radius"])
			if next_pos.distance_squared_to(player_pos) <= reach * reach + COLLISION_EPSILON:
				return String(step_data["cause"])
		var combat: Variant = world.get("combat")
		var hits: Array = combat.call("overlap_circle", player_pos, hitbox_radius + CONTACT_QUERY_EXTRA_RADIUS,
			ENEMY_HURT_LAYER, CONTACT_QUERY_LIMIT)
		for hit in hits:
			var other: Variant = instance_from_id(hit.collider_id)
			if other != null and bool(other.get("contact_damage")):
				var entity := other.call("entity") as Node2D
				if entity != null and not bool(entity.get("dead")):
					return _enemy_cause(entity)
		return BalanceDetailLib.UNKNOWN_CAUSE


	func _terrain_cause(track: Variant) -> String:
		var current := int(track.get("current"))
		var track_def: Variant = track.get("track")
		var segments: Array = track_def.get("segments")
		if current >= 0 and current < segments.size():
			return "terrain:%s" % String(segments[current].get("id"))
		return "terrain"


	func _enemy_cause(entity: Node2D) -> String:
		if entity == null or entity.get("entity_id") == &"":
			return BalanceDetailLib.UNKNOWN_CAUSE
		return "enemy:%s" % String(entity.get("entity_id"))


	func _boss_role(boss_name: String) -> String:
		var mid_boss := world.get("mid_boss") as Node2D
		if mid_boss != null and _boss_name(mid_boss) == boss_name:
			return "mid-boss"
		return "end-boss"


	func _boss_entity(boss_name: String) -> Node2D:
		var mid_boss := world.get("mid_boss") as Node2D
		if mid_boss != null and _boss_name(mid_boss) == boss_name:
			return mid_boss
		var boss := world.get("boss") as Node2D
		return boss if boss != null and _boss_name(boss) == boss_name else null


	func _boss_name(entity: Node2D) -> String:
		var definition: Variant = entity.get("def")
		return String(definition.get("display_name")) if definition != null else ""


	func _time() -> float:
		return float(int(world.get("tick_count"))) * STEP_SECONDS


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
	var level_id: StringName = parsed.get("level_id", &"") as StringName
	var level := find_level(level_id)
	if level == null:
		printerr("unknown level: %s" % String(level_id))
		quit(2)
		return
	print("Balance report: %s" % String(level.id))
	print(TABLE_HEADER)
	print(TABLE_DIVIDER)
	var detailed := bool(parsed.get("detail", false))
	var rows: Array[Dictionary] = []
	var detail_records: Array[Dictionary] = []
	var seeds: Array = parsed.get("seeds", [])
	for seed_value in seeds:
		var row := play_seed(root, level, int(seed_value), detailed)
		rows.append(row)
		print(format_row(row))
		if detailed:
			detail_records.append(row.get("detail", {}))
	print(format_summary(summarize(rows)))
	if detailed:
		for record in detail_records:
			print("")
			print(Detail.format_seed(record))
		print("")
		print(Detail.format_summary(detail_records))
	quit()


static func normalize_level_id(raw: String) -> StringName:
	var value := raw.strip_edges()
	if value.is_valid_int():
		return StringName("level_%d" % value.to_int())
	return StringName(value)


static func parse_args(args: PackedStringArray) -> Dictionary:
	var level_raw := ""
	var seeds_raw := ""
	var detailed := false
	for arg in args:
		if arg.begins_with("--level="):
			level_raw = arg.trim_prefix("--level=")
		elif arg.begins_with("--seeds="):
			seeds_raw = arg.trim_prefix("--seeds=")
		elif arg == "--detail":
			detailed = true
		else:
			return _args_error("unknown argument: %s" % arg)
	if level_raw.strip_edges().is_empty():
		return _args_error("missing --level")
	if seeds_raw.strip_edges().is_empty():
		return _args_error("missing --seeds")
	var parsed_seeds := parse_seeds(seeds_raw)
	var error := String(parsed_seeds.get("error", ""))
	if not error.is_empty():
		return _args_error(error)
	return {
		"level_id": normalize_level_id(level_raw),
		"seeds": parsed_seeds.get("seeds", []),
		"detail": detailed,
		"error": "",
	}


static func _args_error(message: String) -> Dictionary:
	return {"level_id": &"", "seeds": [] as Array[int], "detail": false, "error": message}


static func parse_seeds(raw: String) -> Dictionary:
	var value := raw.strip_edges()
	if value.contains(","):
		return _parse_seed_list(value)
	if value.contains("-"):
		return _parse_seed_range(value)
	if not _is_seed(value):
		return _seed_error("invalid seed: %s" % raw)
	return {"seeds": [value.to_int()] as Array[int], "error": ""}


static func _parse_seed_range(value: String) -> Dictionary:
	var bounds := value.split("-")
	if bounds.size() != 2:
		return _seed_error("invalid seed range: %s" % value)
	var first := bounds[0].strip_edges()
	var last := bounds[1].strip_edges()
	if not _is_seed(first) or not _is_seed(last):
		return _seed_error("invalid seed range: %s" % value)
	var start := first.to_int()
	var finish := last.to_int()
	if finish < start:
		return _seed_error("seed range is descending: %s" % value)
	var seeds: Array[int] = []
	for seed_value in range(start, finish + 1):
		seeds.append(seed_value)
	return {"seeds": seeds, "error": ""}


static func _parse_seed_list(value: String) -> Dictionary:
	var seeds: Array[int] = []
	for part in value.split(","):
		var token := part.strip_edges()
		if not _is_seed(token):
			return _seed_error("invalid seed list: %s" % value)
		seeds.append(token.to_int())
	return {"seeds": seeds, "error": ""}


static func _is_seed(value: String) -> bool:
	return value.is_valid_int() and value.to_int() >= 0


static func _seed_error(message: String) -> Dictionary:
	return {"seeds": [] as Array[int], "error": message}


static func find_level(level_id: StringName) -> LevelDef:
	var library: Script = load("res://src/levels/level_library.gd")
	return library.call("by_id", level_id) as LevelDef


static func summarize(rows: Array) -> Dictionary:
	var wins := 0
	var total_ticks := 0
	var max_ticks := 0
	for row_value in rows:
		var row: Dictionary = row_value
		if not bool(row.get("won", false)):
			continue
		var ticks := int(row.get("ticks", 0))
		wins += 1
		total_ticks += ticks
		max_ticks = maxi(max_ticks, ticks)
	var mean_ticks := float(total_ticks) / float(wins) if wins > 0 else 0.0
	return {
		"runs": rows.size(),
		"wins": wins,
		"win_rate": float(wins) / float(rows.size()) if not rows.is_empty() else 0.0,
		"mean_clear_ticks": mean_ticks,
		"max_clear_ticks": max_ticks,
		"mean_clear_seconds": mean_ticks * DT,
		"max_clear_seconds": float(max_ticks) * DT,
	}


static func format_row(row: Dictionary) -> String:
	var ticks := int(row.get("ticks", 0))
	return "| %d | %s | %d | %s | %d | %d | %d | %d | %d |" % [
		int(row.get("seed", 0)),
		str(bool(row.get("won", false))),
		ticks,
		String.num(float(ticks) * DT, 2),
		int(row.get("lives_lost", 0)),
		int(row.get("damage_taken", 0)),
		int(row.get("shield_lost", 0)),
		int(row.get("bosses_defeated", 0)),
		int(row.get("peak_enemies", 0)),
	]


static func format_summary(summary: Dictionary) -> String:
	return "SUMMARY runs=%d wins=%d win_rate=%s%% mean_clear_s=%s max_clear_s=%s" % [
		int(summary.get("runs", 0)),
		int(summary.get("wins", 0)),
		String.num(float(summary.get("win_rate", 0.0)) * 100.0, 2),
		String.num(float(summary.get("mean_clear_seconds", 0.0)), 2),
		String.num(float(summary.get("max_clear_seconds", 0.0)), 2),
	]


static func play_seed(parent: Node, level: LevelDef, run_seed: int, detailed: bool = false) -> Dictionary:
	var world_script: Script = load("res://src/core/game_world.gd")
	var run_script: Script = load("res://src/core/run_state.gd")
	var autopilot_script: Script = load("res://src/player/autopilot.gd")
	var world := world_script.new() as Node2D
	parent.add_child(world)
	world.set_physics_process(false)
	var run := run_script.new(run_seed) as RefCounted
	var starting_lives := int(run.call("start_lives"))
	var rules: Variant = run.call("rules")
	var autopilot := autopilot_script.new() as RefCounted
	world.call("setup_run", LAYOUT, rules, starting_lives, autopilot)
	var recorder: DetailRecorder = null
	if detailed:
		recorder = DetailRecorder.new(world, run_seed)
	var outcome: Array = [null]
	var defeated: Array[String] = []
	var shield_hits: Array[int] = [0]
	var on_defeat := func(boss_name: String, _at: Vector2) -> void: defeated.append(boss_name)
	var on_shield := func(_at: Vector2) -> void: shield_hits[0] += 1
	var event_bus := parent.get_tree().root.get_node("EventBus")
	event_bus.connect("boss_defeated", on_defeat)
	event_bus.connect("shield_hit", on_shield)
	if recorder != null:
		recorder.connect_events(event_bus)
	world.connect("sector_finished", func(won: bool) -> void: outcome[0] = won)
	world.call("begin_sector", level.stage, rules, run.call("sector_rng"), int(run.get("sector")), level.track)
	if recorder != null:
		recorder.sample_start()
	var peak_enemies := 0
	for tick_index in MAX_TICKS:
		if recorder != null:
			recorder.before_step(DT)
		world.call("step", DT)
		peak_enemies = maxi(peak_enemies, _on_screen_enemy_count(world))
		if recorder != null:
			recorder.sample_due()
		if outcome[0] != null:
			break
	event_bus.disconnect("boss_defeated", on_defeat)
	event_bus.disconnect("shield_hit", on_shield)
	if recorder != null:
		recorder.disconnect_events()
	var stats := world.get("stats") as Dictionary
	var deaths := int(stats.get("deaths", 0))
	var result := {
		"seed": run_seed,
		"won": outcome[0] == true,
		"ticks": int(world.get("tick_count")),
		"lives_lost": maxi(0, starting_lives - int(world.get("lives"))),
		"damage_taken": deaths + shield_hits[0],
		"shield_lost": shield_hits[0],
		"bosses_defeated": defeated.size(),
		"peak_enemies": peak_enemies,
	}
	if recorder != null:
		result["detail"] = recorder.finish()
	world.free()
	return result


static func _on_screen_enemy_count(world: Node2D) -> int:
	var context: Variant = world.get("ctx")
	var enemies: Array = context.get("enemies")
	var count := 0
	for enemy_value in enemies:
		var enemy := enemy_value as Node2D
		if enemy != null and not bool(enemy.get("dead")) and bool(context.call("on_screen", enemy.global_position)):
			count += 1
	return count
