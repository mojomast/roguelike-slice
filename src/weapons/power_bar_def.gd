class_name PowerBarDef
extends Resource
## Layout of the power bar: ordered slots and whether the cursor wraps.
## data/power_bar/classic.tres.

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
