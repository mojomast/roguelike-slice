class_name TutorialCatalog
extends RefCounted
## Training-step and How to Play copy. Weapon-mod lines are built from the
## live PowerSlotDef and the WeaponDef it wires, so a data change shows up
## here without a tutorial rewrite. Bindings come from InputGlyphs.

## An enemy bullet inside this distance of the ship is "the first deflectable
## shot" for the contextual hint. Farther shots are not yet relevant.
const DEFLECT_TIP_RADIUS := 200.0
const DEFLECT_TIP_RADIUS_SQ := DEFLECT_TIP_RADIUS * DEFLECT_TIP_RADIUS

const _STEPS: Array[Dictionary] = [
	{
		"id": "move",
		"check": "moved",
		"practice": "drone",
		"title": "FLY",
		"body": "Fly with {move}. Head toward the drone.",
	},
	{
		"id": "shoot",
		"check": "target_down",
		"practice": "shoot",
		"title": "SHOOT",
		"body": "Auto-fire is on. Destroy the drone. {fire} shoots as well.",
	},
	{
		"id": "dash",
		"check": "dashed",
		"practice": "drone",
		"title": "DASH",
		"body": "Press {dash}. A short burst of speed that shrugs off hits.",
	},
	{
		"id": "swap",
		"check": "swapped",
		"practice": "swap",
		"title": "SWAP",
		"body": "Press {weapon_swap}. The other gun comes up, and its first volley hits with an element boost.",
	},
	{
		"id": "parry",
		"check": "parried",
		"practice": "parry",
		"title": "PARRY",
		"body": "",
	},
	{
		"id": "charge",
		"check": "charged",
		"practice": "charge",
		"title": "CHARGE",
		"body": "",
	},
	{
		"id": "mod",
		"check": "mod_bought",
		"practice": "mod",
		"title": "WEAPON MOD",
		"body": "",
	},
	{
		"id": "shield",
		"check": "shield_bought",
		"practice": "shield",
		"title": "SHIELD",
		"body": "",
	},
	{
		"id": "type",
		"check": "typed",
		"practice": "type",
		"title": "TYPING",
		"body": "Typing stretches replace flying. Type the word. A matching letter also deflects a glyph shot in the deflect ring.",
	},
	{
		"id": "stage",
		"check": "stage_tabs",
		"practice": "stage",
		"title": "STAGE SELECT",
		"body": "On the title, S opens stage select. Q and E switch briefing, recon and boss (pad LB / RB). Press Q, then E.",
	},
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
	return _with_weave("Buy %s with {power}. It changes how the ship fights." % mod_name(slot), slot)


static func mod_step_body(slot: PowerSlotDef) -> String:
	return _with_weave("The bar is on %s. Press {power} to install it." % mod_name(slot), slot)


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
	var out: Array[Dictionary] = []
	out.append(_section("Move", "Keyboard {move_keys}. Pad {move_pad}.".format({
		"move_keys": " / ".join(InputGlyphs.key_labels("move")),
		"move_pad": " / ".join(InputGlyphs.pad_labels("move")),
	})))
	out.append(_section("Fire", "Auto-fire is on by default (pause menu can turn it off). %s also fires." % _both("fire")))
	out.append(_section("Dash", "Press %s. A %.1fx speed burst with a brief invulnerability window." % [_both("dash"), CombatFeel.DASH_SPEED_MULT]))
	out.append(_section("Swap", "Press %s to exchange the two guns. Each slot keeps its own weave, mods, essences and cards. The first volley after a swap carries an element boost. A draft's Tab / L3 picks which slot receives the card." % _both("weapon_swap")))
	out.append(_section("Bomb", "Press %s. Clears enemy shots and chips everything on screen." % _both("bomb")))
	out.append(_section("Parry", "Press %s as a shot reaches the ship (%.0f ms window, %d px). The shot is cancelled. %s shots are reflected." % [
		_both("parry"), ParryWindow.WINDOW_S * 1000.0, int(CombatKit.PARRY_REACH), reflect_list(),
	]))
	out.append(_section("Charge shot", "Hold %s for %.1fs. Releases a %d-shot volley. A whiffed hold does not fire." % [
		_both("charge"), HoldAction.HOLD_S, CombatKit.CHARGE_SHOTS,
	]))
	out.append(_section("Lock-on", "Hold %s to lock targets in front of the ship, then release to fire." % _both("lock_on")))
	out.append(_section("Power bar", _power_body(layout)))
	out.append(_section("Typing", "Some stretches and Type Pew replace flying with words. Type the letters. A letter that matches a glyph shot inside the deflect ring sends that shot back."))
	out.append(_section("Stage select", "On the title, S opens stage select (or the STAGES button). 1-4 or the stick picks a region. Q and E, or LB and RB, switch briefing, recon and boss. Enter or A launches. Esc or B closes."))
	out.append(_section("Pause", "%s pauses. Restart seed, settings, this page and quit live there." % _both("pause")))
	return out


static func _power_body(layout: PowerBarDef) -> String:
	var lines: PackedStringArray = []
	lines.append("Capsules move the cursor. %s buys the highlighted box." % _both("power"))
	if layout == null:
		return "\n".join(lines)
	for slot: PowerSlotDef in layout.slots:
		if slot.id == &"shield":
			lines.append("%s: buys the shield. Hits spend it before a life." % slot_title(slot))
		elif is_weapon_mod(slot):
			lines.append(_with_weave("%s: weapon mod." % mod_name(slot), slot))
		else:
			lines.append("%s: power-bar upgrade." % slot_title(slot))
	return "\n".join(lines)


static func _both(action: String) -> String:
	return "keyboard %s, pad %s" % [" / ".join(InputGlyphs.key_labels(action)), " / ".join(InputGlyphs.pad_labels(action))]


static func _section(title: String, body: String) -> Dictionary:
	return {"title": title, "body": body}


static func _with_weave(base: String, slot: PowerSlotDef) -> String:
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
