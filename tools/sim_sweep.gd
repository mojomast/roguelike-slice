extends SceneTree
## Headless multi-level sweep: runs the Autopilot on each requested level and
## seed, then prints Markdown rows and a per-level summary. Read-only; writes
## no files. Argument parsing and formatting live in tools/sim_sweep_lib.gd.
##
## usage: godot --headless --path . -s tools/sim_sweep.gd -- --levels=1,2,3 --seeds=4

const SimSweepLib = preload("res://tools/sim_sweep_lib.gd")
const LAYOUT: PowerBarDef = preload("res://data/power_bar/classic.tres")
const DT := 1.0 / 60.0
## The Autopilot loop matches tests/sim/test_level3_autopilot.gd; the 240 s cap
## also covers the slower later levels without letting a stuck run hang.
const MAX_TICKS := 60 * 240
const USAGE := "usage: godot --headless --path . -s tools/sim_sweep.gd -- --levels=1,2,3 --seeds=4"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var parsed: Dictionary = SimSweepLib.parse_args(OS.get_cmdline_user_args())
	var error := String(parsed.get("error", ""))
	if not error.is_empty():
		printerr(error)
		printerr(USAGE)
		quit(2)
		return
	var levels: Array = parsed.get("levels", [])
	var seed_count := int(parsed.get("seeds", 0))
	var rows: Array = []
	for level_value in levels:
		var level_number := int(level_value)
		var level := find_level(level_number)
		if level == null:
			printerr("unknown level: %d" % level_number)
			quit(2)
			return
		for seed_value in range(seed_count):
			rows.append(play_seed(root, level, level_number, seed_value))
	print(SimSweepLib.format_rows(rows))
	quit()


static func find_level(level_number: int) -> LevelDef:
	var library: Script = load("res://src/levels/level_library.gd")
	return library.call("by_id", StringName("level_%d" % level_number)) as LevelDef


static func play_seed(parent: Node, level: LevelDef, level_number: int, run_seed: int) -> Dictionary:
	var world_script: Script = load("res://src/core/game_world.gd")
	var run_script: Script = load("res://src/core/run_state.gd")
	var autopilot_script: Script = load("res://src/player/autopilot.gd")
	var world := world_script.new() as Node2D
	parent.add_child(world)
	world.set_physics_process(false)
	var run := run_script.new(run_seed) as RefCounted
	var rules: Variant = run.call("rules")
	var autopilot := autopilot_script.new() as RefCounted
	world.call("setup_run", LAYOUT, rules, int(run.call("start_lives")), autopilot)
	var outcome: Array = [null]
	world.connect("sector_finished", func(won: bool) -> void: outcome[0] = won)
	world.call("begin_sector", level.stage, rules, run.call("sector_rng"), int(run.get("sector")), level.track)
	for tick_index in MAX_TICKS:
		world.call("step", DT)
		if outcome[0] != null:
			break
	var stats: Dictionary = world.get("stats") as Dictionary
	var result := {
		"level": level_number,
		"seed": run_seed,
		"won": outcome[0] == true,
		"ticks": int(world.get("tick_count")),
		"kills": int(stats.get("kills", 0)),
		"lives_left": int(world.get("lives")),
	}
	world.free()
	return result
