class_name KillFeedModel
extends RefCounted
## Data model for an on-screen kill/event feed. It owns no drawing and no
## time source: callers pass the current time in seconds on every call, so the
## feed is deterministic and easy to test headless.
##
## Entries repeat-merge (three dart kills become "DART x3"), fade out over the
## last FADE_S of LIFETIME_S and disappear once fully expired. The feed keeps
## at most MAX_ENTRIES lines, dropping the oldest first.
##
## Icons are optional and must be keys PlaceholderArt knows how to draw; an
## unknown key is dropped to empty rather than showing a magenta fallback.

const LIFETIME_S := 6.0
const FADE_S := 1.5
const MERGE_WINDOW_S := 1.0
const MAX_ENTRIES := 5
const ICON_KEYS: Array[String] = [
	"player_ship", "option", "enemy_dart", "enemy_weaver", "enemy_turret",
	"enemy_spinner", "capsule", "bullet_missile",
]
const BOSS_ICON_PREFIX := "boss_"

## Oldest first; each entry is {text_key, icon_key, count, stamp_s}.
var _entries: Array[Dictionary] = []


## Adds an event at `now_s`. When the newest line has the same `text_key` and
## arrived within MERGE_WINDOW_S, it absorbs the push, sums `count` and restarts
## its lifetime. Non-positive counts and empty keys are ignored.
func push(now_s: float, text_key: String, icon_key: String = "", count: int = 1) -> void:
	if text_key == "" or count <= 0:
		return
	_prune(now_s)
	var icon := _sanitize_icon(icon_key)
	if not _entries.is_empty():
		var newest: Dictionary = _entries[_entries.size() - 1]
		var age := now_s - float(newest["stamp_s"])
		if String(newest["text_key"]) == text_key and age <= MERGE_WINDOW_S:
			newest["count"] = int(newest["count"]) + count
			newest["stamp_s"] = now_s
			if String(newest["icon_key"]) == "":
				newest["icon_key"] = icon
			return
	_entries.append({"text_key": text_key, "icon_key": icon, "count": count, "stamp_s": now_s})
	while _entries.size() > MAX_ENTRIES:
		_entries.pop_front()


## Snapshot for drawing, newest first. Each item is
## {text_key, icon_key, count, alpha}; alpha is 1 until the fade begins and
## falls linearly to 0 at LIFETIME_S. Expired lines are dropped.
func entries(now_s: float) -> Array:
	_prune(now_s)
	var out: Array = []
	for i in range(_entries.size() - 1, -1, -1):
		var entry: Dictionary = _entries[i]
		var remaining := LIFETIME_S - (now_s - float(entry["stamp_s"]))
		var alpha := 1.0
		if remaining < FADE_S:
			alpha = clampf(remaining / FADE_S, 0.0, 1.0)
		out.append({
			"text_key": String(entry["text_key"]),
			"icon_key": String(entry["icon_key"]),
			"count": int(entry["count"]),
			"alpha": alpha,
		})
	return out


## Drops every line and forgets all timing.
func clear() -> void:
	_entries.clear()


## True for "" (no icon) or a key PlaceholderArt can draw.
static func is_valid_icon_key(key: String) -> bool:
	if key == "":
		return true
	return ICON_KEYS.has(key) or key.begins_with(BOSS_ICON_PREFIX)


static func _sanitize_icon(key: String) -> String:
	return key if is_valid_icon_key(key) else ""


func _prune(now_s: float) -> void:
	var kept: Array[Dictionary] = []
	for entry in _entries:
		if now_s - float(entry["stamp_s"]) < LIFETIME_S:
			kept.append(entry)
	_entries = kept
