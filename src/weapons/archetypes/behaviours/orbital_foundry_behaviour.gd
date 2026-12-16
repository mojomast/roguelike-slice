class_name OrbitalFoundryBehaviour
extends PendingBehaviour
## Constructs are local orbit slots. Actions are instantaneous; they create
## no external secondary entities. Incoming rows carry id and pos.

const MAX_CONSTRUCTS := 4


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"orbital_foundry", p_def, MAX_CONSTRUCTS)


func on_park(_reason: StringName) -> void:
	# Local orbit slots follow the player across perspectives.
	clear_outputs()


func on_hit(event: EffectEvent) -> void:
	if event.damage <= 0 or event.archetype_id == archetype_id():
		return
	_meter += 1
	if _meter == 3:
		_meter = 0
		_remember({"source_id": event.source_id, "until": event.tick + 300})


func positions(tick: int, center: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for i in _records.size():
		if _bonus("forward") > 0:
			result.append(center + Vector2(_bonus("forward"), (i - (_records.size() - 1) * 0.5) * 32))
		else:
			result.append(center + Vector2.from_angle(tick * 0.06 + i * TAU / _records.size()) * 56)
	return result


func constructs(ctx: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var points := positions(int(ctx.tick), ctx.position)
	for i in points.size():
		rows.append({"id": i + 1, "kind": &"orbital_construct", "pos": points[i],
			"radius": maxf(8.0, _bonus("guard_radius"))})
	return rows


func on_tick(_dt: float, ctx: Dictionary) -> void:
	_expire(ctx.tick)
	if _records.is_empty() or ctx.tick < _next_tick:
		return
	_next_tick = ctx.tick + 15
	var points := positions(ctx.tick, ctx.position)
	var blocked := {}
	for i in points.size():
		var pos := points[i]
		var guarding := false
		if _bonus("guard_radius") > 0:
			var incoming: Array = ctx.get("projectiles", ctx.get("incoming", []))
			for j in mini(incoming.size(), MAX_INPUTS):
				var shot: Dictionary = incoming[j]
				if not blocked.has(shot.id) and pos.distance_to(shot.pos) <= _bonus("guard_radius"):
					guarding = _submit(ctx, &"intercept", shot.id, 0, {"pos": _pair(pos)}, _records[i])
					blocked[shot.id] = true
					break
		if not guarding:
			var foes := _near(ctx, pos, 128)
			if not foes.is_empty():
				_submit(ctx, &"orbit_strike", foes[0].id, 6, {"pos": _pair(pos)}, _records[i])
