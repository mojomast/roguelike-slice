class_name WeaponBuild
extends RefCounted
## One of the two guns the ship carries. Upgrades, fusion essences and the
## weave banks live here. The active build is what RunState.rules() reads.

var label := "A"
var upgrade_ids: Array[StringName] = []
var upgrades: Array[UpgradeDef] = []
var absorbed: Array[StringName] = []
var infused: Array[StringName] = []
var manual: Array[StringName] = []
var from_capsules: Array[StringName] = []
var seen_combos: Array[StringName] = []
var capsules := 0
## Layers this gun walks and stacks. Empty on a classic rack with no recipe.
var recipe: Array[StringName] = []
## Last weave line, kept so the dimmed HUD slot still names the parked gun.
var summary := ""


func install(def: UpgradeDef) -> bool:
	if def == null:
		return false
	if not def.stackable and upgrade_ids.has(def.id):
		return false
	upgrade_ids.append(def.id)
	upgrades.append(def)
	return true


func to_dict() -> Dictionary:
	return {
		"label": label,
		"upgrade_ids": _strings(upgrade_ids),
		"absorbed": _strings(absorbed),
		"infused": _strings(infused),
		"manual": _strings(manual),
		"capsules": _strings(from_capsules),
		"seen_combos": _strings(seen_combos),
		"capsule_count": capsules,
		"recipe": _strings(recipe),
		"summary": summary,
	}


func from_dict(data: Dictionary, registry: UpgradeRegistry) -> void:
	label = String(data.get("label", label))
	upgrade_ids = _names(data.get("upgrade_ids", []))
	upgrades.clear()
	if registry != null:
		for id in upgrade_ids:
			var def := registry.get_def(id)
			if def != null:
				upgrades.append(def)
	absorbed = _names(data.get("absorbed", []))
	infused = _names(data.get("infused", []))
	manual = _names(data.get("manual", []))
	from_capsules = _names(data.get("capsules", []))
	seen_combos = _names(data.get("seen_combos", []))
	capsules = int(data.get("capsule_count", 0))
	recipe = _names(data.get("recipe", []))
	summary = String(data.get("summary", ""))


static func _strings(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value in values:
		out.append(String(value))
	return out


static func _names(value: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if typeof(value) != TYPE_ARRAY:
		return out
	var rows: Array = value
	for row in rows:
		out.append(StringName(String(row)))
	return out
