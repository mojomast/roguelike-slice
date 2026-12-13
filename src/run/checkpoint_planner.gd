class_name CheckpointPlanner
extends RefCounted
## CKPT-1: decides where practice/checkpoint respawns happen and what a respawn
## costs. Pure data and arithmetic; callers own when to ask and where to show it.
##
## Checkpoints land at level boundaries and every CHECKPOINT_EVERY_ROOMS cleared
## rooms inside a level, but never while a boss is alive. A respawn penalty
## worsens with depth and with repeated deaths at the same checkpoint, then
## stops at a floor so a long run never becomes unwinnable.

## Rooms cleared inside one level between checkpoints.
const CHECKPOINT_EVERY_ROOMS := 5
## Level index 0 is the run's opening, so only index 1 and up are boundaries.
const FIRST_BOUNDARY_LEVEL := 1

## Score multiplier lost per level of depth and per death at this checkpoint.
const DEPTH_SCORE_LOSS := 0.05
const DEATH_SCORE_LOSS := 0.1
## HP fraction lost per level of depth and per death at this checkpoint.
const DEPTH_HP_LOSS := 0.04
const DEATH_HP_LOSS := 0.08
## Floors, so the penalty cannot erase a run completely.
const MIN_SCORE_MULT := 0.4
const MIN_HP_FRACTION := 0.3

var _records: Array[Dictionary] = []
var _latest: Dictionary = {}


## True when the runner should save a checkpoint now. Level boundaries always
## qualify; inside a level the room count must land on the interval. A boss
## fight suppresses every checkpoint.
func should_checkpoint(level_index: int, in_boss_fight: bool,
		cleared_rooms: int) -> bool:
	if in_boss_fight:
		return false
	if level_index >= FIRST_BOUNDARY_LEVEL:
		return true
	return cleared_rooms > 0 and cleared_rooms % CHECKPOINT_EVERY_ROOMS == 0


## Respawn cost at a checkpoint reached at `depth` with `deaths_here` prior
## deaths there. Both inputs only ever make the penalty worse, and the result
## is clamped to the floors above. Keys: score_mult, hp_fraction.
func respawn_penalty(depth: int, deaths_here: int) -> Dictionary:
	var d := maxi(0, depth)
	var deaths := maxi(0, deaths_here)
	var score_mult := clampf(
		1.0 - float(d) * DEPTH_SCORE_LOSS - float(deaths) * DEATH_SCORE_LOSS,
		MIN_SCORE_MULT, 1.0)
	var hp_fraction := clampf(
		1.0 - float(d) * DEPTH_HP_LOSS - float(deaths) * DEATH_HP_LOSS,
		MIN_HP_FRACTION, 1.0)
	return {"score_mult": score_mult, "hp_fraction": hp_fraction}


## Stores one reached checkpoint. Keys: level_index, room_index.
func record(level_index: int, room_index: int) -> void:
	var entry := {"level_index": level_index, "room_index": room_index}
	_records.append(entry)
	_latest = entry.duplicate()


## The most recently recorded checkpoint, or an empty dictionary before the
## first record().
func latest() -> Dictionary:
	return _latest.duplicate()


func to_dict() -> Dictionary:
	var records: Array[Dictionary] = []
	for entry in _records:
		records.append(entry.duplicate())
	return {"records": records, "latest": _latest.duplicate()}


static func from_dict(data: Dictionary) -> CheckpointPlanner:
	var planner := CheckpointPlanner.new()
	for entry_any in data.get("records", []):
		var entry: Dictionary = entry_any
		planner.record(int(entry.get("level_index", 0)), int(entry.get("room_index", 0)))
	var latest_data: Dictionary = data.get("latest", {})
	if not latest_data.is_empty():
		planner._latest = latest_data.duplicate()
	return planner
