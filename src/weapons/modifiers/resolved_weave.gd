class_name ResolvedWeave
extends RefCounted
## Deeply frozen value handed to side and rail shots. A cached plan must not
## change when a later build revision or pooled projectile is initialized.


static func frozen(plan: Dictionary) -> Dictionary:
	var copy := plan.duplicate(true)
	for key: Variant in copy:
		copy[key] = _freeze_value(copy[key])
	copy.make_read_only()
	return copy


static func copy_count(plan: Dictionary, inventory: LayerStack, id: StringName) -> int:
	if plan.is_empty():
		return inventory.stacks_of(id) if inventory != null else 0
	var definition := LayerLibrary.layer(id)
	var key := "trigger_copy_counts"
	if definition != null and definition.kind == LayerDef.Kind.ELEMENT:
		key = "element_copy_counts"
	var counts: Dictionary = plan.get(key, {})
	# A nonempty plan is authoritative selection, not raw inventory. Missing IDs
	# therefore have zero accepted copies even when the owned stack has more.
	return int(counts.get(id, 0))


static func _freeze_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_DICTIONARY:
			var source: Dictionary = value
			var copy := source.duplicate(true)
			for key: Variant in copy:
				copy[key] = _freeze_value(copy[key])
			copy.make_read_only()
			return copy
		TYPE_ARRAY:
			var source: Array = value
			var copy := source.duplicate(true)
			for i in copy.size():
				copy[i] = _freeze_value(copy[i])
			copy.make_read_only()
			return copy
		_:
			return value
