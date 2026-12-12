class_name PowerBarDef
extends Resource
## Layout of the power bar: ordered slots and whether the cursor wraps.
## data/power_bar/classic.tres. A starting deck is one of these.

## How many slots a deck may have. Gradius bars are short; more than seven
## would not fit the six-cell HUD art.
const MIN_SLOTS := 4
const MAX_SLOTS := 7

@export var id: StringName
@export var display_name: String = ""
@export var description: String = ""
## One-line hint shown where a run picks its starting deck.
@export var unlock_hint: String = ""
@export var slots: Array[PowerSlotDef] = []
@export var wrap: bool = true


func index_of(id: StringName) -> int:
	for i in slots.size():
		if slots[i].id == id:
			return i
	return -1


func get_slot(id: StringName) -> PowerSlotDef:
	var i := index_of(id)
	return slots[i] if i >= 0 else null


## Problems with this bar's data (empty = valid).
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if slots.size() < MIN_SLOTS or slots.size() > MAX_SLOTS:
		errors.append("%s: needs %d-%d slots, has %d" % [id, MIN_SLOTS, MAX_SLOTS, slots.size()])
	var seen := {}
	for i in slots.size():
		var slot := slots[i]
		if slot == null:
			errors.append("%s: slot %d is empty" % [id, i])
			continue
		if slot.id == &"":
			errors.append("%s: slot %d has no id" % [id, i])
		elif seen.has(slot.id):
			errors.append("%s: duplicate slot id '%s'" % [id, slot.id])
		seen[slot.id] = true
		if slot.weapon_rule != "" and not RuleSet.DEFAULTS.has(slot.weapon_rule):
			errors.append("%s: slot '%s' names unknown weapon rule '%s'" % [id, slot.id, slot.weapon_rule])
	return errors
