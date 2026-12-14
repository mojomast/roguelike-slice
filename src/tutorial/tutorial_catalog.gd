class_name TutorialCatalog
extends RefCounted
## Training-step and How to Play copy. Weapon-mod lines are built from the
## live PowerSlotDef and the WeaponDef it wires, so a data change shows up
## here without a tutorial rewrite. Bindings come from InputGlyphs.

## An enemy bullet inside this distance of the ship is "the first deflectable
## shot" for the contextual hint. Farther shots are not yet relevant.
const DEFLECT_TIP_RADIUS := 200.0
const DEFLECT_TIP_RADIUS_SQ := DEFLECT_TIP_RADIUS * DEFLECT_TIP_RADIUS

## Words the typing lesson asks for before it passes.
const TYPE_WORDS := 3

const _STEPS: Array[Dictionary] = [
	{"id": "move", "check": "moved", "practice": "drone", "title": "FLY",
		"body": "Fly with {move}. Head toward the drone."},
	{"id": "shoot", "check": "target_down", "practice": "shoot", "title": "SHOOT",
		"body": "Auto-fire is on. Destroy the drone. {fire} shoots as well."},
	{"id": "dash", "check": "dashed", "practice": "drone", "title": "DASH",
		"body": "Press {dash}. A short burst of speed that shrugs off hits."},
	{"id": "parry", "check": "parried", "practice": "parry", "title": "PARRY", "body": ""},
	{"id": "charge", "check": "charged", "practice": "charge", "title": "CHARGE", "body": ""},
	{"id": "lock_on", "check": "locked", "practice": "lock", "title": "LOCK-ON",
		"body": "Hold {lock_on} to paint the drones ahead of the ship, then let go to fire at every lock."},
	{"id": "bomb", "check": "bombed", "practice": "bomb", "title": "BOMB",
		"body": "A wall of shots is closing in. Press {bomb} to wipe the screen."},
	{"id": "swap", "check": "swapped", "practice": "swap", "title": "SWAP",
		"body": "Press {weapon_swap} to bring up your other gun, then finish the drone with it."},
	{"id": "mod", "check": "mod_bought", "practice": "mod", "title": "WEAPON MOD", "body": ""},
	{"id": "fusion", "check": "fused", "practice": "fusion", "title": "FUSION", "body": ""},
	{"id": "essence", "check": "infused", "practice": "essence", "title": "ESSENCE", "body": ""},
	{"id": "weave", "check": "woven", "practice": "weave", "title": "WEAVE", "body": ""},
	{"id": "shield", "check": "shield_held", "practice": "shield", "title": "SHIELD", "body": ""},
	{"id": "type", "check": "typed", "practice": "type", "title": "TYPING", "body": ""},
	# Title-screen navigation, not combat: a drill from How to Play only.
	{"id": "stage", "check": "stage_tabs", "practice": "stage", "title": "STAGE SELECT", "optional": true,
		"body": "On the title, S opens stage select. Q and E switch briefing, recon and boss (pad LB / RB). Press Q, then E."},
]


static func steps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in _STEPS:
		var copy := row.duplicate()
		var id := String(copy.get("id", ""))
		if id == "parry":
			copy["body"] = parry_prompt()
		elif id == "charge":
			copy["body"] = charge_prompt()
		elif id == "type":
			copy["body"] = type_prompt()
		out.append(copy)
	return out


static func step_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for row: Dictionary in _STEPS:
		out.append(String(row.get("id", "")))
	return out


static func parry_prompt() -> String:
	return "Fly up to the pink shot and press {parry} while it is close. That cancels it. %s shots reflect." % reflect_list()


static func charge_prompt() -> String:
	return "Hold {charge} for %.1fs. A %d-shot volley fires at the drone." % [HoldAction.HOLD_S, CombatKit.CHARGE_SHOTS]


static func type_prompt() -> String:
	return "The ship docks and words fly in. Type %d of them. The lit letter is the next one to press, and a matching letter also returns a glyph shot." % TYPE_WORDS


## The full course: every row not marked optional.
static func course_ids() -> PackedStringArray:
	var out := PackedStringArray()
	for row: Dictionary in _STEPS:
		if not bool(row.get("optional", false)):
			out.append(String(row.get("id", "")))
	return out


## Only the rows whose id is in `ids`, in course order. Empty means the course.
static func steps_for(ids: PackedStringArray) -> Array[Dictionary]:
	var want := ids if not ids.is_empty() else course_ids()
	var out: Array[Dictionary] = []
	for row: Dictionary in steps():
		if want.has(String(row.get("id", ""))):
			out.append(row)
	return out


static func title_for(id: String) -> String:
	for row: Dictionary in _STEPS:
		if String(row.get("id", "")) == id:
			return String(row.get("title", ""))
	return id.to_upper()


static func reflect_list() -> String:
	var raw := ", ".join(ParryWindow.REFLECTABLE)
	if raw.is_empty():
		return raw
	return raw.substr(0, 1).to_upper() + raw.substr(1)


## Slots that change the gun: an explicit weapon_rule, or the missile slot
## (its gun is the missile_weapon rule, not weapon_rule).
static func is_weapon_mod(slot: PowerSlotDef) -> bool:
	if slot == null or slot.id == &"shield":
		return false
	return slot.weapon_rule != "" or slot.id == &"missile"


static func first_mod_slot(layout: PowerBarDef) -> PowerSlotDef:
	if layout == null:
		return null
	for slot: PowerSlotDef in layout.slots:
		if is_weapon_mod(slot):
			return slot
	return null


## Readable name. A placeholder label such as "?" falls back to the slot id.
static func slot_title(slot: PowerSlotDef) -> String:
	if slot == null:
		return ""
	var label := slot.label.strip_edges()
	if label == "" or label == "?":
		return String(slot.id).to_upper()
	return label


## WeaponDef.display_name when it is the same word as the slot label (the
## weapon data owns the casing). A different name is shown beside the label.
static func mod_name(slot: PowerSlotDef) -> String:
	var title := slot_title(slot)
	var weapon := _weapon_for(slot)
	if weapon == null or weapon.display_name == "":
		return title
	if weapon.display_name.to_upper() == title:
		return weapon.display_name
	return "%s (%s)" % [title, weapon.display_name]


static func mod_hint(slot: PowerSlotDef) -> String:
	return with_weave("Buy %s with {power}. It changes how the ship fights." % mod_name(slot), slot)


static func mod_step_body(slot: PowerSlotDef) -> String:
	return with_weave("The bar is on %s. Press {power} to install it." % mod_name(slot), slot)


## What this mod weaves in, from LayerLibrary.describe. Empty when the gun
## has no layers.
static func weave_note(slot: PowerSlotDef) -> String:
	var ids := _layer_ids(slot)
	if ids.is_empty():
		return ""
	var lead := LayerLibrary.describe(ids[0])
	if ids.size() == 1:
		return lead
	var rest := PackedStringArray()
	for i in range(1, ids.size()):
		var def := LayerLibrary.layer(ids[i])
		var title := def.display_name if def != null and def.display_name != "" else String(ids[i])
		rest.append(title)
	if lead == "":
		return "Weave: %s." % ", ".join(rest)
	return "%s Also %s." % [lead, ", ".join(rest)]


## First gun slot that replaces the main gun (so the held one is absorbed),
## other than `skip`.
static func fusion_slot(layout: PowerBarDef, skip: PowerSlotDef = null) -> PowerSlotDef:
	if layout == null:
		return null
	for slot: PowerSlotDef in layout.slots:
		if slot != skip and slot.weapon_rule != "" and slot.exclusive_group != &"":
			return slot
	return null


static func shield_step_body(slot: PowerSlotDef) -> String:
	var title := slot_title(slot) if slot != null else "SHIELD"
	return "The bar is on %s. Press {power}. The shield spends hits before a life does." % title


static func slot_event(slot: PowerSlotDef) -> String:
	if slot == null:
		return ""
	if slot.id == &"shield":
		return "first_shield"
	if is_weapon_mod(slot):
		return "first_mod"
	return ""


static func how_to_sections(layout: PowerBarDef) -> Array[Dictionary]:
	return HowToCopy.sections(layout)


static func with_weave(base: String, slot: PowerSlotDef) -> String:
	var note := weave_note(slot)
	if note == "":
		return base
	return "%s %s" % [base, note]


static func _layer_ids(slot: PowerSlotDef) -> Array[StringName]:
	var out: Array[StringName] = []
	var weapon := _weapon_for(slot)
	if weapon == null:
		return out
	var bind := LayerLibrary.layers_for_weapon(weapon.id)
	if bind == null:
		return out
	if bind.pattern != &"":
		out.append(bind.pattern)
	for id in bind.behaviors:
		out.append(StringName(id))
	for id in bind.elements:
		out.append(StringName(id))
	for id in bind.triggers:
		out.append(StringName(id))
	return out


static func _weapon_for(slot: PowerSlotDef) -> WeaponDef:
	if slot == null:
		return null
	var rules := RuleSet.new()
	var key := slot.weapon_rule
	if key == "" and slot.id == &"missile":
		key = "missile_weapon"
	if key == "":
		return null
	if not RuleSet.DEFAULTS.has(key):
		return null
	return WeaponLibrary.get_weapon(StringName(rules.s(key)))
