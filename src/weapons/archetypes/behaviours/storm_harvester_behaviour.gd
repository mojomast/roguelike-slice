class_name StormHarvesterBehaviour
extends PendingBehaviour
## Incoming IDs stay unique during a projectile's lifetime. Distances use
## edge-to-edge clearance; direct collisions never count as grazes.

const MAX_GRAZES := 12
const THRESHOLD := 3


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"storm_harvester", p_def, MAX_GRAZES)


func on_tick(_dt: float, ctx: Dictionary) -> void:
	_expire(ctx.tick)
	var pos: Vector2 = ctx.position
	var incoming: Array = ctx.get("grazes", ctx.get("incoming", []))
	for i in mini(incoming.size(), MAX_INPUTS):
		var shot: Dictionary = incoming[i]
		if not shot.get("hostile", true) or _records.size() >= MAX_GRAZES:
			continue
		var gap := float(shot.get("gap", pos.distance_to(shot.pos)
			- float(ctx.get("player_radius", 6)) - float(shot.get("radius", 2))))
		if gap <= 0 or gap > 16 or _records.any(func(row: Dictionary) -> bool: return row.id == shot.id):
			continue
		_remember({"id": shot.id, "until": ctx.tick + 120})
		_meter = mini(THRESHOLD, _meter + 1 + (int(_bonus("perfect_bonus")) if gap <= 3 else 0))
	if _meter < THRESHOLD:
		return
	var foes := _near(ctx, pos, 480)
	if not foes.is_empty():
		_submit(ctx, &"lightning", foes[0].id, 24, {"pos": _pair(pos)})
		if _bonus("shock_radius") > 0:
			_submit(ctx, &"shockwave", 0, 8, {"pos": _pair(pos), "radius": _bonus("shock_radius")})
		_meter = 0
