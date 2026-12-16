class_name ArchetypeRuntimeCatalog
extends RefCounted
## Execution policy is separate from content admission. A declared route is not
## a promise that both world adapters implement its required operations yet.

const ROOT := "res://src/weapons/archetypes/behaviours/"
const DEFINITIONS := {
	&"mirror_engine": {
		"admitted": true, "evolutions": &"single", "outputs": &"requests",
		"reserved": &"pending_outputs", "charge": false,
		"reflect_event": &"mirror_reflect", "perfect_reflect_only": true,
		"impact_sound": "archetype_mirror_engine_impact",
		"events": {
			&"mirror_capture": {"op": &"present", "sound": "archetype_mirror_engine_capture", "perfect_pitch": true},
			&"mirror_counter_volley": {"op": &"present"},
		},
		"requests": {
			&"mirror_counter": {"op": &"projectile", "release": 1, "sound": "archetype_mirror_engine_counter"},
			&"mirror_echo": {"op": &"projectile", "release": 1, "sound": "archetype_mirror_engine_counter"},
			&"mirror_lance": {"op": &"projectile", "release": 1, "sound": "archetype_mirror_engine_counter"},
		},
	},
	&"solar_lance": {
		"admitted": true, "evolutions": &"single", "outputs": &"requests",
		"reserved": &"active_sunlines", "charge": true, "staged": true,
		"charge_view": &"solar_charge", "impact_sound": "archetype_solar_lance_impact",
		"events": {&"beam": {"op": &"damage"}, &"sunline": {"op": &"damage", "reservation": true}},
		"requests": {
			&"beam": {"op": &"view", "sound": "archetype_solar_lance_release",
				"overload_sound": "archetype_solar_lance_overload"},
			&"sunline": {"op": &"view"},
		},
	},
	&"graviton_well": {
		"admitted": true,
		"snapshot_evolutions": "evolutions",
		"live_projectiles": true,
		"evolutions": &"set", "outputs": &"requests", "reserved": &"reserved_secondaries", "charge": false,
		"events": {
			&"well_spawn": {"op": &"present"}, &"pull_field": {"op": &"present"},
			&"charge_accumulate": {"op": &"present"}, &"orbit_capture": {"op": &"present"},
			&"orbit_release": {"op": &"present"}, &"collapse_vfx": {"op": &"present"},
			&"well_collapse": {"op": &"damage"},
		},
		"requests": {
			&"well_spawn": {"op": &"construct"}, &"well_collapse": {"op": &"erase_construct"},
			&"shockwave": {"op": &"view"}, &"target_nudge": {"op": &"target_impulse"},
			&"projectile_nudge": {"op": &"projectile_impulse"},
			&"orbit_capture": {"op": &"capture"}, &"orbit_hold": {"op": &"hold"},
			&"orbit_release": {"op": &"release"},
		},
	},
	&"chrono_fracture": {
		"admitted": true,
		"snapshot_evolutions": "active_evolutions",
		"evolutions": &"set", "outputs": &"events", "charge": true,
		"events": {&"chrono_echo_spawn": {"op": &"echo_projectile", "release": 1}},
		"requests": {&"echo_shot": {"op": &"projectile", "release": 1}},
	},
	&"thunder_cathedral": {
		"admitted": true,
		"evolutions": &"set", "outputs": &"events", "augment": true,
		"events": {&"arc": {"op": &"damage"}, &"reprise": {"op": &"damage"}},
	},
	&"blood_bloom": {
		"admitted": true,
		"evolutions": &"set", "outputs": &"events", "augment": true,
		"events": {&"bloom": {"op": &"damage"}, &"nectar": {"op": &"heal"}},
	},
	&"orbital_foundry": {
		"admitted": true,
		"live_projectiles": true,
		"evolutions": &"set", "outputs": &"events", "augment": true,
		"events": {&"orbit_strike": {"op": &"damage"}, &"intercept": {"op": &"intercept"}},
	},
	&"phase_guillotine": {
		"admitted": true,
		"evolutions": &"set", "outputs": &"events", "augment": true,
		"events": {&"plane": {"op": &"region", "shape": &"segment"}},
	},
	&"singularity_driver": {
		"admitted": true,
		"augment": true, "release_only": true,
		"evolutions": &"set", "outputs": &"events", "charge": true,
		"events": {&"compression": {"op": &"region", "shape": &"ray"}},
	},
	&"storm_harvester": {
		"admitted": true,
		"graze_facts": true,
		"evolutions": &"set", "outputs": &"events", "augment": true,
		"events": {&"lightning": {"op": &"damage"}, &"shockwave": {"op": &"region", "shape": &"circle"}},
	},
	&"prismatic_choir": {
		"admitted": true,
		"primary": true, "context_action": &"deploy",
		"evolutions": &"set", "outputs": &"events", "augment": true, "charge": true,
		"events": {&"split_ray": {"op": &"region", "shape": &"ray"}},
	},
	&"void_anchors": {
		"admitted": true,
		"augment": true, "release_only": true, "context_action": &"network",
		"evolutions": &"set", "outputs": &"events", "charge": true,
		"events": {&"void_field": {"op": &"damage"}, &"collapse": {"op": &"region", "shape": &"circle"}},
	},
}


static func spec(id: StringName) -> Dictionary:
	return DEFINITIONS.get(id, {}) as Dictionary


static func admitted(id: StringName) -> bool:
	return bool(spec(id).get("admitted", false))


static func route(id: StringName, effect: StringName, request: bool = false) -> Dictionary:
	var routes := spec(id).get("requests" if request else "events", {}) as Dictionary
	return routes.get(effect, {}) as Dictionary


static func instantiate(definition: ArchetypeDef) -> ArchetypeBehaviour:
	if definition == null or not DEFINITIONS.has(definition.id):
		return null
	var script := load(ROOT + String(definition.id) + "_behaviour.gd") as GDScript
	var behaviour := script.new(definition) as ArchetypeBehaviour
	if bool(spec(definition.id).get("staged", false)):
		behaviour.call("configure_charge_stages", ChargeWiring.DEFAULT_STAGES)
	return behaviour


static func configure_evolutions(behaviour: ArchetypeBehaviour, definition: ArchetypeDef,
		selected: Array[StringName]) -> void:
	if behaviour == null or definition == null:
		return
	var single: bool = spec(definition.id).get("evolutions", &"") == &"single"
	if single:
		var id: StringName = &""
		for choice in selected:
			if _known_evolution(definition, choice):
				id = choice
				break
		behaviour.call("set_evolution", id)
		return
	# Disable every authored evolution first. This also strips unowned snapshot
	# selections without resetting the behaviour's legitimate runtime state.
	for evolution in definition.evolutions:
		var id := StringName(String(evolution.get("id", "")))
		behaviour.call("set_evolution", id, selected.has(id))


static func reserved(id: StringName, behaviour: ArchetypeBehaviour) -> int:
	var counter := StringName(spec(id).get("reserved", &""))
	if behaviour == null or counter == &"" or not behaviour.has_method("counters"):
		return 0
	var counters := behaviour.call("counters") as Dictionary
	return maxi(0, int(counters.get(counter, 0)))


static func snapshot_evolutions_match(id: StringName, state: Dictionary,
		selected: Array[StringName]) -> bool:
	if spec(id).get("evolutions", &"") == &"single":
		var expected := selected[0] if not selected.is_empty() else &""
		return StringName(String(state.get("evolution", ""))) == expected
	var key := String(spec(id).get("snapshot_evolutions", "enabled"))
	var raw: Variant = state.get(key, [])
	if not raw is Array:
		return false
	var saved: Array[StringName] = []
	for value: Variant in raw:
		var evolution := StringName(String(value))
		if not selected.has(evolution):
			return false
		if not saved.has(evolution):
			saved.append(evolution)
	return saved.size() == selected.size()


static func _known_evolution(definition: ArchetypeDef, id: StringName) -> bool:
	for row in definition.evolutions:
		if StringName(String(row.get("id", ""))) == id:
			return true
	return false
