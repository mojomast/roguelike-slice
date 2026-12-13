class_name CaptionQueue
extends RefCounted
## Accessibility subtitle scheduling for sound cues and boss lines. Pure
## state: it never draws and needs no scene tree. Time is passed in by the
## caller (seconds, any monotonic origin) so runs stay deterministic.
##
## A push starts immediately when nothing is showing. A higher-priority push
## drops the current caption and takes its place; equal or lower priority
## waits in the queue. A caption lasts MIN_S plus PER_CHAR_S per character,
## capped at MAX_S. Re-pushing a text key within DEDUPE_S is ignored.

const MIN_S := 1.5
const PER_CHAR_S := 0.045
const MAX_S := 8.0
const DEDUPE_S := 2.0

var _now := 0.0
var _current: Dictionary = {}
var _queue: Array[Dictionary] = []
var _last_push: Dictionary = {}


static func duration_for(text_key: String) -> float:
	return minf(MAX_S, MIN_S + PER_CHAR_S * float(text_key.length()))


func push(text_key: String, priority: int = 0, speaker: String = "") -> void:
	_advance(_now)
	if _last_push.has(text_key) and _now - float(_last_push[text_key]) <= DEDUPE_S:
		return
	_last_push[text_key] = _now
	var entry := {
		"text_key": text_key,
		"speaker": speaker,
		"priority": priority,
	}
	if _current.is_empty():
		_start(entry)
		return
	if priority > int(_current["priority"]):
		_current = {}
		_start(entry)
		return
	var at := _queue.size()
	for i in _queue.size():
		if int(_queue[i]["priority"]) < priority:
			at = i
			break
	_queue.insert(at, entry)


func tick(now_s: float) -> void:
	_advance(now_s)


func current(now_s: float) -> Dictionary:
	_advance(now_s)
	if _current.is_empty():
		return {}
	return {"text_key": String(_current["text_key"]), "speaker": String(_current["speaker"])}


func clear() -> void:
	_current = {}
	_queue.clear()
	_last_push.clear()


func _advance(now_s: float) -> void:
	_now = now_s
	while not _current.is_empty() and _now >= float(_current["end"]):
		_current = {}
		if not _queue.is_empty():
			_start(_queue.pop_front())


func _start(entry: Dictionary) -> void:
	entry["start"] = _now
	entry["end"] = _now + duration_for(String(entry["text_key"]))
	_current = entry
