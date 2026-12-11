class_name PowerBar
extends RefCounted
## Pure Gradius power-meter rules. Capsules move the cursor right
## (rules.cursor_step slots each, wrapping); activate() buys the highlighted
## slot unless it is maxed. Exclusive slots replace each other. Drafted
## upgrades bend this through the RuleSet, never through special cases.

var layout: PowerBarDef
var rules: RuleSet
var levels: Dictionary = {}
## -1 = nothing highlighted.
var cursor := -1
var capsules_collected := 0


func _init(p_layout: PowerBarDef, p_rules: RuleSet = null) -> void:
	layout = p_layout
	rules = p_rules if p_rules else RuleSet.new()
	for s in layout.slots:
		levels[s.id] = 0


func level(id: StringName) -> int:
	return int(levels.get(id, 0))


func max_level(id: StringName) -> int:
	var s := layout.get_slot(id)
	if s == null:
		return 0
	var cap := s.max_level
	if s.max_rule != "":
		cap = rules.i(s.max_rule)
	if id == &"speed":
		cap += rules.i("speed_bonus")
	return cap


func is_maxed(id: StringName) -> bool:
	return level(id) >= max_level(id)


func highlighted() -> StringName:
	return layout.slots[cursor].id if cursor >= 0 and cursor < layout.slots.size() else &""


func collect(step: int = 1) -> void:
	capsules_collected += 1
	var n := layout.slots.size()
	if n == 0:
		return
	var next := cursor + maxi(1, step)
	if layout.wrap:
		cursor = posmod(next, n)
	else:
		cursor = mini(next, n - 1)


## Buys the highlighted slot. Returns its id, or &"" if nothing happened.
func activate() -> StringName:
	var id := highlighted()
	if id == &"" or is_maxed(id):
		return &""
	var slot := layout.get_slot(id)
	if slot.exclusive_group != &"":
		for other in layout.slots:
			if other != slot and other.exclusive_group == slot.exclusive_group:
				levels[other.id] = 0
	levels[id] = level(id) + 1
	if not rules.b("cursor_keep"):
		cursor = -1
	return id


## Gradius death penalty: everything back to zero unless a rule says
## otherwise. An unspent highlighted capsule survives as a head start.
func lose_power() -> void:
	if rules.b("keep_power_on_death"):
		return
	for id in levels:
		levels[id] = 0


## The weapon id granted by the active slot in `group`, falling back to the
## base shot. Weapon ids come from rules so upgrades can rewire slots.
func weapon_for_group(group: StringName, fallback_rule: String) -> StringName:
	for s in layout.slots:
		if s.exclusive_group == group and level(s.id) > 0 and s.weapon_rule != "":
			return StringName(rules.s(s.weapon_rule))
	return StringName(rules.s(fallback_rule))


func total_levels() -> int:
	var t := 0
	for id in levels:
		t += int(levels[id])
	return t
