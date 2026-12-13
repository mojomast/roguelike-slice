class_name TelegraphPlanner
extends RefCounted
## Standalone warning schedule for boss attacks. Pure and headless-safe:
## callers pass the attack list and difficulty in and get one telegraph per
## attack back. No scene tree, clock or RNG is involved.

## Lead used when an attack kind is not in LEAD_BY_KIND.
const DEFAULT_LEAD: float = 1.2
## Hard floor for a warning lead; difficulty can never shorten past this.
const MIN_LEAD: float = 0.35
## Two telegraphs starting closer than this are pulled apart.
const MIN_GAP: float = 0.25
## Style used when a kind names no visual of its own.
const DEFAULT_STYLE: String = "warning"
## Style used when two starts cannot be separated before t=0.
const COMBINED_STYLE: String = "combined"
## Base warning lead per attack kind (seconds before the attack fires).
const LEAD_BY_KIND: Dictionary = {
	"beam": 1.8,
	"sweep": 1.5,
	"burst": 0.9,
	"summon": 1.2,
}

## Builds the warning schedule for `attacks` ({id, t, kind}) at `difficulty`
## (0..1, clamped). Returns {attack_id, warn_at, warn_len, style} per attack.
static func plan(attacks: Array, difficulty: float) -> Array:
	var diff: float = clampf(difficulty, 0.0, 1.0)
	var entries: Array[Dictionary] = []
	for raw in attacks:
		if raw is Dictionary:
			var attack: Dictionary = raw as Dictionary
			entries.append(_make_entry(attack, diff, entries.size()))
	entries.sort_custom(_sorts_before)
	_stagger(entries)
	var result: Array = []
	for entry: Dictionary in entries:
		result.append({
			"attack_id": String(entry["attack_id"]),
			"warn_at": float(entry["warn_at"]),
			"warn_len": float(entry["warn_len"]),
			"style": String(entry["style"]),
		})
	return result


## Lead for one kind: its base lead lerped toward MIN_LEAD as difficulty rises.
static func _lead_for(kind: String, difficulty: float) -> float:
	var base: float = maxf(float(LEAD_BY_KIND.get(kind, DEFAULT_LEAD)), MIN_LEAD)
	return lerpf(base, MIN_LEAD, difficulty)


static func _make_entry(attack: Dictionary, difficulty: float, order: int) -> Dictionary:
	var kind: String = String(attack.get("kind", ""))
	var attack_time: float = maxf(0.0, float(attack.get("t", 0.0)))
	var lead: float = _lead_for(kind, difficulty)
	var warn_at: float = maxf(0.0, attack_time - lead)
	var style: String = kind if not kind.is_empty() else DEFAULT_STYLE
	return {
		"attack_id": String(attack.get("id", "")),
		"warn_at": warn_at,
		"warn_len": maxf(0.0, attack_time - warn_at),
		"style": style,
		"attack_time": attack_time,
		"order": order,
	}


## Pulls the later telegraph earlier until no two starts sit within MIN_GAP.
## Moving earlier only grows the lead, so the MIN_LEAD floor stays satisfied.
## When there is no room before t=0 the pair is merged as COMBINED_STYLE.
static func _stagger(entries: Array[Dictionary]) -> void:
	if entries.size() < 2:
		return
	var passes: int = entries.size() * entries.size() + 1
	for _pass: int in range(passes):
		entries.sort_custom(_sorts_before)
		var moved_any: bool = false
		for i: int in range(1, entries.size()):
			var earlier: Dictionary = entries[i - 1]
			var later: Dictionary = entries[i]
			if float(later["warn_at"]) - float(earlier["warn_at"]) >= MIN_GAP:
				continue
			var moved_to: float = float(earlier["warn_at"]) - MIN_GAP
			if moved_to >= 0.0:
				later["warn_at"] = moved_to
				later["warn_len"] = maxf(0.0, float(later["attack_time"]) - moved_to)
				moved_any = true
			else:
				later["warn_at"] = 0.0
				later["warn_len"] = maxf(0.0, float(later["attack_time"]))
				later["style"] = COMBINED_STYLE
		if not moved_any:
			return


static func _sorts_before(a: Dictionary, b: Dictionary) -> bool:
	var a_warn: float = float(a["warn_at"])
	var b_warn: float = float(b["warn_at"])
	if not is_equal_approx(a_warn, b_warn):
		return a_warn < b_warn
	var a_time: float = float(a["attack_time"])
	var b_time: float = float(b["attack_time"])
	if not is_equal_approx(a_time, b_time):
		return a_time < b_time
	return int(a["order"]) < int(b["order"])
