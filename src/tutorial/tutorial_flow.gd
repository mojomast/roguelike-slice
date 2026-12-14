class_name TutorialFlow
extends RefCounted
## Step machine for the training run. No nodes and no clock of its own: the
## caller passes `now_s` and reports facts (`note`). A step completes only on
## its own check, and only after HOLD_S so the prompt is on screen first.
## `skip` finishes the run without the remaining checks.

const ACTIVE := "active"
const DONE := "completed"
const SKIPPED := "skipped"
## Seconds a prompt must be up before its check can pass.
const HOLD_S := 0.45

var steps: Array[Dictionary] = []
var index := 0
var status := ""
var _ready_at := 0.0


func start(rows: Array[Dictionary], now_s: float = 0.0) -> void:
	steps = []
	for row: Dictionary in rows:
		steps.append(row.duplicate())
	index = 0
	status = ACTIVE if not steps.is_empty() else DONE
	_ready_at = now_s + HOLD_S


func current() -> Dictionary:
	if status != ACTIVE or index < 0 or index >= steps.size():
		return {}
	return steps[index]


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
	index += 1
	if index >= steps.size():
		status = DONE
	else:
		_ready_at = now_s + HOLD_S
	return true


func skip() -> void:
	if status == ACTIVE:
		status = SKIPPED


func finished() -> bool:
	return status == DONE or status == SKIPPED


func completed() -> bool:
	return status == DONE
