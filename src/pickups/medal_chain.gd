class_name MedalChain
extends Resource
## Raiden-style medal chain. The first medal collected pays the first value,
## the next pays the second, and so on; the last value repeats forever.
## A medal that leaves the screen uncollected drops the chain back to the
## first value. Tunables live on `values`.

@export var values: PackedInt32Array = PackedInt32Array([100, 200, 500, 1000, 2000, 5000])

## Index of the value the next collected medal pays.
var step: int = 0


## Points the next collected medal is worth.
func next_value() -> int:
	if values.is_empty():
		return 0
	return values[clampi(step, 0, values.size() - 1)]


## Advances the chain and returns the points this medal pays.
func collect() -> int:
	var points := next_value()
	if not values.is_empty():
		step = mini(step + 1, values.size() - 1)
	return points


## A medal scrolled off-screen uncollected: restart at the first value.
func miss() -> void:
	step = 0


func reset() -> void:
	step = 0
