extends GutTest
## TYP-9 contract: the five typing-mode VFX cues ship as data, the event map
## binds the EventBus typing signals to them, and every older binding survives.

const DEFS := {
	"res://data/vfx/defs/typing_letter_ok.tres": &"typing_letter_ok",
	"res://data/vfx/defs/typing_mistake.tres": &"typing_mistake",
	"res://data/vfx/defs/typing_word_done.tres": &"typing_word_done",
	"res://data/vfx/defs/typing_phrase_done.tres": &"typing_phrase_done",
	"res://data/vfx/defs/typing_combo_tier.tres": &"typing_combo_tier",
}

const BINDINGS := {
	"typing_letter": &"typing_letter_ok",
	"typing_mistake": &"typing_mistake",
	"typing_word_completed": &"typing_word_done",
	"typing_phrase_completed": &"typing_phrase_done",
	"typing_combo_changed": &"typing_combo_tier",
}

const EXISTING := {
	"boss_spawned": "boss_engine_haze",
	"bullets_cancelled": "bullet_cancel",
	"formation_cleared": "formation_bonus",
	"grazed": "graze_spark",
	"pickup_collected": "capsule_collect",
	"player_died": "player_death",
	"player_respawned": "respawn",
	"power_activated": "power_up",
	"shield_hit": "shield_hit",
}

const MAX_LIFETIME := 0.6
const MAX_PARTICLES := 24


func _map() -> VfxEventMap:
	return load(VfxEventBinder.DEFAULT_MAP) as VfxEventMap


func test_typing_vfx_defs_load() -> void:
	for path: String in DEFS:
		assert_true(ResourceLoader.exists(path), "%s exists" % path)
		var def: VfxDef = load(path) as VfxDef
		assert_not_null(def, "%s loads as VfxDef" % path)
		if def == null:
			continue
		assert_eq(def.id, DEFS[path], "%s carries its id" % path)
		assert_gt(def.lifetime, 0.0, "%s has a lifetime" % def.id)
		assert_gt(def.blocks.size(), 0, "%s has blocks" % def.id)
		for b in def.blocks:
			assert_eq(VfxBlocks.validate(b), PackedStringArray(), "%s / %s" % [def.id, b.block])


func test_typing_vfx_defs_are_cheap() -> void:
	for path: String in DEFS:
		var def: VfxDef = load(path) as VfxDef
		assert_not_null(def, "%s loads" % path)
		if def == null:
			continue
		assert_lt(def.lifetime, MAX_LIFETIME, "%s is under %.1fs" % [def.id, MAX_LIFETIME])
		var particles: int = 0
		for b in def.blocks:
			if b.block == &"emitter":
				particles += int(b.params.get("amount", 16))
		assert_lte(particles, MAX_PARTICLES, "%s emits at most %d particles" % [def.id, MAX_PARTICLES])


func test_event_map_binds_the_five_typing_signals() -> void:
	var map: VfxEventMap = _map()
	assert_not_null(map, "event map loads")
	if map == null:
		return
	for sig: String in BINDINGS:
		assert_true(map.bindings.has(sig), "map binds %s" % sig)
		assert_eq(String(map.bindings.get(sig, "")), String(BINDINGS[sig]), "%s -> %s" % [sig, BINDINGS[sig]])


func test_bound_signals_exist_on_the_event_bus() -> void:
	for sig: String in BINDINGS:
		assert_true(EventBus.has_signal(sig), "EventBus.has_signal(%s)" % sig)


func test_bound_vfx_ids_resolve_to_defs() -> void:
	var map: VfxEventMap = _map()
	assert_not_null(map, "event map loads")
	if map == null:
		return
	for sig: String in BINDINGS:
		var id := StringName(map.bindings.get(sig, ""))
		assert_true(VFX.has_def(id), "VFX id '%s' for %s exists" % [id, sig])
		assert_not_null(VFX.get_def(id), "VFX.get_def('%s')" % id)


func test_existing_bindings_still_present() -> void:
	var map: VfxEventMap = _map()
	assert_not_null(map, "event map loads")
	if map == null:
		return
	for sig: String in EXISTING:
		assert_true(map.bindings.has(sig), "map still binds %s" % sig)
		assert_eq(String(map.bindings.get(sig, "")), EXISTING[sig], "%s keeps -> %s" % [sig, EXISTING[sig]])
	assert_eq(String(map.bindings.get("player_died", "")), "player_death", "event binder test binding")
	assert_eq(String(map.bindings.get("power_activated", "")), "power_up", "event binder test binding")
	for sig: String in map.bindings:
		assert_ne(String(map.bindings[sig]), "", "binding %s has a non-empty value" % sig)
