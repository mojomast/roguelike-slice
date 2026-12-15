class_name BuildRecipe
extends RefCounted
## The two guns a run commits to. Slot 0 starts from that seed's featured
## combo plus one wild layer. Slot 1 starts from a different combo plus a
## different wild layer. Capsules walk that short list again and stack
## copies, so a long run goes deeper on its own guns instead of collecting
## the same catalog as every other seed.


static func gun_recipe(seed: int, slot: int) -> Array[StringName]:
	var combos := _combos()
	var stack := LayerStack.new()
	if combos.is_empty():
		return []
	var index := posmod(seed, combos.size()) if slot == 0 else posmod(seed + 5, combos.size())
	var primary: WeaveComboDef = combos[index]
	for req in primary.requires:
		stack.add_layer(StringName(String(req)))
	var wild := _wild(seed, slot, stack)
	if wild != &"":
		stack.add_layer(wild)
	var out: Array[StringName] = []
	for id in stack.ids():
		out.append(id)
	return out


## Fills an empty rack. Slot A gets its signature layer. Slot B is dressed
## with its whole recipe so the parked row is already a different gun.
## A resumed rack that already has layers is left alone.
static func stamp(rack: WeaponRack, seed: int) -> void:
	if rack == null:
		return
	for slot in rack.slots.size():
		var build: WeaponBuild = rack.slots[slot]
		if not build.recipe.is_empty() or not build.from_capsules.is_empty():
			continue
		var recipe := gun_recipe(seed, slot)
		build.recipe.assign(recipe)
		if recipe.is_empty():
			continue
		if slot == 0:
			build.from_capsules.append(recipe[0])
		else:
			build.from_capsules.assign(recipe)
		var stack := LayerStack.new()
		for id in build.from_capsules:
			stack.add_layer(id)
		build.summary = stack.compact()


static func _combos() -> Array[WeaveComboDef]:
	var texts: Array[String] = []
	var by_id: Dictionary = {}
	for combo in LayerLibrary.combos():
		texts.append(String(combo.id))
		by_id[String(combo.id)] = combo
	texts.sort()
	var out: Array[WeaveComboDef] = []
	for id in texts:
		out.append(by_id[id] as WeaveComboDef)
	return out


static func _wild(seed: int, slot: int, stack: LayerStack) -> StringName:
	var texts: Array[String] = []
	for key in LayerLibrary.layer_ids():
		texts.append(String(key))
	texts.sort()
	var open: Array[String] = []
	for text in texts:
		if stack.stacks_of(StringName(text)) > 0:
			continue
		open.append(text)
	if open.is_empty():
		return &""
	return StringName(open[posmod(seed * 3 + slot * 9 + 1, open.size())])
