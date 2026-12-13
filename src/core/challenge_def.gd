class_name ChallengeDef
extends Resource
## One weekly challenge: a named goal plus the sector modifiers and Pew Pressure
## level it is played under. Built in code by ChallengeLibrary from its data
## table (there are no .tres files for challenges); this stays a Resource so a
## later WIRE ticket can hand it to the title screen or end screen unchanged.

const GOAL_REACH_SECTOR := "reach_sector"
const GOAL_NO_LIVES_LOST := "no_lives_lost"
const GOAL_SCORE_AT_LEAST := "score_at_least"
const GOAL_WIN_WITHOUT_OPTION := "win_without_option"
const GOAL_KINDS: Array[String] = [
	GOAL_REACH_SECTOR,
	GOAL_NO_LIVES_LOST,
	GOAL_SCORE_AT_LEAST,
	GOAL_WIN_WITHOUT_OPTION,
]

@export var id: StringName = &""
@export var title: String = ""
@export_multiline var description: String = ""
## Modifier ids that must exist under res://data/modifiers/. Forced on for the
## whole challenge run.
@export var modifier_ids: Array[String] = []
## Pew Pressure level, 0 = classic rules (see RunOptions.MAX_PRESSURE).
@export var pressure: int = 0
## {"kind": <one of GOAL_KINDS>, "value": <int>}. Evaluated by
## ChallengeLibrary.evaluate() against a run_stats dictionary.
@export var goal: Dictionary = {}
@export var reward_text: String = ""


func goal_kind() -> String:
	return String(goal.get("kind", ""))


func goal_value() -> int:
	return int(goal.get("value", 0))


func is_valid_goal() -> bool:
	return goal_kind() in GOAL_KINDS
