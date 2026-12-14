class_name TutorialFlow
extends RefCounted
## Step machine for the training run. No nodes and no clock of its own: the
## caller passes `now_s` and reports facts (`note`). A step completes only on
## its own check, and only after HOLD_S so the prompt is on screen first.
## `skip` finishes the run without the remaining checks; `skip_step` and
## `replay_step` move within it. `results` records how each lesson ended.

const ACTIVE := "active"
const DONE := "completed"
const SKIPPED := "skipped"
## Seconds a prompt must be up before its check can pass.
const HOLD_S := 0.45
const PASSED := "passed"
const STEP_SKIPPED := "skipped"

var steps: Array[Dictionary] = []
var index := 0
var status := ""
## Lesson id -> PASSED or STEP_SKIPPED, for lessons that have ended.
var results: Dictionary = {}
var _ready_at := 0.0


func start(rows: Array[Dictionary], now_s: float = 0.0) -> void:
	steps = []
	for row: Dictionary in rows:
		steps.append(row.duplicate())
	index = 0
	results = {}
	status = ACTIVE if not steps.is_empty() else DONE
	_ready_at = now_s + HOLD_S


func current() -> Dictionary:
	if status != ACTIVE or index < 0 or index >= steps.size():
		return {}
	return steps[index]


func current_id() -> String:
	return String(current().get("id", ""))


func step_number() -> int:
	return index + 1


func step_count() -> int:
	return steps.size()


## Records `event`. True when that completes the current step.
func note(event: String, now_s: float) -> bool:
	if status != ACTIVE or event == "":
		return false
	if now_s < _ready_at:
		return false
	var step := current()
	if step.is_empty() or String(step.get("check", "")) != event:
		return false
	results[String(step.get("id", ""))] = PASSED
	_advance(now_s)
	return true


## Moves past the current lesson without its check. True when one was skipped.
func skip_step(now_s: float) -> bool:
	var step := current()
	if step.is_empty():
		return false
	results[String(step.get("id", ""))] = STEP_SKIPPED
	_advance(now_s)
	return true


## Restarts the hold on the current lesson so its prompt reads again.
func replay_step(now_s: float) -> bool:
	if current().is_empty():
		return false
	_ready_at = now_s + HOLD_S
	return true


func skip() -> void:
	if status == ACTIVE:
		status = SKIPPED


func finished() -> bool:
	return status == DONE or status == SKIPPED


func completed() -> bool:
	return status == DONE


## Lesson ids that passed on their real check, in course order.
func passed_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for row: Dictionary in steps:
		var id := String(row.get("id", ""))
		if String(results.get(id, "")) == PASSED:
			out.append(id)
	return out


func _advance(now_s: float) -> void:
	index += 1
	if index >= steps.size():
		status = DONE
	else:
		_ready_at = now_s + HOLD_S
