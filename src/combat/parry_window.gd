class_name ParryWindow
extends RefCounted
## Timed bullet parry rules, standalone and time-driven. Callers own the clock
## and pass absolute seconds into press() / try_parry(); this class never reads
## Time or an RNG, so behaviour is deterministic under a fixed step.
##
## A press arms the parry for WINDOW_S. A bullet resolved inside that window is
## parried (cancelled, and reflected when its ProjectileClass allows it). If no
## bullet arrives before the window closes, the press is a whiff and presses
## stay locked for WHIFF_COOLDOWN_S.

const WINDOW_S := 0.25
const PERFECT_S := 0.08
const WHIFF_COOLDOWN_S := 0.5

const REFLECTABLE: Array[String] = ["laser", "energy", "plasma"]

const NEAR_ZERO_S := 0.000001

var _armed: bool = false
var _press_s: float = 0.0
var _cooldown_until_s: float = 0.0
var _parries: int = 0
var _perfects: int = 0
var _whiffs: int = 0


## Arms the parry at `now_s`. Returns false when a press is already pending or
## presses are still on whiff cooldown.
func press(now_s: float) -> bool:
	_expire_if_due(now_s)
	if _armed or now_s < _cooldown_until_s:
		return false
	_armed = true
	_press_s = now_s
	return true


## Resolves `bullet_kind` against the pending press.
## ok: a press was pending and the bullet landed inside WINDOW_S.
## reflected: when interaction names a reflectable ProjectileClass.Kind, else
## for legacy kinds listed in REFLECTABLE (interaction < 0); other kinds are
## only cancelled.
## perfect: landed inside PERFECT_S of the press.
## A resolve after the window is a whiff and arms the cooldown.
func try_parry(now_s: float, bullet_kind: String, interaction: int = -1) -> Dictionary:
	_expire_if_due(now_s)
	if not _armed:
		return _result(false, false, false)
	var elapsed := now_s - _press_s
	if elapsed < -NEAR_ZERO_S or elapsed > WINDOW_S:
		_register_whiff(now_s)
		return _result(false, false, false)
	_armed = false
	var perfect := elapsed <= PERFECT_S
	var kind := bullet_kind.to_lower().strip_edges()
	var reflected := ProjectileClass.can_reflect(interaction) if interaction >= 0 else REFLECTABLE.has(kind)
	_parries += 1
	if perfect:
		_perfects += 1
	return _result(true, reflected, perfect)


## True when a fresh press would arm the parry at `now_s`. A pending press that
## has run out its window is first booked as a whiff, which starts the cooldown.
func can_press(now_s: float) -> bool:
	_expire_if_due(now_s)
	return not _armed and now_s >= _cooldown_until_s


func stats() -> Dictionary:
	return {"parries": _parries, "perfects": _perfects, "whiffs": _whiffs}


func _expire_if_due(now_s: float) -> void:
	if _armed and now_s - _press_s > WINDOW_S:
		_register_whiff(now_s)


func _register_whiff(now_s: float) -> void:
	_armed = false
	_whiffs += 1
	_cooldown_until_s = now_s + WHIFF_COOLDOWN_S


func _result(ok: bool, reflected: bool, perfect: bool) -> Dictionary:
	return {"ok": ok, "reflected": reflected, "perfect": perfect}
