class_name WeaponAudioBank
extends RefCounted
## Load the finite manifest once at director startup, never on a contact.
## First-proof and live facts use the same hook, throttle and budget key.

const FAMILIES := [
	preload("res://data/modifier_families/delivery.tres"),
	preload("res://data/modifier_families/element.tres"),
	preload("res://data/modifier_families/movement.tres"),
	preload("res://data/modifier_families/transformation.tres"),
	preload("res://data/modifier_families/trigger.tres"),
]

var layers: Dictionary = {}
var aliases: Dictionary = {}
var accents: Dictionary = {"bounce": "ricochet", "return": "returning"}


func load_layers() -> void:
	for family: ModifierFamilyDef in FAMILIES:
		for row: Dictionary in family.modifiers:
			accents[String(row.id)] = String(row.audio_accent)
	for hook: StringName in WeaponAudioProfile.semantic_hooks():
		var cue := WeaponAudioProfile.cue_spec(hook)
		aliases["%s:%s" % [cue.recipe, cue.layer]] = String(hook)
	for file: Dictionary in WeaponAudioProfile.MANIFEST.data.files:
		var path := WeaponAudioProfile.ASSET_DIR.path_join(String(file.file))
		var stream := load(path) as AudioStreamWAV
		if stream == null:
			continue
		if file.loop:
			# Imported resources are shared with one-shot/audition consumers.
			stream = stream.duplicate() as AudioStreamWAV
			stream.loop_begin = 0
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var key := hook_for(file.recipe, file.layer)
		if not layers.has(key):
			layers[key] = {"recipe": file.recipe, "layer": file.layer,
				"loop": file.loop, "variations": []}
		layers[key].variations.append({"variation": int(file.variation), "path": path, "stream": stream})


func hook_for(recipe: String, layer: String) -> String:
	var key := recipe + ":" + layer
	return String(aliases.get(key, key))


func accent_for(id: String) -> String:
	return WeaponAudioProfile.accent_recipe(String(accents.get(id, id)))
