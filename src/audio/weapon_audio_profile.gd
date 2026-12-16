class_name WeaponAudioProfile
extends RefCounted
## Bounded authored weapon-profile resolver for the reviewed WAV bank.
##
## Pure metadata + deterministic signature cache. It never touches gameplay or
## audio RNG, never loads streams, and only exposes filenames present in the
## authored `assets/audio/weapons` contract. Cached plans are private; public
## APIs return deep-isolated copies so callers cannot mutate the cache or another
## caller's plan. Static profiles never grant a loop: only a live charge
## lease in the director can enable the declared sustain.

const MODEL_VERSION := 1
const MAX_CACHE_ENTRIES := 48
const MAX_SIGNATURE_CHARS := 160
const ASSET_DIR := "res://assets/audio/weapons"
const LOOP_LAYER := &"charge_sustain"
const PERFECT_CAPTURE_PITCH := 1.15
const MANIFEST := preload("res://assets/audio/weapons/manifest.json")

const ARCHETYPE_IDS := [
	&"mirror_engine", &"solar_lance", &"graviton_well", &"chrono_fracture",
	&"blood_bloom", &"orbital_foundry", &"phase_guillotine", &"prismatic_choir",
	&"singularity_driver", &"storm_harvester", &"thunder_cathedral", &"void_anchors",
]

const ALIASES := {
	&"archetype_mirror_engine": &"mirror_engine",
	&"archetype_solar_lance": &"solar_lance",
	&"archetype_graviton_well": &"graviton_well",
	&"archetype_chrono_fracture": &"chrono_fracture",
	&"archetype_blood_bloom": &"blood_bloom",
	&"archetype_orbital_foundry": &"orbital_foundry",
	&"archetype_phase_guillotine": &"phase_guillotine",
	&"archetype_prismatic_choir": &"prismatic_choir",
	&"archetype_singularity_driver": &"singularity_driver",
	&"archetype_storm_harvester": &"storm_harvester",
	&"archetype_thunder_cathedral": &"thunder_cathedral",
	&"archetype_void_anchors": &"void_anchors",
}

const LAYER_NAMES := [
	&"attack", &"body", &"element", &"accent",
	&"charge_start", &"charge_sustain", &"charge_threshold",
	&"release", &"impact", &"tail", &"reflect", &"overload",
	&"evolution", &"synergy",
]

const V2_LAYERS := [
	&"attack", &"impact", &"accent", &"charge_start", &"charge_threshold",
	&"release", &"reflect", &"overload", &"evolution", &"synergy",
]

## Pinned six first-proof hooks from runtime_contract.md. Capture keeps the
## explicit runtime pitch convention (1.15 perfect / 1.0 non-perfect); audio
## never infers perfectness from cancel or generic collisions.
const SEMANTIC_CUES := {
	&"archetype_mirror_engine_capture": {
		"recipe": &"mirror_engine", "layer": &"reflect", "perfect_pitch": 1.15,
	},
	&"archetype_mirror_engine_counter": {
		"recipe": &"mirror_engine", "layer": &"attack",
	},
	&"archetype_mirror_engine_impact": {
		"recipe": &"mirror_engine", "layer": &"impact",
	},
	&"archetype_solar_lance_release": {
		"recipe": &"solar_lance", "layer": &"release",
	},
	&"archetype_solar_lance_overload": {
		"recipe": &"solar_lance", "layer": &"overload",
	},
	&"archetype_solar_lance_impact": {
		"recipe": &"solar_lance", "layer": &"impact",
	},
}

var _cache: Dictionary = {}
var _order: Array[String] = []
var _resolution_count := 0
var _cache_hits := 0
var _cache_misses := 0


static func canonical_archetype(id: StringName) -> StringName:
	if ALIASES.has(id):
		return StringName(String(ALIASES[id]))
	if ARCHETYPE_IDS.has(id):
		return id
	return &""


static func is_authored_layer(recipe_id: StringName, layer: StringName) -> bool:
	return not authored_variations(recipe_id, layer).is_empty()


## Python's resolve_modifier_cue accepts both catalog keys and recipe ids.
static func accent_recipe(id: String) -> String:
	var data: Dictionary = MANIFEST.data
	for group: String in ["accent_recipes", "element_recipes"]:
		if data[group].has(id):
			return String(data[group][id]["recipe"])
	if data.legacy_modifier_recipes.has(id):
		return id
	if id.begins_with("element_") and data.element_recipes.has(id.trim_prefix("element_")):
		return id
	return ""


static func authored_variations(recipe_id: StringName, layer: StringName) -> Array[int]:
	var recipe: StringName = canonical_archetype(recipe_id)
	var empty: Array[int] = []
	if recipe == &"":
		var id := String(recipe_id)
		if id != "" and accent_recipe(id) == id and (layer == &"accent" or (
				layer == &"element" and id.begins_with("element_"))):
			var both: Array[int] = [1, 2]
			return both
		return empty
	if not LAYER_NAMES.has(layer):
		return empty
	var out: Array[int] = [1]
	if V2_LAYERS.has(layer):
		out.append(2)
	return out


static func authored_path(recipe_id: StringName, layer: StringName, variation: int) -> String:
	var recipe: StringName = canonical_archetype(recipe_id)
	if recipe == &"":
		recipe = recipe_id
	var variations: Array[int] = authored_variations(recipe, layer)
	if not variations.has(variation):
		return ""
	return "%s/%s__%s__v%d.wav" % [
		ASSET_DIR, String(recipe), String(layer), variation,
	]


static func is_semantic_hook(hook: StringName) -> bool:
	return SEMANTIC_CUES.has(hook)


static func semantic_hooks() -> Array[StringName]:
	var out: Array[StringName] = []
	for raw_hook: StringName in SEMANTIC_CUES.keys():
		out.append(raw_hook)
	out.sort()
	return out


static func cue_spec(hook: StringName) -> Dictionary:
	if not SEMANTIC_CUES.has(hook):
		return {}
	return (SEMANTIC_CUES[hook] as Dictionary).duplicate(true)


func cache_size() -> int:
	return _cache.size()


func resolution_count() -> int:
	return _resolution_count


func cache_hit_count() -> int:
	return _cache_hits


func cache_miss_count() -> int:
	return _cache_misses


func clear_cache() -> void:
	_cache.clear()
	_order.clear()


## Resolve a bounded profile by canonical archetype + signature + revision.
## The cache owns the canonical plan; every caller gets a deep-isolated copy.
## Unknown archetypes return an empty dictionary and are not cached.
func profile_for(archetype_id: StringName, signature: String = "", revision: int = 0) -> Dictionary:
	var recipe: StringName = canonical_archetype(archetype_id)
	if recipe == &"":
		return {}
	var clean_signature: String = _normalise_signature(signature)
	var key: String = _signature_key(recipe, clean_signature, revision)
	if _cache.has(key):
		_cache_hits += 1
		return (_cache[key] as Dictionary).duplicate(true)
	_cache_misses += 1
	var profile: Dictionary = _build_profile(recipe, key, clean_signature, revision)
	_cache[key] = profile
	_order.append(key)
	while _order.size() > MAX_CACHE_ENTRIES:
		var oldest: String = _order.pop_front()
		_cache.erase(oldest)
	_resolution_count += 1
	return profile.duplicate(true)


func resolve_cue(hook: StringName, signature: String = "", revision: int = 0) -> Dictionary:
	if not SEMANTIC_CUES.has(hook):
		return {}
	var spec: Dictionary = SEMANTIC_CUES[hook] as Dictionary
	var recipe: StringName = StringName(String(spec.get("recipe", &"")))
	var profile: Dictionary = profile_for(recipe, signature, revision)
	if profile.is_empty():
		return {}
	var cues: Dictionary = profile.get("cues", {}) as Dictionary
	var key: String = String(hook)
	if not cues.has(key):
		return {}
	return cues[key] as Dictionary


func _normalise_signature(signature: String) -> String:
	var clean: String = signature.strip_edges()
	if clean.length() > MAX_SIGNATURE_CHARS:
		clean = clean.left(MAX_SIGNATURE_CHARS)
	return clean


func _signature_key(recipe: StringName, signature: String, revision: int) -> String:
	if signature == "":
		return "%s|r%d" % [String(recipe), revision]
	return "%s|r%d|%s" % [String(recipe), revision, signature]


func _build_profile(recipe: StringName, key: String, signature: String, revision: int) -> Dictionary:
	var layers: Dictionary = {}
	for raw_layer: StringName in LAYER_NAMES:
		var layer_name: StringName = raw_layer
		var variations: Array[int] = authored_variations(recipe, layer_name)
		var rows: Array[Dictionary] = []
		for variation: int in variations:
			rows.append({
				"variation": variation,
				"path": authored_path(recipe, layer_name, variation),
			})
		layers[String(layer_name)] = {
			"recipe": recipe,
			"layer": layer_name,
			"loop": layer_name == LOOP_LAYER,
			"loop_enabled": false,
			"variations": rows,
		}
	var cues: Dictionary = {}
	for raw_hook: StringName in SEMANTIC_CUES.keys():
		var hook: StringName = raw_hook
		var spec: Dictionary = SEMANTIC_CUES[hook] as Dictionary
		if StringName(String(spec.get("recipe", &""))) != recipe:
			continue
		var cue_layer: StringName = StringName(String(spec.get("layer", &"")))
		var cue_rows: Array[Dictionary] = []
		for variation: int in authored_variations(recipe, cue_layer):
			cue_rows.append({
				"variation": variation,
				"path": authored_path(recipe, cue_layer, variation),
			})
		var cue: Dictionary = {
			"recipe": recipe,
			"layer": cue_layer,
			"loop": false,
			"loop_enabled": false,
			"variations": cue_rows,
		}
		if spec.has("perfect_pitch"):
			cue["perfect_pitch"] = float(spec["perfect_pitch"])
		cues[String(hook)] = cue
	return {
		"model_version": MODEL_VERSION,
		"archetype_id": recipe,
		"revision": revision,
		"signature": key,
		"signature_input": signature,
		"layers": layers,
		"cues": cues,
		"loops_enabled": false,
		"authored_filenames_only": true,
	}
