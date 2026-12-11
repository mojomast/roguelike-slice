class_name FrameStats
extends RefCounted
## Collects frame times and reports percentiles. Used by the GPU capture to
## prove a frame budget (e.g. p95 <= 16.7 ms at 1080p on a T4).

var _samples: PackedFloat32Array = PackedFloat32Array()


func add_ms(ms: float) -> void:
	_samples.append(ms)


func count() -> int:
	return _samples.size()


func clear() -> void:
	_samples.clear()


## Nearest-rank percentile, p in [0, 100]. Returns 0 with no samples.
func percentile(p: float) -> float:
	if _samples.is_empty():
		return 0.0
	var sorted := _samples.duplicate()
	sorted.sort()
	var rank := int(ceil(clampf(p, 0.0, 100.0) / 100.0 * sorted.size())) - 1
	return sorted[clampi(rank, 0, sorted.size() - 1)]


func average() -> float:
	if _samples.is_empty():
		return 0.0
	var total := 0.0
	for s in _samples:
		total += s
	return total / _samples.size()


func summary() -> Dictionary:
	return {"frames": count(), "avg_ms": average(), "p50_ms": percentile(50.0),
		"p95_ms": percentile(95.0), "p99_ms": percentile(99.0), "max_ms": percentile(100.0)}


func within_budget(p95_budget_ms: float) -> bool:
	return count() > 0 and percentile(95.0) <= p95_budget_ms
