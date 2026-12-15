class_name BloodBloomBehaviour
extends PendingBehaviour
## Kill payload supplies position. Gore is presentation only and defaults off.

const MAX_HOSTS := 12
const MAX_STACKS := 5


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"blood_bloom", p_def, MAX_HOSTS)


func _mark(id: int) -> void:
	for row in _records:
		if row.id == id:
			row.stacks = mini(MAX_STACKS, int(row.stacks) + 1)
			return
	_remember({"id": id, "stacks": 1})


func on_hit(event: EffectEvent) -> void:
	if event.archetype_id != archetype_id():
		_mark(event.target_id)


func on_kill(event: EffectEvent) -> void:
	for row in _records:
		if row.id == event.target_id and not row.has("death"):
			row.death = _pair(event.payload.position)
			row.origin = _cause(event)


func on_tick(_dt: float, ctx: Dictionary) -> void:
	var dead: Array[Dictionary] = []
	for row in _records.duplicate():
		if row.has("death"):
			dead.append(row)
			_records.erase(row)
	for row in dead:
		var style := "blood" if bool(ctx.get("gore_enabled", false)) else "petals"
		if _bonus("heal") > 0:
			_submit(ctx, &"nectar", row.origin.source_id, 0, {"heal": _bonus("heal")}, row.origin)
		for target in _near(ctx, _vec(row.death), 90 + _bonus("radius_bonus")):
			if target.id == row.id:
				continue
			if _submit(ctx, &"bloom", target.id, 4.0 * row.stacks, {"style": style, "marks": 1}, row.origin):
				_mark(target.id)
