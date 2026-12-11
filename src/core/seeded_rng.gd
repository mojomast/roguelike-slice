class_name SeededRng
extends RefCounted
## Deterministic RNG wrapper. Every random decision in a run must come from a
## SeededRng derived from the run seed, never from the global randi()/randf().

var seed_value: int
var _rng := RandomNumberGenerator.new()


func _init(p_seed: int = 0) -> void:
	seed_value = p_seed
	_rng.seed = p_seed


## Derives an independent child seed, e.g. derive(run_seed, "arena:3").
static func derive(parent_seed: int, salt: String) -> int:
	var h := ("%d|%s" % [parent_seed, salt]).hash()
	return h & 0x7FFFFFFF


func child(salt: String) -> SeededRng:
	return SeededRng.new(derive(seed_value, salt))


func randi_range(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


func randf() -> float:
	return _rng.randf()


func chance(p: float) -> bool:
	return _rng.randf() < p


func pick(items: Array) -> Variant:
	if items.is_empty():
		return null
	return items[_rng.randi_range(0, items.size() - 1)]


## Fisher-Yates shuffle into a new array; the input is not modified.
func shuffled(items: Array) -> Array:
	var out := items.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


## Picks one item using parallel non-negative weights.
func weighted_pick(items: Array, weights: Array) -> Variant:
	var total := 0.0
	for w in weights:
		total += float(w)
	if items.is_empty() or total <= 0.0:
		return null
	var roll := _rng.randf() * total
	for i in items.size():
		roll -= float(weights[i])
		if roll < 0.0:
			return items[i]
	return items[items.size() - 1]
