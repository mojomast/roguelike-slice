class_name WeaponOfferCatalog
extends RefCounted
## Stable sorted catalog of every live, executable WeaponDef for weapon
## acquisition offers. Entries are deliberately separate from UpgradeDef cards:
## a card tagged "weapon" is an upgrade, while an Entry is an actual gun that can
## be equipped directly without a synthetic save id or extra purchase.
##
## Categories come from live data, not a hand-maintained list:
## - secondary: WeaponDef.Kind.MISSILE, the stock missile_weapon rule, or a
##   shipped card that rewires missile_weapon (this includes mine_layer, whose
##   firing kind is PROJECTILE but which occupies the missile slot);
## - primary: every other shipped WeaponDef.
## Pending data/archetypes_pending definitions are not WeaponDefs and never
## enter this catalog.

const CATEGORY_PRIMARY: StringName = &"primary"
const CATEGORY_SECONDARY: StringName = &"secondary"
const DEFAULT_PRIMARY_ID: StringName = &"shot"
const WEAPON_RULES: Array[String] = [
	"shot_weapon",
	"double_weapon",
	"laser_weapon",
	"missile_weapon",
]
const MISSILE_RULE := "missile_weapon"


class Entry extends RefCounted:
	## One actual weapon acquisition. Plain data plus a live WeaponDef reference.
	var weapon_id: StringName = &""
	var display_name: String = ""
	var category: StringName = &"primary"
	var kind: int = WeaponDef.Kind.PROJECTILE
	var role: String = ""
	var description: String = ""
	var source_rule: String = ""
	var source_card_id: StringName = &""
	var weapon: WeaponDef = null

	func is_primary() -> bool:
		return category == &"primary"

	func is_secondary() -> bool:
		return category == &"secondary"

	func equip_text_for_slot(slot: int = -1) -> String:
		var destination := "slot A or B"
		if slot == 0:
			destination = "slot A"
		elif slot == 1:
			destination = "slot B"
		var target := "primary gun" if is_primary() else "missile secondary"
		return "Equip to %s as that build's %s. Fires immediately with no card or purchase." % [
			destination, target,
		]

	func to_dict() -> Dictionary:
		return {
			"weapon_id": String(weapon_id),
			"display_name": display_name,
			"category": String(category),
			"kind": kind,
			"role": role,
			"description": description,
			"source_rule": source_rule,
			"source_card_id": String(source_card_id),
		}


var _entries: Array[Entry] = []
var _by_id: Dictionary = {}


## Builds the catalog from the live WeaponLibrary plus existing card metadata.
## Pass a registry in tests/callers that already hold one; null loads the shipped
## UpgradeRegistry. Neither input is mutated.
static func load_live(registry: UpgradeRegistry = null) -> WeaponOfferCatalog:
	var catalog := WeaponOfferCatalog.new()
	var live_registry: UpgradeRegistry = registry
	if live_registry == null:
		live_registry = UpgradeRegistry.load_dir()
	var cards: Array[UpgradeDef] = live_registry.all()
	cards.sort_custom(func(a: UpgradeDef, b: UpgradeDef) -> bool:
		return String(a.id) < String(b.id))
	var card_for: Dictionary = {}
	var rule_for: Dictionary = {}
	var secondary: Dictionary = {}
	var default_missile := StringName(String(RuleSet.DEFAULTS.get(MISSILE_RULE, "missile")))
	if default_missile != &"":
		secondary[default_missile] = true
	for def: UpgradeDef in cards:
		if def == null:
			continue
		for rule: String in WEAPON_RULES:
			if not def.effects.has(rule):
				continue
			var weapon_id := StringName(String(def.effects[rule]))
			if weapon_id == &"" or WeaponLibrary.get_weapon(weapon_id) == null:
				continue
			if rule == MISSILE_RULE:
				secondary[weapon_id] = true
			if not card_for.has(weapon_id):
				card_for[weapon_id] = def.id
				rule_for[weapon_id] = rule
	var default_rule_for: Dictionary = {}
	for rule: String in WEAPON_RULES:
		if not RuleSet.DEFAULTS.has(rule):
			continue
		var default_id := StringName(String(RuleSet.DEFAULTS[rule]))
		if default_id != &"" and not default_rule_for.has(default_id):
			default_rule_for[default_id] = rule
	var id_texts: Array[String] = []
	for raw_id: Variant in WeaponLibrary.ids():
		id_texts.append(String(raw_id))
	id_texts.sort()
	for text: String in id_texts:
		var weapon_id := StringName(text)
		var def := WeaponLibrary.get_weapon(weapon_id)
		if def == null:
			continue
		var category: StringName = CATEGORY_PRIMARY
		if secondary.has(weapon_id) or def.kind == WeaponDef.Kind.MISSILE:
			category = CATEGORY_SECONDARY
		var entry := Entry.new()
		entry.weapon_id = weapon_id
		entry.display_name = def.display_name
		entry.category = category
		entry.kind = def.kind
		entry.role = _role_for(def, category)
		entry.description = _describe(def, category)
		entry.weapon = def
		if card_for.has(weapon_id):
			entry.source_card_id = StringName(String(card_for[weapon_id]))
			entry.source_rule = String(rule_for.get(weapon_id, ""))
		else:
			entry.source_card_id = &""
			entry.source_rule = String(default_rule_for.get(weapon_id, ""))
		catalog._entries.append(entry)
		catalog._by_id[weapon_id] = entry
	return catalog


func entries() -> Array[Entry]:
	var out: Array[Entry] = []
	for entry in _entries:
		out.append(entry)
	return out


func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for entry in _entries:
		out.append(entry.weapon_id)
	return out


func primary_entries() -> Array[Entry]:
	return by_category(CATEGORY_PRIMARY)


func secondary_entries() -> Array[Entry]:
	return by_category(CATEGORY_SECONDARY)


func by_category(category: StringName) -> Array[Entry]:
	var out: Array[Entry] = []
	for entry in _entries:
		if entry.category == category:
			out.append(entry)
	return out


func get_entry(weapon_id: StringName) -> Entry:
	return _by_id.get(weapon_id) as Entry


func has(weapon_id: StringName) -> bool:
	return _by_id.has(weapon_id)


func size() -> int:
	return _entries.size()


static func _role_for(def: WeaponDef, category: StringName) -> String:
	if category == CATEGORY_SECONDARY:
		if def.kind == WeaponDef.Kind.MISSILE:
			return "Secondary · Missile"
		return "Secondary · Missile slot"
	match def.kind:
		WeaponDef.Kind.BEAM:
			return "Primary · Beam"
		WeaponDef.Kind.RAIL:
			return "Primary · Rail"
		WeaponDef.Kind.CHAIN:
			return "Primary · Chain"
		WeaponDef.Kind.MISSILE:
			return "Primary · Missile"
		WeaponDef.Kind.RIPPLE:
			return "Primary · Ripple"
		_:
			return "Primary · Projectile"


static func _describe(def: WeaponDef, category: StringName) -> String:
	var damage := String.num(def.damage, 2)
	var cooldown := String.num(def.cooldown, 2)
	if category == CATEGORY_SECONDARY:
		if def.kind == WeaponDef.Kind.MISSILE:
			return "Missile-slot secondary: %s blast damage every %s s, radius %s." % [
				damage, cooldown, String.num(def.missile_blast_radius, 1),
			]
		return "Missile-slot secondary: %s damage every %s s." % [damage, cooldown]
	match def.kind:
		WeaponDef.Kind.BEAM:
			return "Primary beam: %s damage per second, width %s." % [
				damage, String.num(def.width, 1),
			]
		WeaponDef.Kind.RAIL:
			return "Primary rail: %s piercing damage every %s s." % [damage, cooldown]
		WeaponDef.Kind.CHAIN:
			return "Primary chain: %s damage every %s s, up to %d hops." % [
				damage, cooldown, def.chain_hops,
			]
		WeaponDef.Kind.MISSILE:
			return "Primary missile: %s damage every %s s." % [damage, cooldown]
		WeaponDef.Kind.RIPPLE:
			return "Primary ripple: %s damage every %s s." % [damage, cooldown]
		_:
			return "Primary projectile: %s damage every %s s." % [damage, cooldown]
