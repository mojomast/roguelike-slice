class_name BloodMilestones
extends RefCounted
## Fixed per-run blood and gib milestones. Pure data lookup over a GoreStats-style
## summary; callers own any presentation or persistence.

const MILESTONES: Array[Dictionary] = [
	{"name": "First Blood", "stat": "blood_litres", "threshold": 1.0},
	{"name": "Red Tide", "stat": "blood_litres", "threshold": 25.0},
	{"name": "Crimson Flood", "stat": "blood_litres", "threshold": 100.0},
	{"name": "Gib Collector", "stat": "gibs", "threshold": 250.0},
]

var _unlocked: Array[String] = []


## Returns the milestone names newly reached by this summary. Summary values are
## cumulative for the run, so a milestone stays unlocked even if a later partial
## summary is lower.
func update(summary: Dictionary) -> Array[String]:
	var newly_unlocked: Array[String] = []
	for milestone in MILESTONES:
		var milestone_name := String(milestone["name"])
		if _unlocked.has(milestone_name):
			continue
		var stat := String(milestone["stat"])
		var threshold := float(milestone["threshold"])
		var value := float(summary.get(stat, 0.0))
		if value >= threshold:
			_unlocked.append(milestone_name)
			newly_unlocked.append(milestone_name)
	return newly_unlocked


func unlocked() -> Array[String]:
	var out: Array[String] = []
	out.append_array(_unlocked)
	return out


func reset() -> void:
	_unlocked.clear()
