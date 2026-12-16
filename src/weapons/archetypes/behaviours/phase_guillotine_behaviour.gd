class_name PhaseGuillotineBehaviour
extends PendingBehaviour
## Sample the player's actual movement segment; telegraph for twelve ticks.

const MAX_PLANES := 10


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"phase_guillotine", p_def, MAX_PLANES)


func constructs(_ctx: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in _records.size():
		var plane := _records[i]
		rows.append({"id": i + 1, "kind": &"plane_telegraph", "pos": _vec(plane.a),
			"end": _vec(plane.b), "width": plane.width})
	return rows


func on_park(reason: StringName) -> void:
	if reason != &"swap":
		_records.clear()
		_outputs.clear()


func on_tick(_dt: float, ctx: Dictionary) -> void:
	for row in _records.duplicate():
		if ctx.tick < row.due:
			continue
		_records.erase(row)
		_submit(ctx, &"plane", 0, 12, {"start": row.a, "end": row.b, "width": row.width}, row)
		if not row.returning and _bonus("return_delay") > 0:
			_remember({"a": row.b, "b": row.a, "width": row.width, "returning": true,
				"source_id": row.source_id, "due": ctx.tick + int(_bonus("return_delay"))})
	var pos: Vector2 = ctx.position
	var prev: Vector2 = ctx.get("previous_position", pos)
	if pos != prev and ctx.tick >= _next_tick:
		var width := _bonus("dash_width", 12) if ctx.get("dashing", false) else 12.0
		_remember({"a": _pair(prev), "b": _pair(pos), "width": width, "returning": false,
			"source_id": ctx.source_id, "due": ctx.tick + 12})
		_next_tick = ctx.tick + 3
