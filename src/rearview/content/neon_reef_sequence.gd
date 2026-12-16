class_name NeonReefSequence
extends RefCounted
## Compile authored offsets into absolute 60 Hz ticks. A blank route keeps
## both tagged alternatives for preview; pass an option id to resolve the fork.
## X and Y are fractions of the flight area's half-width and half-height.

const CONTENT := preload("res://data/rearview/pending/neon_reef_sequence.json")
const TICKS_PER_SECOND := 60


func plan(run_seed: int, route: String = "") -> Dictionary:
	var beats: Array[Dictionary] = []
	var spawns: Array[Dictionary] = []
	var options: Array[Dictionary] = []
	var tick := 0
	for source: Dictionary in CONTENT.data.beats:
		var beat := {"id": source.id, "kind": source.kind, "start_tick": tick,
			"end_tick": tick + int(source.ticks)}
		if source.has("options"):
			options.assign(source.options.duplicate(true))
			beat["options"] = options
		if source.has("windows"):
			var windows: Array[Dictionary] = []
			for window: Dictionary in source.windows:
				var start := tick + int(window.offset)
				windows.append({"action": window.action, "start_tick": start,
					"end_tick": start + int(window.ticks)})
			beat["windows"] = windows
		# One roll per formation preserves its shape and isolates later beats
		# from earlier edits or a different route selection.
		var side := 1
		if source.get("mirror", false):
			var rng := SeededRng.new(SeededRng.derive(run_seed, "neon_reef:" + source.id))
			side = -1 if rng.chance(0.5) else 1
		for item: Dictionary in source.spawns:
			if route != "" and item.get("route", route) != route:
				continue
			var spawn := {"beat_id": source.id, "unit": item.unit,
				"tick": tick + int(item.offset), "x": side * item.x, "y": item.y}
			if item.has("route"):
				spawn["route"] = item.route
			if item.has("impact_offset"):
				spawn["impact_tick"] = tick + int(item.impact_offset)
			spawns.append(spawn)
		beats.append(beat)
		tick = beat.end_tick
	if route != "" and not options.any(func(option: Dictionary) -> bool: return option.id == route):
		return {}
	return {"id": CONTENT.data.id, "duration_ticks": tick, "duration_seconds": float(tick) / TICKS_PER_SECOND,
		"beats": beats, "spawns": spawns, "route_options": options}
