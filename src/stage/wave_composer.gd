class_name WaveComposer
extends RefCounted
## Procedural wave generator for endless and challenge modes. Standalone: it
## never reads stage resources or builds a node tree. Every enemy in a wave is
## bought from the supplied pool until the wave budget is spent, so anti-armor
## (or any other tag) is optional rather than required.
##
## Pool entries: {id: StringName, cost: float, tags: Array[String]}.
## Output entries: {enemy_id: StringName, spawn_time: float, lane: float,
## formation: String}.

const BASE_BUDGET: float = 16.0
const BUDGET_GROWTH: float = 4.0
const MAX_PER_WAVE: int = 24
const START_DELAY: float = 0.5
const SPAWN_INTERVAL_DEFAULT: float = 0.45
const COST_EPSILON: float = 0.0001

const FORMATIONS: Array[String] = ["line", "vee", "column", "pincer"]
const SPAWN_INTERVALS: Dictionary = {
	"line": 0.45,
	"vee": 0.5,
	"column": 0.2,
	"pincer": 0.35,
}
const LINE_LANES: Array[float] = [0.2, 0.4, 0.6, 0.8, 0.5]
const VEE_LANES: Array[float] = [0.5, 0.3, 0.7, 0.15, 0.85]
const PINCER_LANES: Array[float] = [0.15, 0.85]
const COLUMN_LANE: float = 0.5


## Budget for a wave index. Params may override base_budget and budget_growth.
static func budget_for(wave_index: int, params: Dictionary = {}) -> float:
	var base := float(params.get("base_budget", BASE_BUDGET))
	var growth := float(params.get("budget_growth", BUDGET_GROWTH))
	return maxf(0.0, base + growth * float(maxi(wave_index, 0)))


## Fills one wave from the pool without exceeding its budget. The result is
## deterministic for a (seed, wave_index) pair and never longer than
## max_per_wave (params override) or MAX_PER_WAVE.
static func compose(seed: int, wave_index: int, enemy_pool: Array[Dictionary],
		params: Dictionary = {}) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if enemy_pool.is_empty():
		return result
	var max_entries := mini(int(params.get("max_per_wave", MAX_PER_WAVE)), MAX_PER_WAVE)
	if max_entries <= 0:
		return result
	var rng := SeededRng.new(SeededRng.derive(seed, "wave_composer:%d" % wave_index))
	var budget := budget_for(wave_index, params)
	var formation := _pick_formation(rng, params)
	var interval := float(SPAWN_INTERVALS.get(formation, SPAWN_INTERVAL_DEFAULT))
	var start_delay := float(params.get("start_delay", START_DELAY))
	var spent := 0.0
	while result.size() < max_entries:
		var remaining := budget - spent
		var affordable: Array[Dictionary] = []
		for candidate in enemy_pool:
			var id := StringName(candidate.get("id", &""))
			var cost := float(candidate.get("cost", 0.0))
			if id == &"" or cost < 0.0:
				continue
			if cost <= remaining + COST_EPSILON:
				affordable.append(candidate)
		if affordable.is_empty():
			break
		var pick: Dictionary = affordable[rng.randi_range(0, affordable.size() - 1)]
		var cost := float(pick.get("cost", 0.0))
		result.append({
			"enemy_id": StringName(pick.get("id", &"")),
			"spawn_time": start_delay + float(result.size()) * interval,
			"lane": _lane_for(formation, result.size()),
			"formation": formation,
		})
		spent += cost
	return result


static func _pick_formation(rng: SeededRng, params: Dictionary) -> String:
	var requested := String(params.get("formation", ""))
	if FORMATIONS.has(requested):
		return requested
	return FORMATIONS[rng.randi_range(0, FORMATIONS.size() - 1)]


static func _lane_for(formation: String, index: int) -> float:
	match formation:
		"vee":
			return VEE_LANES[index % VEE_LANES.size()]
		"column":
			return COLUMN_LANE
		"pincer":
			return PINCER_LANES[index % PINCER_LANES.size()]
		_:
			return LINE_LANES[index % LINE_LANES.size()]
