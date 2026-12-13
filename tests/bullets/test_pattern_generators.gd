extends GutTest


func _flat(shots: Array[Dictionary]) -> Array[float]:
	var out: Array[float] = []
	for s in shots:
		out.append(float(s["angle"]))
		out.append(float(s["speed"]))
		out.append(float(s["delay"]))
	return out


func test_spiral_counts_and_spacing() -> void:
	var shots := PatternGenerators.spiral(8, 2.0, 200.0, 0.05)
	assert_eq(shots.size(), 8, "spiral emits one shot per count")
	var expected := TAU * 2.0 / 8.0
	for i in range(1, shots.size()):
		var delta: float = shots[i]["angle"] - shots[i - 1]["angle"]
		assert_almost_eq(delta, expected, 0.0001, "even angular spacing")
	var speed: float = shots[3]["speed"]
	var delay: float = shots[3]["delay"]
	assert_almost_eq(speed, 200.0, 0.0001)
	assert_almost_eq(delay, 0.15, 0.0001, "delay grows by delay_step per index")


func test_ring_with_gap_leaves_gap() -> void:
	var shots := PatternGenerators.ring_with_gap(12, 2, 3, 180.0)
	assert_eq(shots.size(), 9, "three of twelve shots removed")
	var step := TAU / 12.0
	for s in shots:
		var index := posmod(int(roundf(float(s["angle"]) / step)), 12)
		assert_false(index >= 2 and index < 5, "no shot inside the gap")
	var rotated := PatternGenerators.ring_with_gap(12, 2, 3, 180.0, 0.5)
	assert_eq(rotated.size(), 9)
	var first: float = rotated[0]["angle"]
	var last: float = rotated[rotated.size() - 1]["angle"]
	assert_almost_eq(first, fposmod(0.5, TAU), 0.0001, "rotation shifts the ring")
	assert_almost_eq(last, fposmod(step * 11.0 + 0.5, TAU), 0.0001, "rotation shifts the whole ring")


func test_generators_are_deterministic() -> void:
	assert_eq(_flat(PatternGenerators.spiral(6, 1.5, 120.0, 0.02)),
		_flat(PatternGenerators.spiral(6, 1.5, 120.0, 0.02)))
	assert_eq(_flat(PatternGenerators.rose(5, 24, 90.0)),
		_flat(PatternGenerators.rose(5, 24, 90.0)))
	assert_eq(_flat(PatternGenerators.lissajous(3, 4, 16, 100.0)),
		_flat(PatternGenerators.lissajous(3, 4, 16, 100.0)))
	assert_eq(_flat(PatternGenerators.fan_with_gap(9, 1.2, 0.0, 0.3, 150.0)),
		_flat(PatternGenerators.fan_with_gap(9, 1.2, 0.0, 0.3, 150.0)))
	assert_eq(_flat(PatternGenerators.ring_with_gap(8, 1, 2, 170.0, 0.25)),
		_flat(PatternGenerators.ring_with_gap(8, 1, 2, 170.0, 0.25)))
	assert_eq(_flat(PatternGenerators.sine_column(10, 0.6, 130.0, 0.04)),
		_flat(PatternGenerators.sine_column(10, 0.6, 130.0, 0.04)))


func test_zero_count_is_empty() -> void:
	assert_eq(PatternGenerators.spiral(0, 1.0, 100.0, 0.1).size(), 0)
	assert_eq(PatternGenerators.rose(4, 0, 100.0).size(), 0)
	assert_eq(PatternGenerators.lissajous(2, 3, 0, 100.0).size(), 0)
	assert_eq(PatternGenerators.fan_with_gap(0, 1.0, 0.0, 0.2, 100.0).size(), 0)
	assert_eq(PatternGenerators.ring_with_gap(0, 0, 2, 100.0).size(), 0)
	assert_eq(PatternGenerators.sine_column(0, 0.5, 100.0, 0.1).size(), 0)
	assert_eq(PatternGenerators.spiral(-4, 1.0, 100.0, 0.1).size(), 0)


func test_count_is_clamped() -> void:
	var requested := PatternGenerators.MAX_SHOTS + 500
	var shots := PatternGenerators.spiral(requested, 1.0, 100.0, 0.0)
	assert_eq(shots.size(), PatternGenerators.MAX_SHOTS, "spiral clamps to MAX_SHOTS")
	assert_lt(shots.size(), requested)
	assert_eq(PatternGenerators.ring_with_gap(requested, 0, 0, 100.0).size(),
		PatternGenerators.MAX_SHOTS)
	assert_eq(PatternGenerators.rose(6, requested, 100.0).size(), PatternGenerators.MAX_SHOTS)
