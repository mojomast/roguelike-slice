class_name RuleSet
extends RefCounted
## The compiled rules of Snake for one round: classic defaults plus every
## active modifier stacked on top. The simulation only reads rules from here.

const DEFAULTS := {
	# Movement and board
	"wrap_edges": false, # leaving the board re-enters on the far side
	"speed_scale": 1.0, # multiplies ticks per second
	"grow_per_food": 1, # segments gained per food
	# Survival
	"self_bite_cuts": false, # biting your body cuts the tail off instead of dying
	"ghost_charges": 0, # fatal crashes survived per round (crashing shatters walls)
	"venom_tail": false, # enemies that touch your body die
	# Food
	"food_count": 1, # food items on the board at once
	"golden_every": 0, # every Nth food is golden (0 = never)
	"golden_mult": 3, # golden food multiplies mult by this
	"magnet_radius": 0, # food within this many cells drifts toward the head
	"explode_radius": 0, # eating blasts walls and enemies within this radius
	# Scoring: points = chips * mult
	"base_chips": 10,
	"chips_per_food": 0,
	"chips_per_segment": 0,
	"base_mult": 1,
	"mult_per_food": 0,
	"combo_window": 1.6, # seconds between foods to keep a combo going
	# Round
	"bonus_time": 0.0, # extra seconds per round
	"tail_cut_chips": 4, # chips per segment cut off by self_bite_cuts
	"kill_points": 40, # points per enemy killed
}

const MULTIPLY_KEYS := ["speed_scale"]

var values: Dictionary = DEFAULTS.duplicate()


static func from_modifiers(mods: Array) -> RuleSet:
	var rules := RuleSet.new()
	for m in mods:
		rules.apply(m)
	return rules


func apply(mod: ModifierDef) -> void:
	for key in mod.effects:
		if not DEFAULTS.has(key):
			push_error("Modifier %s uses unknown rule key '%s'" % [mod.id, key])
			continue
		var current: Variant = values[key]
		var delta: Variant = mod.effects[key]
		if typeof(current) == TYPE_BOOL:
			values[key] = current or bool(delta)
		elif key in MULTIPLY_KEYS:
			values[key] = float(current) * float(delta)
		elif typeof(current) == TYPE_FLOAT:
			values[key] = float(current) + float(delta)
		else:
			values[key] = int(current) + int(delta)


func b(key: String) -> bool:
	return bool(values[key])


func i(key: String) -> int:
	return int(values[key])


func f(key: String) -> float:
	return float(values[key])
