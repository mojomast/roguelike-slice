class_name PrismaticChoirBehaviour
extends PendingBehaviour
## Deploy with deploy=true. An ordinary energy shot can split at each optic
## along the original ray. Children are never fed through another prism.

const MAX_PRISMS := 3


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"prismatic_choir", p_def, MAX_PRISMS)


func on_tick(_dt: float, ctx: Dictionary) -> void:
	_expire(ctx.tick)


func constructs(ctx: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in _records.size():
		var prism := _records[i]
		var offset := _bonus("drift") * (int(ctx.tick) - int(prism.born))
		rows.append({"id": i + 1, "kind": &"prism", "radius": 16.0,
			"pos": _vec(prism.pos) + _vec(prism.axis) * offset})
	return rows


func on_park(reason: StringName) -> void:
	if reason != &"swap":
		_records.clear()
		_outputs.clear()


func on_fire(ctx: Dictionary) -> void:
	_expire(ctx.tick)
	var pos: Vector2 = ctx.position
	var aim: Vector2 = ctx.get("aim", Vector2.RIGHT)
	aim = aim.normalized()
	if ctx.get("deploy", false):
		_remember({"pos": _pair(pos), "axis": _pair(aim), "born": ctx.tick, "until": ctx.tick + 150})
		return
	if ctx.get("split", false) or not ctx.get("energy", true):
		return
	for row in _records:
		var offset := _bonus("drift") * (int(ctx.tick) - int(row.born))
		var prism := _vec(row.pos) + _vec(row.axis) * offset
		var delta := prism - pos
		if delta.dot(aim) <= 0 or absf(delta.cross(aim)) > 16:
			continue
		var element := &"solar" if _bonus("convert") > 0 else _def.element
		for angle in [-0.28, 0.28]:
			_submit(ctx, &"split_ray", 0, 0.45 * float(ctx.get("damage", 10)),
				{"pos": _pair(prism), "aim": _pair(aim.rotated(angle)), "element": element, "split": true})
