class_name RunEvent
extends Resource
## One Slay-the-Spire-style event node offered between sectors. Pure data:
## EventLibrary builds these from its in-code table, the UI reads the fields,
## and outcome dictionaries are normalised by EventLibrary.resolve().
##
## `choices` is an Array of {"label": String, "outcome": Dictionary}. An
## outcome may carry rule_deltas (RuleSet.DEFAULTS keys), scrap, lives, score
## and text; unknown keys are reported by resolve() instead of applied.

@export var id: StringName = &""
@export var title: String = ""
@export_multiline var body: String = ""
## 0-based sector window, inclusive. RunState.sector starts at 0.
@export var min_sector: int = 0
@export var max_sector: int = 2
@export var weight: int = 1
@export var choices: Array[Dictionary] = []


## True when this event may appear in the given 0-based sector.
func in_sector(sector: int) -> bool:
	return sector >= min_sector and sector <= max_sector


## True when the event can be offered at all (a sanity gate for data tables).
func is_valid() -> bool:
	if id == &"" or title.is_empty() or body.is_empty():
		return false
	if weight <= 0 or min_sector > max_sector or choices.is_empty():
		return false
	for choice in choices:
		if String(choice.get("label", "")).is_empty():
			return false
		if not (choice.get("outcome", {}) is Dictionary):
			return false
	return true
