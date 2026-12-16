extends GutTest
## EVO-AUD-4: deterministic audition plans over the twelve layers, modifier
## accents and charge stages, plus dense-combat voice budgeting.

const WEAPONS := ["mirror_engine", "solar_lance", "graviton_well", "chrono_fracture"]
const ALL_LAYERS := [
	"attack", "body", "element", "accent",
	"charge_start", "charge_sustain", "charge_threshold",
	"release", "impact", "tail", "reflect", "overload",
]


func _layers_for(events: Array, recipe: String) -> Dictionary:
	var found := {}
	for raw in events:
		var event: Dictionary = raw
		if String(event["recipe"]) == recipe:
			found[String(event["layer"])] = true
	return found


func test_plan_layers_weapon_modifiers_and_charge_stages() -> void:
	for weapon in WEAPONS:
		var report := AuditionPlan.run(weapon, [], 0, "single", 7)
		var events: Array = report["events"]
		assert_gt(events.size(), 0, "%s single plan has events" % weapon)
		var previous_t := -1.0
		for raw in events:
			var event: Dictionary = raw
			assert_true(event.has("t") and event.has("recipe") and event.has("layer")
				and event.has("variation") and event.has("tier") and event.has("gain"),
				"event has the six contract keys")
			assert_gte(float(event["t"]), previous_t, "events are time ordered")
			previous_t = float(event["t"])
			assert_true(ALL_LAYERS.has(String(event["layer"])),
				"layer %s is one of the twelve" % String(event["layer"]))
			assert_eq(String(event["recipe"]), weapon, "weapon layers name the weapon recipe")
			var filename := "%s__%s__v%d.wav" % [weapon, event.layer, int(event.variation)]
			assert_true(int(event.variation) in [1, 2] and ResourceLoader.exists(
				WeaponAudioProfile.ASSET_DIR.path_join(filename)), "authored variation: " + filename)
			assert_true(int(event["tier"]) >= VoiceBudget.MIN_TIER and int(event["tier"]) <= VoiceBudget.MAX_TIER,
				"tier is valid for VoiceBudget")
			assert_gt(float(event["gain"]), 0.0, "event gain is positive")
		var found := _layers_for(events, weapon)
		for layer in ["attack", "body", "element", "impact", "tail"]:
			assert_true(found.has(layer), "%s single plan uses %s" % [weapon, layer])

	var mod_report := AuditionPlan.run("mirror_engine",
		["split", "pierce", "chain", "returning", "perfect_reflect"], 0, "single", 13)
	var mod_events: Array = mod_report["events"]
	var split_layers := _layers_for(mod_events, "split")
	var pirece_layers := _layers_for(mod_events, "pierce")
	var chain_layers := _layers_for(mod_events, "chain")
	var returning_layers := _layers_for(mod_events, "returning")
	var reflect_layers := _layers_for(mod_events, "perfect_reflect")
	assert_true(split_layers.has("accent"), "split contributes its accent")
	assert_true(pirece_layers.has("accent"), "pierce contributes its accent")
	assert_eq(chain_layers, {"accent": true}, "chain authors only accent")
	assert_eq(returning_layers, {"accent": true}, "returning authors only accent")
	assert_eq(reflect_layers, {"accent": true}, "perfect_reflect authors only accent")

	var stage0 := _layers_for(AuditionPlan.run("solar_lance", [], 0, "single", 3)["events"], "solar_lance")
	var stage1 := _layers_for(AuditionPlan.run("solar_lance", [], 1, "single", 3)["events"], "solar_lance")
	var stage2 := _layers_for(AuditionPlan.run("solar_lance", [], 2, "single", 3)["events"], "solar_lance")
	var stage3 := _layers_for(AuditionPlan.run("solar_lance", [], 3, "single", 3)["events"], "solar_lance")
	var stage4 := _layers_for(AuditionPlan.run("solar_lance", ["perfect_reflect"], 4, "single", 3)["events"], "solar_lance")
	assert_false(stage0.has("charge_start") or stage0.has("release"), "stage 0 has no charge layers")
	assert_true(stage1.has("charge_start") and not stage1.has("charge_sustain"),
		"stage 1 starts the charge only")
	assert_true(stage2.has("charge_start") and stage2.has("charge_sustain")
		and not stage2.has("charge_threshold"), "stage 2 adds the sustain loop")
	assert_true(stage3.has("charge_threshold") and not stage3.has("release"),
		"stage 3 adds the threshold warning")
	assert_true(stage4.has("charge_start") and stage4.has("charge_sustain")
		and stage4.has("charge_threshold") and stage4.has("release") and stage4.has("overload"),
		"stage 4 adds release and overload")
	var all_used := {}
	for source in [stage4, _layers_for(mod_report["events"], "perfect_reflect")]:
		for layer in source:
			all_used[layer] = true
	for layer in ALL_LAYERS:
		if layer == "reflect":
			assert_false(all_used.has(layer), "no modifier can synthesize a reflection")
			for weapon in WEAPONS:
				var label := AuditionPlan.variation_for(3, weapon, layer, 0)
				assert_true(ResourceLoader.exists(WeaponAudioProfile.authored_path(weapon, layer, label)))
			continue
		assert_true(all_used.has(layer), "the plan vocabulary covers layer %s" % layer)

	var single_report := AuditionPlan.run("graviton_well", ["split"], 2, "single", 11)
	var rapid_report := AuditionPlan.run("graviton_well", ["split"], 2, "rapid_fire", 11)
	var compare_report := AuditionPlan.run("graviton_well", ["split"], 2, "compare", 11)
	var dense_report := AuditionPlan.run("graviton_well", ["split"], 2, "dense_combat", 11)
	assert_gt((rapid_report["events"] as Array).size(), (single_report["events"] as Array).size(),
		"rapid_fire schedules more shots than single")
	assert_gt((dense_report["events"] as Array).size(), (rapid_report["events"] as Array).size(),
		"dense_combat schedules more shots than rapid_fire")
	var compare_events: Array = compare_report["events"]
	var compare_first_modifier_t := 999.0
	for raw in compare_events:
		var event: Dictionary = raw
		if String(event["recipe"]) == "split":
			compare_first_modifier_t = minf(compare_first_modifier_t, float(event["t"]))
	assert_gte(compare_first_modifier_t, AuditionPlan.COMPARE_SECOND_BLOCK_S,
		"compare keeps the bare weapon block before the modifier block")

	var a := AuditionPlan.run("chrono_fracture", ["split", "homing"], 3, "rapid_fire", 42)
	var b := AuditionPlan.run("chrono_fracture", ["split", "homing"], 3, "rapid_fire", 42)
	assert_eq(a["events"], b["events"], "same seed gives identical events")
	assert_eq(a["voices_per_window"], b["voices_per_window"], "same seed gives identical windows")
	assert_eq(int(a["coalesced"]), int(b["coalesced"]), "same seed gives identical coalesced count")
	assert_eq(int(a["denied"]), int(b["denied"]), "same seed gives identical denied count")
	var c := AuditionPlan.run("chrono_fracture", ["split", "homing"], 3, "rapid_fire", 43)
	var variations_a: Array = []
	var variations_c: Array = []
	for raw in a["events"]:
		variations_a.append(int((raw as Dictionary)["variation"]))
	for raw in c["events"]:
		variations_c.append(int((raw as Dictionary)["variation"]))
	assert_ne(variations_a, variations_c, "a different seed changes variation choices")


func test_dense_combat_plan_reports_voices_through_the_budget() -> void:
	var report := AuditionPlan.run("solar_lance",
		["split", "chain", "ricochet"], 4, "dense_combat", 99)
	var events: Array = report["events"]
	var windows: Array = report["voices_per_window"]
	assert_gt(events.size(), 100, "dense combat is a heavy plan")
	assert_false(windows.is_empty(), "the report has 50 ms windows")
	assert_eq(windows.size(), int(ceil(float(report["duration"]) / AuditionPlan.WINDOW_S)),
		"one active-voice sample per 50 ms window")
	var max_active := 0
	for raw in windows:
		var active := int(raw)
		assert_gte(active, 0, "active voice count is non-negative")
		assert_lte(active, VoiceBudget.DEFAULT_MAX_VOICES,
			"active voices never exceed the global budget")
		max_active = maxi(max_active, active)
	assert_eq(int(report["max_voices"]), max_active, "max_voices is the window peak")
	assert_gt(max_active, 1, "dense combat stacks voices over time")
	assert_gt(int(report["coalesced"]), 0, "repeated dense layers coalesce")
	assert_gt(int(report["denied"]), 0, "the budget denies requests it cannot fit")
	assert_eq(int(report["played"]) + int(report["coalesced"]) + int(report["denied"]),
		events.size(), "every event is accounted for by play, coalesce or deny")

	var budget := VoiceBudget.new()
	var replayed_denied := 0
	var replayed_coalesced := 0
	for raw in events:
		var event: Dictionary = raw
		var layer := String(event["layer"])
		var key := "%s:%s" % [String(event["recipe"]), layer]
		var outcome := budget.request(key, int(event["tier"]), float(event["t"]), key,
			float(AuditionPlan.LAYER_LENGTH_S[layer]))
		if not bool(outcome["play"]):
			if int(outcome["coalesced_count"]) > 0:
				replayed_coalesced += 1
			else:
				replayed_denied += 1
	assert_eq(replayed_coalesced, int(report["coalesced"]),
		"event replay through a fresh budget matches coalesced count")
	assert_eq(replayed_denied, int(report["denied"]),
		"event replay through a fresh budget matches denied count")
