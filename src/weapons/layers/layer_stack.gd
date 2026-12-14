class_name LayerStack
extends RefCounted
## The woven build: which layers are in, how many copies, which reactions are
## live, and which named combo (if any) describes it. Pure data. Merging two
## weapons, slotting a mod and reading a save all go through here.
##
## Caps: two patterns (the first stays, a third replaces the second), four
## behaviors, three elements, three triggers. Extra copies stack up to the
## layer's own cap. Unknown ids are ignored so an old save stays loadable.

var counts: Dictionary = {}
var order: Array[StringName] = []


func clear() -> void:
	counts.clear()
	order.clear()


func is_empty() -> bool:
	return order.is_empty()


func ids() -> Array[StringName]:
	return order.duplicate()


func stacks_of(id: StringName) -> int:
	return int(counts.get(id, 0))


func ids_of(kind: LayerDef.Kind) -> Array[StringName]:
	var out: Array[StringName] = []
	for id in order:
		var def := LayerLibrary.layer(id)
		if def != null and def.kind == kind:
			out.append(id)
	return out


## Adds one copy. Returns false when the id is unknown or already at its cap
## and no distinct slot can be opened.
func add_layer(id: StringName) -> bool:
	var def := LayerLibrary.layer(id)
	if def == null:
		return false
	var have := stacks_of(id)
	if have > 0:
		if have >= maxi(1, def.stack_cap):
			return false
		counts[id] = have + 1
		return true
	var kind_ids := ids_of(def.kind)
	var cap := LayerBalance.kind_cap(def.kind)
	if kind_ids.size() >= cap:
		if def.kind == LayerDef.Kind.PATTERN:
			if kind_ids.size() < 2:
				return false
			_remove(kind_ids[kind_ids.size() - 1])
		else:
			_remove(kind_ids[0])
	counts[id] = 1
	order.append(id)
	return true


func merge(other: LayerStack) -> void:
	if other == null:
		return
	for id in other.order:
		var copies := other.stacks_of(id)
		for _i in copies:
			add_layer(id)


func merge_weapon(weapon_id: StringName) -> void:
	_apply_bind(LayerLibrary.layers_for_weapon(weapon_id))


func merge_essence(essence_id: StringName) -> void:
	_apply_bind(LayerLibrary.essence_bind(essence_id))


func slot_mod(mod_id: StringName) -> void:
	var mod := LayerLibrary.mod(mod_id)
	if mod == null:
		return
	for grant in mod.grants:
		add_layer(StringName(grant))


func reactions() -> Array[ReactionDef]:
	var out: Array[ReactionDef] = []
	var elems := ids_of(LayerDef.Kind.ELEMENT)
	for i in elems.size():
		for j in range(i + 1, elems.size()):
			var found := LayerLibrary.reaction_for(elems[i], elems[j])
			if found != null:
				out.append(found)
	return out


func combo() -> WeaveComboDef:
	return LayerLibrary.resolve_combo(order)


## Short HUD line: the combo name, then each glyph, with a stack count.
func compact() -> String:
	var parts: PackedStringArray = PackedStringArray()
	var named := combo()
	if named != null:
		parts.append(named.display_name)
	for id in order:
		var def := LayerLibrary.layer(id)
		if def == null:
			continue
		var glyph := def.glyph
		var copies := stacks_of(id)
		if copies > 1:
			glyph = "%s%d" % [glyph, copies]
		parts.append(glyph)
	return " ".join(parts)


## One sentence per layer, then each live reaction, then the combo tagline.
func tutorial_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for id in order:
		var text := LayerLibrary.describe(id)
		if text != "":
			var def := LayerLibrary.layer(id)
			var title := def.display_name if def != null else String(id)
			lines.append("%s — %s" % [title, text])
	for reaction in reactions():
		lines.append("%s — %s" % [reaction.display_name, reaction.blurb])
	var named := combo()
	if named != null and named.tagline != "":
		lines.append("%s — %s" % [named.display_name, named.tagline])
	return lines


func signature() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for id in order:
		parts.append("%s:%d" % [String(id), stacks_of(id)])
	var named := combo()
	var combo_id := String(named.id) if named != null else ""
	return "%s|%s" % ["+".join(parts), combo_id]


## Versioned snapshot. Unknown keys are ignored by from_dict.
func to_dict() -> Dictionary:
	var layers: Array[String] = []
	for id in order:
		layers.append("%s:%d" % [String(id), stacks_of(id)])
	return {"v": 1, "layers": layers}


## Restores to_dict() output. A missing or older payload becomes an empty
## stack. Unknown layer ids and unexpected keys are skipped.
func from_dict(data: Dictionary) -> void:
	clear()
	var raw: Variant = data.get("layers", [])
	if typeof(raw) != TYPE_ARRAY:
		return
	for entry: Variant in raw:
		if typeof(entry) != TYPE_STRING:
			continue
		var parts := String(entry).split(":")
		if parts.is_empty() or parts[0] == "":
			continue
		var copies := 1
		if parts.size() > 1:
			copies = int(parts[1])
		for _i in maxi(0, copies):
			add_layer(StringName(parts[0]))


func _apply_bind(bind: LayerBindDef) -> void:
	if bind == null:
		return
	if bind.pattern != &"":
		add_layer(bind.pattern)
	for entry in bind.behaviors:
		add_layer(StringName(entry))
	for entry in bind.elements:
		add_layer(StringName(entry))
	for entry in bind.triggers:
		add_layer(StringName(entry))


func _remove(id: StringName) -> void:
	counts.erase(id)
	order.erase(id)
