class_name BombRules
extends RefCounted
## BOMB-1: screen-clear bomb rules as pure logic. Owns the bomb stock, the
## active window and the lethal-hit auto-bomb save. It never touches bullets,
## enemies, health or the clock: callers pass the current time, then apply the
## returned clear radius, invulnerability deadline and damage themselves.

## Seconds a bomb stays active. A second bomb cannot be fired until it ends,
## which also stops one input from draining the whole stock.
const ACTIVE_S := 0.6

## Clear radius that covers the whole 1280x720 playfield from any player
## position, so a screen-clear bomb reaches every bullet and enemy on screen.
const CLEAR_RADIUS := 4096.0

## Invulnerability window granted after a bomb detonates.
const IFRAMES_S := 1.5

## Damage a bomb deals to every enemy inside CLEAR_RADIUS.
const BOMB_DAMAGE := 6

## Stock an auto-bomb save burns. Higher than one so letting the game save you
## costs more than pressing the bomb deliberately.
const AUTO_BOMB_PENALTY := 2

var _start_stock := 0
var _max_stock := 0
var _stock := 0
var _auto_bomb := false
var _active_until := 0.0
var _iframes_until := 0.0


## Starts a run with `start_stock` bombs out of `max_stock`. Values are
## clamped; the auto-bomb setting is left alone because it is a player option.
func configure(start_stock: int, max_stock: int) -> void:
	_max_stock = maxi(0, max_stock)
	_start_stock = clampi(start_stock, 0, _max_stock)
	_stock = _start_stock
	_active_until = 0.0
	_iframes_until = 0.0


func stock() -> int:
	return _stock


func max_stock() -> int:
	return _max_stock


## Adds `n` bombs and returns the new stock, clamped to [0, max_stock].
func add(n: int) -> int:
	_stock = clampi(_stock + n, 0, _max_stock)
	return _stock


func is_active(now_s: float) -> bool:
	return now_s < _active_until


func iframes_until() -> float:
	return _iframes_until


## Fires a bomb at `now_s`. Returns {ok, clear_radius, iframes_until, damage}.
## Fails with ok=false when the stock is empty or a bomb is still active; on
## failure the other fields describe the state and no stock is spent.
func use(now_s: float) -> Dictionary:
	if _stock <= 0 or is_active(now_s):
		return {
			"ok": false,
			"clear_radius": 0.0,
			"iframes_until": _iframes_until,
			"damage": 0,
		}
	_stock -= 1
	_active_until = now_s + ACTIVE_S
	_iframes_until = now_s + IFRAMES_S
	return {
		"ok": true,
		"clear_radius": CLEAR_RADIUS,
		"iframes_until": _iframes_until,
		"damage": BOMB_DAMAGE,
	}


func set_auto_bomb(on: bool) -> void:
	_auto_bomb = on


func auto_bomb_enabled() -> bool:
	return _auto_bomb


## Called when a hit would be lethal. With auto-bomb on and enough stock, burns
## AUTO_BOMB_PENALTY charges and returns true so the caller can save the run.
## Returns false (and spends nothing) when disabled, out of stock or already
## inside an active bomb window.
func on_lethal_hit(now_s: float) -> bool:
	if not _auto_bomb or _stock < AUTO_BOMB_PENALTY or is_active(now_s):
		return false
	_stock -= AUTO_BOMB_PENALTY
	_active_until = now_s + ACTIVE_S
	_iframes_until = now_s + IFRAMES_S
	return true


## Restores the configured stock and clears the active windows. The auto-bomb
## setting persists because it belongs to the player, not the run.
func reset_run() -> void:
	_stock = _start_stock
	_active_until = 0.0
	_iframes_until = 0.0


## Snapshot of the whole rule state as JSON-friendly data.
func to_dict() -> Dictionary:
	return {
		"start_stock": _start_stock,
		"max_stock": _max_stock,
		"stock": _stock,
		"auto_bomb": _auto_bomb,
		"active_until": _active_until,
		"iframes_until": _iframes_until,
	}


## Restores a snapshot from to_dict(). Missing or malformed keys fall back to
## safe defaults instead of failing.
func from_dict(data: Dictionary) -> void:
	_max_stock = maxi(0, int(data.get("max_stock", 0)))
	_start_stock = clampi(int(data.get("start_stock", 0)), 0, _max_stock)
	_stock = clampi(int(data.get("stock", _start_stock)), 0, _max_stock)
	_auto_bomb = bool(data.get("auto_bomb", false))
	_active_until = float(data.get("active_until", 0.0))
	_iframes_until = float(data.get("iframes_until", 0.0))
