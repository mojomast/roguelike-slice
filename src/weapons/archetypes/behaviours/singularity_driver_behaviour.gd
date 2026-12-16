class_name SingularityDriverBehaviour
extends PendingBehaviour
## Caller reports absolute attained stages. Repeated reports cannot farm energy.

const MAX_ENERGY := 100


func _init(p_def: ArchetypeDef = null) -> void:
	_setup(&"singularity_driver", p_def, 1)


func on_charge_stage(stage: int, _ctx: Dictionary) -> void:
	_meter = maxi(_meter, clampi(stage, 0, 4) * 25)


func on_cancel_charge(_reason: StringName, _ctx: Dictionary) -> void:
	_meter = 0


func on_park(_reason: StringName) -> void:
	_meter = 0


func on_fire(ctx: Dictionary) -> void:
	if _meter == 0:
		return
	var damage := _meter * _meter * 0.01 + floorf(_meter / 50.0) * _bonus("threshold_bonus")
	var aim: Vector2 = ctx.get("aim", Vector2.RIGHT)
	_submit(ctx, &"compression", ctx.get("target_id", 0), damage,
		{"pos": _pair(ctx.position), "aim": _pair(aim.normalized()), "energy": _meter})
	_meter = floori(_meter * _bonus("retain"))
