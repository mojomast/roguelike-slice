class_name HintScheduler
extends RefCounted
## Contextual first-time hints for one profile, as pure code: no nodes, no
## scene, no Profile edits. The caller feeds gameplay events in and shows the
## returned hint. Each hint fires at most once ever, hints are spaced by
## COOLDOWN_S and `enabled` can silence the whole scheduler (the title screen
## wiring is a later ticket).
##
## Time is the caller's `now_s`, never the engine clock, so tests stay
## deterministic. A hint suppressed by the cooldown stays pending and can
## fire on a later notify() for the same event.

## Minimum gap between two shown hints, in seconds.
const COOLDOWN_S := 8.0

## The hint table: one entry per first-time moment. "priority" breaks ties
## when several pending hints share a trigger (higher wins). Text is plain
## and short because the HUD owns layout and translation.
const HINTS: Array[Dictionary] = [
	{"id": "capsule", "trigger": "first_capsule",
		"text": "Grab capsules to collect power, then spend it with X.",
		"priority": 10},
	{"id": "graze", "trigger": "first_graze",
		"text": "Skimming enemy bullets builds power. Fly close, not into them.",
		"priority": 20},
	{"id": "low_shield", "trigger": "low_shield",
		"text": "Shield is low. Break line of fire and let it recharge.",
		"priority": 30},
	{"id": "boss_warning", "trigger": "first_boss_warning",
		"text": "Boss incoming. Save a burst for its warning window.",
		"priority": 40},
	{"id": "fusion", "trigger": "first_fusion",
		"text": "Fusion ready. Matching tags in your bar ignite it.",
		"priority": 50},
	{"id": "parry", "trigger": "first_deflectable",
		"text": "Parry with {parry}. Shots in reach are cancelled. Laser, energy and plasma reflect.",
		"priority": 25},
	{"id": "shield_buy", "trigger": "first_shield",
		"text": "Shield slot. Buy it with {power}. It spends hits before you lose a life.",
		"priority": 26},
	{"id": "weapon_mod", "trigger": "first_mod",
		"text": "Buy the highlighted weapon mod with {power}.",
		"priority": 27},
	{"id": "dash", "trigger": "first_crowd",
		"text": "Boxed in? Dash with {dash}. The burst shrugs off hits.",
		"priority": 28},
	{"id": "bomb", "trigger": "first_swarm",
		"text": "Screen full of shots? {bomb} bombs it clean.",
		"priority": 29},
	{"id": "lock_on", "trigger": "first_wing",
		"text": "A whole wing: hold {lock_on} to mark them, release to fire at every mark.",
		"priority": 24},
	{"id": "charge", "trigger": "first_elite",
		"text": "Tough target. Hold {charge} for a 3-shot volley.",
		"priority": 23},
	{"id": "swap", "trigger": "first_swap",
		"text": "Two guns now. {weapon_swap} swaps; the first volley after a swap hits harder.",
		"priority": 22},
]

## When false, notify() always returns {}. Persisted with the rest of the state.
var enabled := true

var _seen: Dictionary = {}
var _has_shown := false
var _last_shown_s: float = -INF


## Returns the highest-priority pending hint for `event`, or {} when the event
## has no unseen hint, the cooldown blocks it, or the scheduler is disabled.
## A returned hint is marked seen.
func notify(event: String, now_s: float) -> Dictionary:
	if not enabled:
		return {}
	var best: Dictionary = {}
	for hint: Dictionary in HINTS:
		if String(hint["trigger"]) != event:
			continue
		if _seen.has(String(hint["id"])):
			continue
		if best.is_empty() or int(hint["priority"]) > int(best["priority"]):
			best = hint
	if best.is_empty():
		return {}
	if _has_shown and now_s - _last_shown_s < COOLDOWN_S:
		return {}
	_seen[String(best["id"])] = true
	_has_shown = true
	_last_shown_s = now_s
	return best


## Marks a hint seen without showing it, so it never fires later.
func mark_seen(id: String) -> void:
	if id != "":
		_seen[id] = true


## The ids already shown or marked seen, sorted for stable saves and diffs.
func seen_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for key: Variant in _seen.keys():
		out.append(String(key))
	out.sort()
	return out


## Forgets every hint and the cooldown, for a brand-new profile. `enabled`
## is a setting, not progress, so it is left alone.
func reset() -> void:
	_seen.clear()
	_has_shown = false
	_last_shown_s = -INF


## Plain, JSON-safe state: no INF floats, no engine objects.
func to_dict() -> Dictionary:
	return {
		"seen": seen_ids(),
		"has_shown": _has_shown,
		"last_shown_s": _last_shown_s if _has_shown else 0.0,
		"enabled": enabled,
	}


static func from_dict(data: Dictionary) -> HintScheduler:
	var hints := HintScheduler.new()
	var seen: Variant = data.get("seen", PackedStringArray())
	if seen is PackedStringArray or seen is Array:
		for id: Variant in seen:
			hints.mark_seen(str(id))
	hints.enabled = bool(data.get("enabled", true))
	hints._has_shown = bool(data.get("has_shown", false))
	hints._last_shown_s = float(data.get("last_shown_s", 0.0))
	return hints
