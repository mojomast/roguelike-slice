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
## Direction the cursor is travelling; only the bounce rule flips it.
var cursor_dir := 1
var capsules_collected := 0
var buys := 0


func _init(p_layout: PowerBarDef, p_rules: RuleSet = null) -> void:
	layout = p_layout
	rules = p_rules if p_rules else RuleSet.new()
	for s in layout.slots:
		levels[s.id] = 0
	_apply_start_cursor()


func level(id: StringName) -> int:
	return int(levels.get(id, 0))


func max_level(id: StringName) -> int:
	var s := layout.get_slot(id)
	if s == null:
		return 0
	var cap := s.max_level
	if s.max_rule != "":
		cap = rules.i(s.max_rule)
	cap += rules.i("slot_cap_bonus")
	if id == &"speed":
		cap += rules.i("speed_bonus")
	return cap


func is_maxed(id: StringName) -> bool:
	return level(id) >= max_level(id)


func highlighted() -> StringName:
	return layout.slots[cursor].id if cursor >= 0 and cursor < layout.slots.size() else &""


## Advances the cursor. Returns the points banked by the overflow rule, or 0.
func collect(step: int = 1) -> int:
	capsules_collected += 1
	var n := layout.slots.size()
	if n == 0:
		return 0
	var overflow := rules.i("capsule_overflow_score")
	if overflow > 0 and (cursor == n - 1 or _all_maxed()):
		return overflow
	var advance := maxi(1, step)
	var double_every := rules.i("capsule_double_every")
	if double_every > 0 and capsules_collected % double_every == 0:
		advance *= 2
	for _i in advance:
		_step_cursor(n)
	return 0


## One cube of cursor travel: wrap, bounce, clamp, and optionally skip maxed
## slots. Landing on a maxed slot keeps stepping until a useful one is found.
func _step_cursor(n: int) -> void:
	var bounce := rules.b("cursor_wraps_back") and layout.wrap
	var skip := rules.b("cursor_skips_maxed")
	for _guard in n + 1:
		var next: int
		if cursor < 0:
			next = 0
			cursor_dir = 1
		elif bounce:
			next = cursor + cursor_dir
			if next >= n:
				cursor_dir = -1
				next = n - 2 if n > 1 else 0
			elif next < 0:
				cursor_dir = 1
				next = 1 if n > 1 else 0
		elif layout.wrap:
			next = posmod(cursor + cursor_dir, n)
		else:
			next = mini(cursor + cursor_dir, n - 1)
		cursor = next
		if not skip or not is_maxed(layout.slots[cursor].id):
			return


func _all_maxed() -> bool:
	for s in layout.slots:
		if not is_maxed(s.id):
			return false
	return true


## Buys the highlighted slot. Returns its id, or &"" if nothing happened.
func activate() -> StringName:
	var id := highlighted()
	if id == &"" or is_maxed(id):
		return &""
	var slot := layout.get_slot(id)
	_clear_exclusive(slot)
	levels[id] = level(id) + 1
	if rules.b("slot_merge"):
		_merge_next(slot)
	buys += 1
	_settle_cursor_after_buy()
	return id


func _clear_exclusive(slot: PowerSlotDef) -> void:
	if slot.exclusive_group == &"":
		return
	for other in layout.slots:
		if other != slot and other.exclusive_group == slot.exclusive_group:
			levels[other.id] = 0


## slot_merge: the next slot shares the buy unless it is maxed or belongs to
## the same exclusive group (those slots already replace each other).
func _merge_next(slot: PowerSlotDef) -> void:
	var idx := layout.index_of(slot.id)
	if idx < 0 or idx + 1 >= layout.slots.size():
		return
	var next := layout.slots[idx + 1]
	if next.exclusive_group != &"" and next.exclusive_group == slot.exclusive_group:
		return
	if is_maxed(next.id):
		return
	_clear_exclusive(next)
	levels[next.id] = level(next.id) + 1


func _settle_cursor_after_buy() -> void:
	if rules.b("cursor_keep"):
		return
	var every := rules.i("buy_keeps_cursor_every")
	if every > 0 and buys % every == 0:
		return
	if rules.b("cursor_back_on_buy"):
		cursor = maxi(cursor - 1, 0)
		return
	cursor = -1


## Gradius death penalty: everything back to zero unless a rule says
## otherwise. death_keeps_levels keeps the earliest owned levels up to a
## budget, and start_cursor applies a head start after the wipe.
func lose_power() -> void:
	if rules.b("keep_power_on_death"):
		return
	var keep := rules.i("death_keeps_levels")
	if keep <= 0:
		for id in levels:
			levels[id] = 0
	else:
		var remaining := keep
		for s in layout.slots:
			var kept := mini(level(s.id), mini(remaining, max_level(s.id)))
			levels[s.id] = kept
			remaining -= kept
	_apply_start_cursor()


func _apply_start_cursor() -> void:
	var start := rules.i("start_cursor")
	if start > 0 and not layout.slots.is_empty():
		cursor = clampi(start - 1, 0, layout.slots.size() - 1)
		cursor_dir = 1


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
