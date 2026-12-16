class_name SingularityDriverBehaviour
extends PendingBehaviour
## Caller reports absolute attained stages. Repeated reports cannot farm energy.

const MAX_ENERGY := 100
var _retained := 0


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"singularity_driver", p_def, 1)


func on_charge_stage(stage: int, _ctx: Dictionary) -> void:
	_meter = maxi(_meter, clampi(stage, 0, 4) * 25)


func on_cancel_charge(_reason: StringName, _ctx: Dictionary) -> void:
	_meter = _retained


func on_park(reason: StringName) -> void:
	super.on_park(reason)
	_meter = _retained


func on_swap(incoming: bool) -> void:
	super.on_swap(incoming)
	if not incoming:
		_retained = 0


func snapshot() -> Dictionary:
	var state := super.snapshot()
	state["retained"] = _retained
	return state


func restore(data: Dictionary) -> void:
	super.restore(data)
	_retained = clampi(int(data.get("retained", 0)), 0, floori(MAX_ENERGY * _bonus("retain")))


func on_resume(budget: EffectBudget) -> void:
	super.on_resume(budget)
	_meter = _retained


func on_fire(ctx: Dictionary) -> void:
	if _meter == 0:
		return
	var damage := _meter * _meter * 0.01 + floorf(_meter / 50.0) * _bonus("threshold_bonus")
	var aim: Vector2 = ctx.get("aim", Vector2.RIGHT)
	_submit(ctx, &"compression", ctx.get("target_id", 0), damage,
		{"pos": _pair(ctx.position), "aim": _pair(aim.normalized()), "energy": _meter})
	_retained = floori(_meter * _bonus("retain"))
	_meter = _retained
