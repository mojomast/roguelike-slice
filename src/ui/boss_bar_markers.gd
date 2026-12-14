class_name BossBarMarkers
extends RefCounted
## Phase-break ticks for the HUD boss bar. The HUD only learns the boss's
## display name from boss_spawned, so the ticks come from the BossDef with that
## name in data/bosses/: one tick per phase after the first, at its
## starts_below fraction. Unknown names keep the generic default.

const DIR := "res://data/bosses"
const DEFAULT_BREAKS: Array[float] = [0.6, 0.25]

static var _by_name: Dictionary = {}
static var _loaded := false


static func for_boss(display_name: String) -> Array[float]:
	_load()
	if _by_name.has(display_name):
		var out: Array[float] = []
		out.assign(_by_name[display_name])
		return out
	return DEFAULT_BREAKS.duplicate()


static func from_def(def: BossDef) -> Array[float]:
	var out: Array[float] = []
	if def == null:
		return out
	for i in range(1, def.phases.size()):
		if def.phases[i] != null:
			out.append(def.phases[i].starts_below)
	return out


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	for res: Resource in ResourceDirectory.load_all(DIR):
		var def := res as BossDef
		if def != null:
			_by_name[def.display_name] = from_def(def)
