class_name FlashEventBlock
extends VfxBlock
## Flashes a target through the shared hit_flash material's `flash` instance
## uniform. The target keeps its own material, so one shared material serves
## every sprite and flashing never duplicates or swaps it.
##
## The target is opts.target (a CanvasItem) or, for an attached effect, the
## VfxInstance's follow target.

const KNOWN_PARAMS: Array[String] = ["duration", "strength"]

var _duration := 0.08
var _strength := 1.0
var _target: CanvasItem
var _last := -1.0


func _build() -> void:
	_duration = maxf(float(p("duration", 0.08)), 0.01)
	_strength = clampf(float(p("strength", 1.0)), 0.0, 1.0)
	if AccessibilityOptions.live().flash_reduction:
		_strength *= 0.25


func _start() -> void:
	_target = _resolve_target()
	_last = -1.0
	_apply(1.0)


func _tick(_dt: float) -> void:
	_apply(1.0 - elapsed / _duration)


func _stop() -> void:
	_apply(0.0)


func _reset() -> void:
	_apply(0.0)
	_target = null
	_last = -1.0


func _finished() -> bool:
	return elapsed >= _duration


func _resolve_target() -> CanvasItem:
	var t: Variant = opts.get("target", null)
	if t is CanvasItem:
		return t as CanvasItem
	var parent := get_parent()
	if parent is VfxInstance:
		var attached: Variant = parent.get("_target")
		if attached is CanvasItem:
			return attached as CanvasItem
	return null


func _apply(amount: float) -> void:
	if not is_instance_valid(_target):
		return
	var value := clampf(amount * _strength, 0.0, 1.0)
	if is_equal_approx(value, _last):
		return
	_last = value
	if _target is SkinnedSprite:
		(_target as SkinnedSprite).flash(_duration, value)
		return
	_target.set_instance_shader_parameter(&"flash", value)
