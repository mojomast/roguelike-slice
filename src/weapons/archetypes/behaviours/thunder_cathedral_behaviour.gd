class_name ThunderCathedralBehaviour
extends PendingBehaviour
## A hit establishes a conductor. Resolve the pending pulse against current
## target positions on the next tick, not stale coordinates from the hit.

const MAX_LINKS := 8


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"thunder_cathedral", p_def, MAX_LINKS)


func on_hit(event: EffectEvent) -> void:
	if event.damage_kind != &"electric" or event.archetype_id == archetype_id():
		return
	for row in _records:
		if row.id == event.target_id:
			_records.erase(row)
			break
	_remember({"id": event.target_id, "until": event.tick + 90 + int(_bonus("extra_ticks")),
		"pulse": event.damage, "origin": _cause(event)})


func on_reflect(event: EffectEvent) -> void:
	_expire(event.tick)
	if _bonus("reflect_damage") > 0:
		for row in _records:
			row.flash = _cause(event)


func on_tick(_dt: float, ctx: Dictionary) -> void:
	_expire(ctx.tick)
	var live := {}
	for target in _near(ctx, Vector2.ZERO, INF):
		live[int(target.id)] = target.pos
	for row in _records:
		var id := int(row.id)
		if not live.has(id):
			continue
		if row.has("flash"):
			_submit(ctx, &"reprise", id, _bonus("reflect_damage"), {}, row.flash)
			row.erase("flash")
		if row.pulse <= 0:
			continue
		var peers: Array[int] = []
		var pos: Vector2 = live[id]
		for other in _records:
			var peer := int(other.id)
			if peer != id and live.has(peer) and pos.distance_to(live[peer]) <= 144:
				peers.append(peer)
		for peer in peers:
			_submit(ctx, &"arc", peer, row.pulse * (0.4 + 0.1 * peers.size()), {"from": id}, row.origin)
		row.pulse = 0.0
