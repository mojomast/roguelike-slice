class_name WeaponLabConfig
extends RefCounted
## Catalog and validated two-build configuration for the freeplay Weapon Lab.
## Pure data: applying a build builds a fresh WeaponBuild and temporary sandbox
## RuleSet patches; it never mutates shared WeaponDef/UpgradeDef/LayerDef
## resources or either rack slot.

const SLOT_A := 0
const SLOT_B := 1
const SLOT_COUNT := 2
const DEFAULT_PRIMARIES: Array[StringName] = [&"rail", &"arc"]
const MAX_UPGRADES := 32
const MAX_INFUSED := FusionCore.MAX_INFUSED
const MAX_WEAVE_EXPLICIT := 16
## Only rows returned by the live runtime install API are advertised as
## playable archetypes. Empty until WI-RUNTIME / parent publishes that API.
static var _archetype_provider: Callable = Callable()
static var _registry: UpgradeRegistry = null


class BuildConfig:
	extends RefCounted
	## One editable slot. Fields map onto production systems:
	## primary/missile -> PowerBar rules + levels; absorbed/infused -> FusionCore;
	## weave_layers -> LayerStack (stored in WeaponBuild.from_capsules);
	## upgrade_ids -> production UpgradeDefs; archetype only when runtime supports it.
	var primary: StringName = &"shot"
	var missile: StringName = &""
	var absorbed: Array[StringName] = []
	var infused: Array[StringName] = []
	var weave_layers: Array[StringName] = []
	var upgrade_ids: Array[StringName] = []
	var archetype_id: StringName = &""
	var evolution_ids: Array[StringName] = []

	func duplicate_config() -> BuildConfig:
		var copy := BuildConfig.new()
		copy.primary = primary
		copy.missile = missile
		copy.absorbed.assign(absorbed)
		copy.infused.assign(infused)
		copy.weave_layers.assign(weave_layers)
		copy.upgrade_ids.assign(upgrade_ids)
		copy.archetype_id = archetype_id
		copy.evolution_ids.assign(evolution_ids)
		return copy

	func copy_from(other: BuildConfig) -> void:
		if other == null:
			return
		primary = other.primary
		missile = other.missile
		absorbed.assign(other.absorbed)
		infused.assign(other.infused)
		weave_layers.assign(other.weave_layers)
		upgrade_ids.assign(other.upgrade_ids)
		archetype_id = other.archetype_id
		evolution_ids.assign(other.evolution_ids)

	func to_dict() -> Dictionary:
		return {
			"primary": String(primary),
			"missile": String(missile),
			"absorbed": WeaponLabConfig._string_list(absorbed),
			"infused": WeaponLabConfig._string_list(infused),
			"weave_layers": WeaponLabConfig._string_list(weave_layers),
			"upgrade_ids": WeaponLabConfig._string_list(upgrade_ids),
			"archetype_id": String(archetype_id),
			"evolution_ids": WeaponLabConfig._string_list(evolution_ids),
		}

	static func from_dict(data: Dictionary) -> BuildConfig:
		var cfg := BuildConfig.new()
		cfg.primary = StringName(String(data.get("primary", "shot")))
		cfg.missile = StringName(String(data.get("missile", "")))
		cfg.absorbed = WeaponLabConfig.string_names(data.get("absorbed", []))
		cfg.infused = WeaponLabConfig.string_names(data.get("infused", []))
		cfg.weave_layers = WeaponLabConfig.string_names(data.get("weave_layers", []))
		cfg.upgrade_ids = WeaponLabConfig.string_names(data.get("upgrade_ids", []))
		cfg.archetype_id = StringName(String(data.get("archetype_id", "")))
		cfg.evolution_ids = WeaponLabConfig.string_names(data.get("evolution_ids", []))
		return cfg

	func validate() -> Array[String]:
		return WeaponLabConfig.validate_build(self)

	func rules() -> RuleSet:
		return WeaponLabConfig.rules_for(self)

	func effective_caps() -> Dictionary:
		return WeaponLabConfig.effective_caps(self)

	func summary_label() -> String:
		return WeaponLabConfig.summary_label(self)


var builds: Array[BuildConfig] = []


func _init() -> void:
	builds.clear()
	builds.append(WeaponLabConfig.default_build(SLOT_A))
	builds.append(WeaponLabConfig.default_build(SLOT_B))


func duplicate_config() -> WeaponLabConfig:
	var copy := WeaponLabConfig.new()
	copy.builds.clear()
	for cfg in builds:
		copy.builds.append(cfg.duplicate_config() if cfg != null else WeaponLabConfig.default_build(copy.builds.size()))
	return copy


func validate() -> Array[String]:
	var errors: Array[String] = []
	if builds.size() != SLOT_COUNT:
		errors.append("config needs exactly %d builds (has %d)" % [SLOT_COUNT, builds.size()])
	for slot in mini(builds.size(), SLOT_COUNT):
		var cfg := builds[slot]
		if cfg == null:
			errors.append("%s: build is missing" % slot_label(slot))
			continue
		for err in validate_build(cfg):
			errors.append("%s: %s" % [slot_label(slot), err])
	return errors


static func default_build(slot: int) -> BuildConfig:
	var cfg := BuildConfig.new()
	var index := clampi(slot, 0, DEFAULT_PRIMARIES.size() - 1)
	cfg.primary = DEFAULT_PRIMARIES[index]
	if WeaponLibrary.get_weapon(cfg.primary) == null:
		cfg.primary = &"shot"
	return cfg


static func slot_label(slot: int) -> String:
	return "B" if slot == SLOT_B else "A"


## Builds a fresh rack slot from validated config. Shared UpgradeDef resources
## are referenced read-only; the build owns copies of every id array.
static func build_from_config(cfg: BuildConfig, slot: int, include_evolutions: bool = true) -> WeaponBuild:
	var build := WeaponBuild.new()
	build.label = slot_label(slot)
	if cfg == null:
		return build
	build.absorbed.assign(cfg.absorbed)
	build.infused.assign(cfg.infused)
	build.from_capsules.assign(cfg.weave_layers)
	build.recipe.assign(cfg.weave_layers)
	build.primary_id = cfg.primary
	build.secondary_id = cfg.missile
	build.manual.clear()
	build.summary = summary_label(cfg)
	for id in cfg.upgrade_ids:
		var def := registry().get_def(id)
		if def != null and upgrade_supported(def) and def.evolution_id == &"" and def.modifier_id == &"":
			build.install(def)
	if cfg.archetype_id != &"" and archetype_supported(cfg.archetype_id):
		var identity := registry().get_def(StringName("archetype_%s" % cfg.archetype_id))
		if identity != null:
			build.install(identity)
	for id in cfg.upgrade_ids:
		var def := registry().get_def(id)
		if def != null and def.modifier_id != &"":
			build.install(def)
	if include_evolutions:
		for id in cfg.upgrade_ids:
			var def := registry().get_def(id)
			if def != null and def.evolution_id != &"":
				build.install(def)
		for evolution in cfg.evolution_ids:
			build.install(registry().get_def(ArchetypeEvolutionPolicy.card_id(build.archetype_id, evolution)))
	return build


# --- Catalog ---------------------------------------------------------------

static func registry() -> UpgradeRegistry:
	if _registry == null:
		_registry = UpgradeRegistry.load_dir()
	return _registry


static func set_archetype_provider(provider: Callable) -> void:
	_archetype_provider = provider


static func clear_archetype_provider() -> void:
	_archetype_provider = Callable()


static func archetype_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not _archetype_provider.is_valid():
		return out
	var raw: Variant = _archetype_provider.call()
	if typeof(raw) != TYPE_ARRAY:
		return out
	var seen: Dictionary = {}
	for row_value: Variant in (raw as Array):
		if typeof(row_value) != TYPE_DICTIONARY:
			continue
		var row: Dictionary = row_value
		var id := StringName(String(row.get("id", "")))
		if id == &"" or seen.has(id) or not ArchetypeAdmission.permits(id):
			continue
		var display := String(row.get("display_name", ""))
		if display.strip_edges() == "":
			display = String(id).capitalize()
		var evolutions: Array = []
		var raw_evolutions: Variant = row.get("evolutions", [])
		if typeof(raw_evolutions) == TYPE_ARRAY:
			for ev_value: Variant in (raw_evolutions as Array):
				if typeof(ev_value) != TYPE_DICTIONARY:
					continue
				var ev: Dictionary = ev_value
				var ev_id := StringName(String(ev.get("id", "")))
				var card := registry().get_def(ArchetypeEvolutionPolicy.card_id(id, ev_id))
				if ev_id == &"" or card == null or card.evolution_id != ev_id or card.archetype_id != id:
					continue
				var ev_name := String(ev.get("display_name", ev.get("name", "")))
				if ev_name.strip_edges() == "":
					ev_name = String(ev_id).capitalize()
				evolutions.append({
					"id": ev_id,
					"display_name": ev_name,
					"description": String(ev.get("description", ev.get("effect_summary", ""))),
					"requires": ev.get("requires", []).duplicate(),
				})
		seen[id] = true
		out.append({
			"id": id,
			"display_name": display,
			"description": String(row.get("description", row.get("mechanic_summary", ""))),
			"evolutions": evolutions,
			"playable": true,
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", "")))
	return out


static func archetype_entry(id: StringName) -> Dictionary:
	if id == &"":
		return {}
	for entry in archetype_catalog():
		if StringName(String(entry.get("id", ""))) == id:
			return entry
	return {}


static func archetype_supported(id: StringName) -> bool:
	return id != &"" and not archetype_entry(id).is_empty()


static func weapon_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for raw: Variant in WeaponLibrary.ids():
		out.append(StringName(String(raw)))
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


static func weapon_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id in weapon_ids():
		var w := WeaponLibrary.get_weapon(id)
		if w == null:
			continue
		out.append({
			"id": id,
			"display_name": w.display_name if w.display_name != "" else String(id).capitalize(),
			"kind": int(w.kind),
			"kind_name": kind_name(w.kind),
			"essence": w.essence,
			"damage": w.damage,
			"cooldown": w.cooldown,
			"description": weapon_description(w),
			"playable": true,
		})
	return out


static func missile_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in weapon_catalog():
		if int(entry.get("kind", -1)) == WeaponDef.Kind.MISSILE:
			out.append(entry)
	return out


static func essence_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array[StringName] = []
	for raw: Variant in FusionLibrary.essence_ids():
		ids.append(StringName(String(raw)))
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	for id in ids:
		var e := FusionLibrary.essence(id)
		if e == null:
			continue
		out.append({
			"id": id,
			"display_name": e.display_name if e.display_name != "" else String(id).capitalize(),
			"glyph": e.glyph,
			"color": e.color,
			"description": e.blurb,
		})
	return out


static func layer_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array[StringName] = []
	for raw: Variant in LayerLibrary.layer_ids():
		ids.append(StringName(String(raw)))
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var da := LayerLibrary.layer(a)
		var db := LayerLibrary.layer(b)
		var ka := int(da.kind) if da != null else 99
		var kb := int(db.kind) if db != null else 99
		if ka != kb:
			return ka < kb
		return String(a) < String(b))
	for id in ids:
		var def := LayerLibrary.layer(id)
		if def == null:
			continue
		out.append({
			"id": id,
			"display_name": def.display_name if def.display_name != "" else String(id).capitalize(),
			"kind": int(def.kind),
			"kind_name": layer_kind_name(def.kind),
			"glyph": def.glyph,
			"color": def.color,
			"description": def.blurb,
			"stack_cap": maxi(1, def.stack_cap),
			"kind_cap": LayerBalance.kind_cap(def.kind),
		})
	return out


static func upgrade_catalog() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var supported := {}
	for entry in archetype_catalog():
		supported[entry.id] = true
	var defs := registry().all()
	defs.sort_custom(func(a: UpgradeDef, b: UpgradeDef) -> bool: return String(a.id) < String(b.id))
	for def in defs:
		if def == null or (def.archetype_id != &"" and not supported.has(def.archetype_id)):
			continue
		out.append({
			"id": def.id,
			"display_name": def.display_name if def.display_name != "" else String(def.id).capitalize(),
			"description": def.description,
			"rarity": int(def.rarity),
			"rarity_name": def.rarity_name(),
			"color": def.color,
			"glyph": def.glyph,
			"stackable": def.stackable,
			"tags": def.tags,
			"archetype_id": def.archetype_id,
			"effects": def.effects.duplicate(true),
		})
	return out


static func upgrade_supported(def: UpgradeDef) -> bool:
	if def == null:
		return false
	if def.archetype_id != &"" and not archetype_supported(def.archetype_id):
		return false
	return true


static func kind_name(kind: int) -> String:
	var keys := WeaponDef.Kind.keys()
	if kind >= 0 and kind < keys.size():
		return String(keys[kind]).capitalize()
	return "Weapon"


static func layer_kind_name(kind: int) -> String:
	var keys := LayerDef.Kind.keys()
	if kind >= 0 and kind < keys.size():
		return String(keys[kind]).capitalize()
	return "Layer"


static func weapon_description(w: WeaponDef) -> String:
	if w == null:
		return ""
	var parts := PackedStringArray()
	parts.append(kind_name(int(w.kind)))
	if w.kind == WeaponDef.Kind.BEAM:
		parts.append("%.1f dmg/s" % w.damage)
	else:
		parts.append("%.1f dmg" % w.damage)
	parts.append("%.2fs" % w.cooldown)
	if w.essence != &"":
		parts.append("essence: %s" % _essence_name(w.essence))
	if w.charge_time > 0.0:
		parts.append("charges %.1fs" % w.charge_time)
	if w.kind == WeaponDef.Kind.MISSILE:
		parts.append("%.0f speed" % w.missile_speed)
	if w.kind == WeaponDef.Kind.CHAIN:
		parts.append("%d hops" % w.chain_hops)
	return " · ".join(parts)


static func _essence_name(id: StringName) -> String:
	var e := FusionLibrary.essence(id)
	if e != null and e.display_name != "":
		return e.display_name
	return String(id).capitalize()


# --- Validation and rules --------------------------------------------------

static func validate_build(cfg: BuildConfig) -> Array[String]:
	var errors: Array[String] = []
	if cfg == null:
		errors.append("build is null")
		return errors
	if cfg.primary == &"" or WeaponLibrary.get_weapon(cfg.primary) == null:
		errors.append("unknown primary weapon '%s'" % String(cfg.primary))
	if cfg.missile != &"":
		var missile := WeaponLibrary.get_weapon(cfg.missile)
		if missile == null:
			errors.append("unknown missile weapon '%s'" % String(cfg.missile))
		elif missile.kind != WeaponDef.Kind.MISSILE:
			errors.append("secondary '%s' is not a missile weapon" % String(cfg.missile))
	var upgrade_defs: Array[UpgradeDef] = []
	var seen_fixed: Dictionary = {}
	if cfg.upgrade_ids.size() > MAX_UPGRADES:
		errors.append("too many upgrade cards: %d / %d" % [cfg.upgrade_ids.size(), MAX_UPGRADES])
	for id in cfg.upgrade_ids:
		var def := registry().get_def(id)
		if def == null:
			errors.append("unknown upgrade card '%s'" % String(id))
			continue
		if not upgrade_supported(def):
			errors.append("unsupported archetype card '%s'" % String(id))
			continue
		if not def.stackable and seen_fixed.has(id):
			errors.append("duplicate non-stackable upgrade '%s'" % String(id))
			continue
		if not def.stackable:
			seen_fixed[id] = true
		upgrade_defs.append(def)
	if cfg.archetype_id != &"":
		var arch := archetype_entry(cfg.archetype_id)
		if arch.is_empty():
			errors.append("unsupported archetype '%s'" % String(cfg.archetype_id))
		else:
			var allowed: Dictionary = {}
			var ev_rows: Array = arch.get("evolutions", [])
			for ev_value: Variant in ev_rows:
				if typeof(ev_value) == TYPE_DICTIONARY:
					allowed[StringName(String((ev_value as Dictionary).get("id", "")))] = true
			for ev_id in cfg.evolution_ids:
				if not allowed.has(ev_id):
					errors.append("unknown evolution '%s' for archetype '%s'" % [String(ev_id), String(cfg.archetype_id)])
	elif not cfg.evolution_ids.is_empty():
		errors.append("evolution selected without an archetype")
	var seen_absorbed: Dictionary = {}
	for id in cfg.absorbed:
		if WeaponLibrary.get_weapon(id) == null:
			errors.append("unknown absorbed weapon '%s'" % String(id))
			continue
		if seen_absorbed.has(id):
			errors.append("duplicate absorbed weapon '%s'" % String(id))
			continue
		seen_absorbed[id] = true
	for id in cfg.infused:
		if FusionLibrary.essence(id) == null:
			errors.append("unknown infused essence '%s'" % String(id))
	if cfg.infused.size() > MAX_INFUSED:
		errors.append("too many infused essences: %d / %d" % [cfg.infused.size(), MAX_INFUSED])
	var rules := rules_from_defs(cfg, upgrade_defs)
	var fusion_cap := maxi(0, rules.i("fusion_slots"))
	if cfg.absorbed.size() > fusion_cap:
		errors.append("absorbed guns %d exceed fusion cap %d" % [cfg.absorbed.size(), fusion_cap])
	if cfg.weave_layers.size() > MAX_WEAVE_EXPLICIT:
		errors.append("too many explicit weave layers: %d / %d" % [cfg.weave_layers.size(), MAX_WEAVE_EXPLICIT])
	errors.append_array(validate_weave_layers(cfg, upgrade_defs))
	var prepared := build_from_config(cfg, SLOT_A, false)
	var selected: Array[StringName] = []
	var identities: Array[StringName] = []
	if cfg.archetype_id != &"":
		identities.append(cfg.archetype_id)
	for card in upgrade_defs:
		if card.archetype_id != &"" and card.evolution_id == &"" and not identities.has(card.archetype_id):
			identities.append(card.archetype_id)
		if card.evolution_id != &"":
			selected.append(card.evolution_id)
		if card.modifier_id != &"" and not prepared.upgrade_ids.has(card.id):
			errors.append("incompatible modifier '%s'" % card.modifier_id)
		if card.evolution_id != &"" and not ArchetypeEvolutionPolicy.can_install(prepared, card):
			errors.append("evolution '%s': %s" % [card.evolution_id,
				", ".join(ArchetypeEvolutionPolicy.missing(prepared, card.archetype_id, card.evolution_id))])
	for evolution in cfg.evolution_ids:
		if selected.has(evolution):
			errors.append("duplicate evolution '%s'" % evolution)
		selected.append(evolution)
		var card := registry().get_def(ArchetypeEvolutionPolicy.card_id(cfg.archetype_id, evolution))
		if card == null:
			errors.append("unknown evolution '%s'" % evolution)
		elif not ArchetypeEvolutionPolicy.can_install(prepared, card):
			errors.append("evolution '%s': %s" % [evolution,
				", ".join(ArchetypeEvolutionPolicy.missing(prepared, cfg.archetype_id, evolution))])
	if identities.size() > 1:
		errors.append("select only one archetype per build")
	if selected.size() > 1 and ArchetypeRuntimeCatalog.spec(prepared.archetype_id).get("evolutions") == &"single":
		errors.append("select only one evolution for this archetype")
	return errors


static func rules_for(cfg: BuildConfig) -> RuleSet:
	var defs: Array[UpgradeDef] = []
	if cfg != null:
		for id in cfg.upgrade_ids:
			var def := registry().get_def(id)
			if def != null and upgrade_supported(def):
				defs.append(def)
	return rules_from_defs(cfg, defs)


static func rules_from_defs(cfg: BuildConfig, defs: Array[UpgradeDef]) -> RuleSet:
	var rules := RuleSet.from_upgrades(defs)
	if cfg == null:
		return rules
	# Temporary sandbox-only patches through the normal RuleSet inputs. They are
	# never added to WeaponBuild.upgrade_ids or saved as campaign upgrade ids.
	var primary_patch := UpgradeDef.new()
	primary_patch.id = &"__lab_primary_slot"
	primary_patch.effects = {"shot_weapon": String(cfg.primary) if cfg.primary != &"" else "shot"}
	rules.apply(primary_patch)
	var missile_patch := UpgradeDef.new()
	missile_patch.id = &"__lab_missile_slot"
	missile_patch.effects = {"missile_weapon": String(cfg.missile) if cfg.missile != &"" else "missile"}
	rules.apply(missile_patch)
	return rules


static func effective_caps(cfg: BuildConfig) -> Dictionary:
	var rules := rules_for(cfg)
	return {
		"damage_mult": rules.f("damage_mult"),
		"fire_rate_mult": rules.f("fire_rate_mult"),
		"laser_width_mult": rules.f("laser_width_mult"),
		"missile_count": rules.i("missile_count"),
		"max_options": rules.i("max_options"),
		"fusion_slots": maxi(0, rules.i("fusion_slots")),
		"max_infused": MAX_INFUSED,
		"fusion_potency": rules.f("fusion_potency"),
		"fusion_recursion": rules.i("fusion_recursion"),
		"shot_bounces": rules.i("shot_bounces"),
		"shield_hits": rules.i("shield_hits"),
		"pattern_cap": LayerBalance.PATTERN_CAP,
		"behavior_cap": LayerBalance.BEHAVIOR_CAP,
		"element_cap": LayerBalance.ELEMENT_CAP,
		"trigger_cap": LayerBalance.TRIGGER_CAP,
	}


# --- Weave preview / validation --------------------------------------------

static func _base_weave(cfg: BuildConfig, defs: Array[UpgradeDef]) -> LayerStack:
	var stack := LayerStack.new()
	if cfg == null:
		return stack
	if WeaponLibrary.get_weapon(cfg.primary) != null:
		stack.merge_weapon(cfg.primary)
	for id in cfg.absorbed:
		if WeaponLibrary.get_weapon(id) != null:
			stack.merge_weapon(id)
	for id in cfg.infused:
		if FusionLibrary.essence(id) != null:
			stack.merge_essence(id)
	if cfg.missile != &"" and WeaponLibrary.get_weapon(cfg.missile) != null:
		stack.merge_weapon(cfg.missile)
	for def in defs:
		var mod := LayerLibrary.mod_for_upgrade(def.id)
		if mod != null:
			stack.slot_mod(mod.id)
	return stack


static func _draft_layers(cfg: BuildConfig, defs: Array[UpgradeDef]) -> Array[StringName]:
	var out: Array[StringName] = []
	var pool: Array[StringName] = WeaveMods.DRAFT_LAYERS
	if cfg != null and not cfg.weave_layers.is_empty():
		pool = cfg.weave_layers
	for def in defs:
		if LayerLibrary.mod_for_upgrade(def.id) != null:
			continue
		var layer := pool[_hash_index(def.id, pool.size())]
		var layer_def := LayerLibrary.layer(layer)
		var cap := maxi(1, layer_def.stack_cap) if layer_def != null else 1
		var have := 0
		for existing in out:
			if existing == layer:
				have += 1
		if have < cap:
			out.append(layer)
	return out


static func _hash_index(id: StringName, n: int) -> int:
	if n <= 0:
		return 0
	var acc := 0
	var text := String(id)
	for i in text.length():
		acc = (acc * 33 + text.unicode_at(i)) % 1000003
	return acc % n


static func validate_weave_layers(cfg: BuildConfig, defs: Array[UpgradeDef]) -> Array[String]:
	var errors: Array[String] = []
	var stack := _base_weave(cfg, defs)
	for id in cfg.weave_layers:
		var def := LayerLibrary.layer(id)
		if def == null:
			errors.append("unknown weave layer '%s'" % String(id))
			continue
		var have := stack.stacks_of(id)
		if have > 0:
			if have >= maxi(1, def.stack_cap):
				errors.append("weave layer '%s' exceeds stack cap %d" % [String(id), maxi(1, def.stack_cap)])
				continue
		else:
			var kind_ids := stack.ids_of(def.kind)
			if kind_ids.size() >= LayerBalance.kind_cap(def.kind):
				errors.append("weave layer '%s' exceeds %s cap %d" % [
					String(id), layer_kind_name(int(def.kind)).to_lower(), LayerBalance.kind_cap(def.kind)])
				continue
		stack.add_layer(id)
	return errors


## Returns "" when adding one explicit copy of `id` stays inside the kind and
## per-layer caps, otherwise a player-readable reason.
static func can_add_weave_layer(cfg: BuildConfig, id: StringName) -> String:
	var def := LayerLibrary.layer(id)
	if def == null:
		return "Unknown weave layer '%s'." % String(id)
	var defs: Array[UpgradeDef] = []
	if cfg != null:
		for upgrade_id in cfg.upgrade_ids:
			var upgrade := registry().get_def(upgrade_id)
			if upgrade != null and upgrade_supported(upgrade):
				defs.append(upgrade)
	var stack := _base_weave(cfg, defs)
	if cfg != null:
		for existing in cfg.weave_layers:
			stack.add_layer(existing)
	var have := stack.stacks_of(id)
	if have > 0:
		if have >= maxi(1, def.stack_cap):
			return "%s is at its stack cap (%d)." % [def.display_name if def.display_name != "" else String(id), maxi(1, def.stack_cap)]
		return ""
	var kind_ids := stack.ids_of(def.kind)
	if kind_ids.size() >= LayerBalance.kind_cap(def.kind):
		return "%s cap reached (%d)." % [layer_kind_name(int(def.kind)), LayerBalance.kind_cap(def.kind)]
	return ""


## Exact production build order used by WeavePresenter._build.
static func weave_preview(cfg: BuildConfig) -> LayerStack:
	var defs: Array[UpgradeDef] = []
	if cfg != null:
		for id in cfg.upgrade_ids:
			var def := registry().get_def(id)
			if def != null and upgrade_supported(def):
				defs.append(def)
	var stack := _base_weave(cfg, defs)
	if cfg != null:
		for id in cfg.weave_layers:
			stack.add_layer(id)
	for id in _draft_layers(cfg, defs):
		stack.add_layer(id)
	return stack


static func weave_summary(cfg: BuildConfig) -> String:
	var stack := weave_preview(cfg)
	return stack.compact()


static func summary_label(cfg: BuildConfig) -> String:
	if cfg == null:
		return "—"
	var parts := PackedStringArray()
	var primary := WeaponLibrary.get_weapon(cfg.primary)
	if primary != null:
		parts.append(primary.display_name if primary.display_name != "" else String(cfg.primary))
	if cfg.missile != &"":
		var missile := WeaponLibrary.get_weapon(cfg.missile)
		if missile != null:
			parts.append("+" + (missile.display_name if missile.display_name != "" else String(cfg.missile)))
	var stack := weave_preview(cfg)
	var compact := stack.compact()
	if compact != "":
		parts.append("[" + compact + "]")
	return " ".join(parts) if not parts.is_empty() else String(cfg.primary)


static func _string_list(values: Array[StringName]) -> Array[String]:
	var out: Array[String] = []
	for id in values:
		out.append(String(id))
	return out


static func join_errors(errors: Array[String], separator: String = "\n") -> String:
	var parts := PackedStringArray()
	for err in errors:
		parts.append(err)
	return separator.join(parts)


static func string_names(value: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for row: Variant in (value as Array):
		var text := String(row)
		if text != "":
			out.append(StringName(text))
	return out
