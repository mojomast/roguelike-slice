class_name VoidAnchorsBehaviour
extends PendingBehaviour
## Pulses apply once per target, even at the shared endpoints of two links.

const MAX_ANCHORS := 3


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"void_anchors", p_def, MAX_ANCHORS)


func constructs(_ctx: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in _records.size():
		var row := {"id": i + 1, "kind": &"anchor", "pos": _vec(_records[i].pos), "radius": 14.0}
		if i + 1 < _records.size() or (_records.size() == 3 and _bonus("close_loop") > 0):
			row["end"] = _vec(_records[(i + 1) % _records.size()].pos)
		rows.append(row)
	return rows


func on_fire(ctx: Dictionary) -> void:
	_expire(ctx.tick)
	var network: bool = ctx.get("network", false)
	if ctx.get("collapse", false) or (network and int(ctx.charge_stage) >= 2 and _bonus("collapse_radius") > 0):
		if _bonus("collapse_radius") > 0:
			for row in _records:
				_submit(ctx, &"collapse", 0, 18, {"pos": row.pos, "radius": _bonus("collapse_radius")}, row)
			_records.clear()
		return
	_remember({"pos": _pair(ctx.position), "source_id": ctx.source_id, "until": ctx.tick + 180})


func on_tick(_dt: float, ctx: Dictionary) -> void:
	_expire(ctx.tick)
	if _records.size() < 2 or ctx.tick < _next_tick:
		return
	_next_tick = ctx.tick + 15
	var edges := _records.size() - 1
	if edges == 2 and _bonus("close_loop") > 0:
		edges += 1
	for target in _near(ctx, Vector2.ZERO, INF):
		for i in edges:
			var a := _vec(_records[i].pos)
			var b := _vec(_records[(i + 1) % _records.size()].pos)
			if a == b:
				continue
			var nearest := Geometry2D.get_closest_point_to_segment(target.pos, a, b)
			if nearest.distance_to(target.pos) <= 14:
				_submit(ctx, &"void_field", target.id, 9, {"a": _pair(a), "b": _pair(b)}, _records[i])
				break
