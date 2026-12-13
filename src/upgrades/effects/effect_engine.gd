class_name EffectEngine
extends RefCounted

var warnings: PackedStringArray = PackedStringArray()
var _definitions: Array[ConditionalEffect] = []
var _stacks: Array[Dictionary] = []
var _timer_elapsed: Dictionary = {}


func add_effect(def: ConditionalEffect) -> bool:
	if def == null:
		_warn("ConditionalEffect cannot be null")
		return false
	var unknown: PackedStringArray = def.unknown_rule_keys()
	if not unknown.is_empty():
		for key: String in unknown:
			_warn("ConditionalEffect %s uses unknown rule key '%s'" % [def.id, key])
		return false
	_definitions.append(def)
	if def.trigger == ConditionalEffect.Trigger.EVERY_N_SECONDS:
		_timer_elapsed[def] = 0.0
	return true


func notify(trigger: ConditionalEffect.Trigger, ctx: Dictionary = {}) -> int:
	var activated: int = 0
	for def: ConditionalEffect in _definitions:
		if def.trigger != trigger or not def.conditions_met(ctx):
			continue
		if _activate(def):
			activated += 1
	return activated


func tick(dt: float) -> void:
	if dt <= 0.0:
		return
	var index: int = _stacks.size() - 1
	while index >= 0:
		var time_left: float = float(_stacks[index]["time_left"]) - dt
		if time_left <= 0.0:
			_stacks.remove_at(index)
		else:
			_stacks[index]["time_left"] = time_left
		index -= 1
	for def: ConditionalEffect in _definitions:
		if def.trigger != ConditionalEffect.Trigger.EVERY_N_SECONDS:
			continue
		var interval: float = def.timer_interval()
		if interval <= 0.0:
			continue
		var elapsed: float = float(_timer_elapsed.get(def, 0.0)) + dt
		while elapsed >= interval:
			elapsed -= interval
			_activate(def)
		_timer_elapsed[def] = elapsed


func active() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for stack: Dictionary in _stacks:
		var def: ConditionalEffect = stack["def"] as ConditionalEffect
		for i in int(stack["count"]):
			result.append({
				"id": def.id,
				"def": def,
				"time_left": float(stack["time_left"]),
			})
	return result


func apply_to_rules(rules: Dictionary) -> Dictionary:
	var result: Dictionary = rules.duplicate(true)
	for key: Variant in rules:
		if not RuleSet.DEFAULTS.has(key):
			_warn("Unknown input rule key '%s' was left unchanged" % key)
	for stack: Dictionary in _stacks:
		var def: ConditionalEffect = stack["def"] as ConditionalEffect
		for i in int(stack["count"]):
			for key: Variant in def.rule_deltas:
				if not RuleSet.DEFAULTS.has(key):
					_warn("ConditionalEffect %s ignored unknown rule key '%s'" % [def.id, key])
					continue
				var current: Variant = result.get(key, RuleSet.DEFAULTS[key])
				result[key] = _combine(key, current, def.rule_deltas[key])
	return result


func clear_warnings() -> void:
	warnings.clear()


func _activate(def: ConditionalEffect) -> bool:
	var duration: float = maxf(0.0, def.duration_s)
	if duration <= 0.0:
		return false
	var stack_limit: int = maxi(1, def.max_stacks)
	if def.stack_mode != ConditionalEffect.StackMode.INDEPENDENT:
		for stack: Dictionary in _stacks:
			if stack["def"] != def:
				continue
			if def.stack_mode == ConditionalEffect.StackMode.ADD:
				stack["count"] = mini(int(stack["count"]) + 1, stack_limit)
			stack["time_left"] = duration
			return true
	elif _stack_count(def) >= stack_limit:
		return false
	_stacks.append({"def": def, "count": 1, "time_left": duration})
	return true


func _stack_count(def: ConditionalEffect) -> int:
	var count: int = 0
	for stack: Dictionary in _stacks:
		if stack["def"] == def:
			count += int(stack["count"])
	return count


func _combine(key: Variant, current: Variant, delta: Variant) -> Variant:
	var default_value: Variant = RuleSet.DEFAULTS[key]
	match typeof(default_value):
		TYPE_BOOL:
			return bool(current) or bool(delta)
		TYPE_STRING:
			return String(delta)
		TYPE_FLOAT:
			if String(key) in RuleSet.MULTIPLY_KEYS:
				return float(current) * float(delta)
			return float(current) + float(delta)
		_:
			return int(current) + int(delta)


func _warn(message: String) -> void:
	if not warnings.has(message):
		warnings.append(message)
	push_warning(message)
