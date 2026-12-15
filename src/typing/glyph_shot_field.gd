class_name GlyphShotField
extends RefCounted
## Pure-logic field for typing-mode GLYPH SHOTS: slow letter capsules enemies
## fire at the ship. Typing a matching letter while the shot is inside the
## deflect ring bounces it back at its shooter. No drawing, no input, no RNG;
## positions are plain Vector2 in whatever space the caller uses.

## A shot reached its target and hits the ship's shield.
signal arrived(id: int, letter: String)
## A shot was reflected by a typed key; `at` is where the deflection happened.
signal deflected(id: int, letter: String, at: Vector2)
## A reflected shot reached its shooter's origin and is removed.
signal returned(id: int, owner_id: int)

## Hard cap on live shots (normal plus reflected).
const MAX_SHOTS := 24
## Default radius passed to try_deflect.
const DEFLECT_RADIUS := 150.0
## A shot this close to its destination counts as having arrived.
const ARRIVE_RADIUS := 28.0
## Reflected shots travel this much faster than their spawn speed.
const RETURN_SPEED_MULT := 2.0

## When true, letters match only on exact case.
var case_sensitive := false

var _shots: Dictionary = {}
var _order: Array[int] = []
var _next_id := 1


## Adds one shot from `from` toward `to`. Returns its id (>= 1), or -1 when
## MAX_SHOTS live shots already exist.
func spawn(letter: String, from: Vector2, to: Vector2, speed: float, owner_id: int = 0) -> int:
	if _shots.size() >= MAX_SHOTS:
		return -1
	var id := _next_id
	_next_id += 1
	_shots[id] = {
		"id": id,
		"letter": letter,
		"pos": from,
		"spawn": from,
		"dest": to,
		"speed": speed,
		"owner": owner_id,
		"reflected": false,
	}
	_order.append(id)
	return id


## Advances every live shot toward its destination and reports arrivals.
func step(dt: float) -> void:
	var finished: Array[int] = []
	for id in _order:
		var shot: Dictionary = _shots[id]
		var pos: Vector2 = shot["pos"]
		var dest: Vector2 = shot["dest"]
		var speed := float(shot["speed"])
		if bool(shot["reflected"]):
			speed *= RETURN_SPEED_MULT
		var delta := dest - pos
		var dist := delta.length()
		var travel := speed * dt
		if dist <= travel or dist <= 0.000001:
			shot["pos"] = dest
		else:
			shot["pos"] = pos + delta / dist * travel
		var new_pos: Vector2 = shot["pos"]
		if new_pos.distance_to(dest) <= ARRIVE_RADIUS:
			finished.append(id)
	for id in finished:
		var shot: Dictionary = _shots[id]
		if bool(shot["reflected"]):
			returned.emit(id, int(shot["owner"]))
		else:
			arrived.emit(id, String(shot["letter"]))
		_remove(id)


## Reflects the nearest matching live, non-reflected shot inside `radius` of
## `center`. Returns {"hit", "id", "letter", "owner"}.
func try_deflect(ch: String, center: Vector2, radius: float = DEFLECT_RADIUS) -> Dictionary:
	return _deflect(ch, center, radius, false)


func reflect_nearest(center: Vector2, redirects: int) -> void:
	for i in redirects:
		if not bool(_deflect("", center, INF, true).hit):
			break


func _deflect(ch: String, center: Vector2, radius: float, wildcard: bool) -> Dictionary:
	var result := {"hit": false, "id": 0, "letter": "", "owner": 0}
	var key := _normalized(ch)
	var best_id := 0
	var best_dist := INF
	for id in _order:
		var shot: Dictionary = _shots[id]
		if bool(shot["reflected"]):
			continue
		if not wildcard and _normalized(String(shot["letter"])) != key:
			continue
		var pos: Vector2 = shot["pos"]
		var dist := pos.distance_to(center)
		if dist > radius:
			continue
		if best_id == 0 or dist < best_dist:
			best_id = id
			best_dist = dist
	if best_id == 0:
		return result
	var shot: Dictionary = _shots[best_id]
	shot["reflected"] = true
	shot["dest"] = shot["spawn"]
	var at: Vector2 = shot["pos"]
	var letter := String(shot["letter"])
	var owner := int(shot["owner"])
	result["hit"] = true
	result["id"] = best_id
	result["letter"] = letter
	result["owner"] = owner
	deflected.emit(best_id, letter, at)
	return result


## True when any live, non-reflected shot carries `ch`.
func has_letter(ch: String) -> bool:
	var key := _normalized(ch)
	for id in _order:
		var shot: Dictionary = _shots[id]
		if bool(shot["reflected"]):
			continue
		if _normalized(String(shot["letter"])) == key:
			return true
	return false


## Snapshot copy of the live shots.
func shots() -> Array:
	var out: Array = []
	for id in _order:
		var shot: Dictionary = _shots[id]
		out.append({
			"id": int(shot["id"]),
			"letter": String(shot["letter"]),
			"pos": shot["pos"],
			"reflected": bool(shot["reflected"]),
			"owner": int(shot["owner"]),
		})
	return out


func count() -> int:
	return _shots.size()


func clear() -> void:
	_shots.clear()
	_order.clear()


## Picks a random lowercase a-z letter not present in `live_letters`, or "" when
## every letter is already in use. Deterministic for a given rng state.
static func pick_letter(rng: SeededRng, live_letters: PackedStringArray) -> String:
	var used := {}
	for letter in live_letters:
		used[letter.to_lower()] = true
	var candidates: Array[String] = []
	for code in range(97, 123):
		var ch := String.chr(code)
		if not used.has(ch):
			candidates.append(ch)
	if candidates.is_empty():
		return ""
	return candidates[rng.randi_range(0, candidates.size() - 1)]


func _remove(id: int) -> void:
	_shots.erase(id)
	_order.erase(id)


func _normalized(ch: String) -> String:
	return ch if case_sensitive else ch.to_lower()
