extends SceneTree

const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const DT := 1.0 / 60.0
const MAX_TICKS := 60 * 240
const USAGE := "usage: godot --headless --path . -s tools/balance_report.gd -- --level=<id|number> --seeds=<a-b|a,b,c>"
const TABLE_HEADER := "| Seed | Won | Ticks | Clear (s) | Lives lost | Damage taken | Shield lost | Bosses defeated | Peak enemies |"
const TABLE_DIVIDER := "|---:|---|---:|---:|---:|---:|---:|---:|---:|"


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
	var rows: Array[Dictionary] = []
	var seeds: Array = parsed.get("seeds", [])
	for seed_value in seeds:
		var row := play_seed(root, level, int(seed_value))
		rows.append(row)
		print(format_row(row))
	print(format_summary(summarize(rows)))
	quit()


static func normalize_level_id(raw: String) -> StringName:
	var value := raw.strip_edges()
	if value.is_valid_int():
		return StringName("level_%d" % value.to_int())
	return StringName(value)


static func parse_args(args: PackedStringArray) -> Dictionary:
	var level_raw := ""
	var seeds_raw := ""
	for arg in args:
		if arg.begins_with("--level="):
			level_raw = arg.trim_prefix("--level=")
		elif arg.begins_with("--seeds="):
			seeds_raw = arg.trim_prefix("--seeds=")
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
		"error": "",
	}


static func _args_error(message: String) -> Dictionary:
	return {"level_id": &"", "seeds": [] as Array[int], "error": message}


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


static func play_seed(parent: Node, level: LevelDef, run_seed: int) -> Dictionary:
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
	var outcome: Array = [null]
	var defeated: Array[String] = []
	var shield_hits: Array[int] = [0]
	var on_defeat := func(boss_name: String, _at: Vector2) -> void: defeated.append(boss_name)
	var on_shield := func(_at: Vector2) -> void: shield_hits[0] += 1
	var event_bus := parent.get_tree().root.get_node("EventBus")
	event_bus.connect("boss_defeated", on_defeat)
	event_bus.connect("shield_hit", on_shield)
	world.connect("sector_finished", func(won: bool) -> void: outcome[0] = won)
	world.call("begin_sector", level.stage, rules, run.call("sector_rng"), int(run.get("sector")), level.track)
	var peak_enemies := 0
	for tick_index in MAX_TICKS:
		world.call("step", DT)
		peak_enemies = maxi(peak_enemies, _on_screen_enemy_count(world))
		if outcome[0] != null:
			break
	event_bus.disconnect("boss_defeated", on_defeat)
	event_bus.disconnect("shield_hit", on_shield)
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
