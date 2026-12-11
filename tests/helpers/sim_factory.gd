extends RefCounted
## Builders for hand-made arenas so tests do not depend on generator output.


static func empty_layout(size: Vector2i = Vector2i(12, 8), spawn: Vector2i = Vector2i(4, 4)) -> ArenaLayout:
	var layout := ArenaLayout.new()
	layout.size = size
	layout.snake_spawn = spawn
	layout.snake_dir = Vector2i.RIGHT
	return layout


static func rules_with(effects: Dictionary) -> RuleSet:
	var def := ModifierDef.new()
	def.id = &"test"
	def.effects = effects
	return RuleSet.from_modifiers([def])


static func make_sim(layout: ArenaLayout, effects: Dictionary = {}, sim_seed: int = 1) -> RoundSim:
	return RoundSim.new(layout, rules_with(effects), sim_seed, 0, 8.0)


## Removes all food and places one at `cell`.
static func place_food(sim: RoundSim, cell: Vector2i, golden: bool = false) -> void:
	sim.foods.clear()
	sim.foods.append({"cell": cell, "golden": golden})


static func event_types(events: Array) -> Array:
	var out := []
	for e in events:
		out.append(e.type)
	return out


static func find_event(events: Array, type: String) -> Dictionary:
	for e in events:
		if e.type == type:
			return e
	return {}
