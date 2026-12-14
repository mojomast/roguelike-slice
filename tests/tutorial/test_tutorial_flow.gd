extends GutTest
## Training steps advance only on the real check, a skip ends the run, and the
## prompts use the bindings and weapon data the game actually ships.


func before_each() -> void:
	InputGlyphs.device = InputGlyphs.DEVICE_KEY


func after_each() -> void:
	InputGlyphs.device = InputGlyphs.DEVICE_KEY


func test_steps_advance_only_on_their_check() -> void:
	var flow := TutorialFlow.new()
	var rows: Array[Dictionary] = [
		{"id": "a", "check": "one", "title": "A", "body": "first"},
		{"id": "b", "check": "two", "title": "B", "body": "second"},
	]
	flow.start(rows, 0.0)
	assert_eq(flow.status, TutorialFlow.ACTIVE)
	assert_false(flow.note("two", 10.0), "the second check does not finish the first step")
	assert_eq(String(flow.current()["id"]), "a")
	assert_false(flow.note("one", TutorialFlow.HOLD_S - 0.01), "the prompt has to be readable first")
	assert_true(flow.note("one", TutorialFlow.HOLD_S))
	assert_eq(String(flow.current()["id"]), "b")
	assert_false(flow.note("one", 10.0), "a finished check does not count again")
	assert_true(flow.note("two", TutorialFlow.HOLD_S * 2.0 + 1.0))
	assert_true(flow.completed())
	assert_true(flow.finished())
	assert_true(flow.current().is_empty())


func test_skip_ends_without_the_remaining_steps() -> void:
	var flow := TutorialFlow.new()
	flow.start(TutorialCatalog.steps(), 0.0)
	assert_gt(flow.step_count(), 1)
	flow.skip()
	assert_eq(flow.status, TutorialFlow.SKIPPED)
	assert_true(flow.finished())
	assert_false(flow.completed())
	assert_false(flow.note("moved", 100.0), "a skipped run ignores later checks")


func test_catalog_covers_the_core_mechanics() -> void:
	var ids := TutorialCatalog.step_ids()
	for id in ["move", "shoot", "dash", "parry", "charge", "mod", "shield", "type", "stage"]:
		assert_true(ids.has(id), "training teaches %s" % id)
	var parry := ""
	var charge := ""
	for row: Dictionary in TutorialCatalog.steps():
		if String(row["id"]) == "parry":
			parry = String(row["body"])
		elif String(row["id"]) == "charge":
			charge = String(row["body"])
	assert_string_contains(parry, "{parry}")
	assert_string_contains(parry, "Laser")
	assert_string_contains(charge, "{charge}")
	assert_string_contains(charge, str(CombatKit.CHARGE_SHOTS))


func test_glyphs_match_the_registered_bindings() -> void:
	assert_eq(InputGlyphs.key_labels("parry")[0], "Q")
	assert_eq(InputGlyphs.pad_labels("parry")[0], "R3")
	assert_eq(InputGlyphs.key_labels("charge")[0], "F")
	assert_eq(InputGlyphs.pad_labels("charge")[0], "LT")
	assert_eq(InputGlyphs.key_labels("dash")[0], "C")
	assert_eq(InputGlyphs.pad_labels("dash")[0], "LB")
	assert_true(InputGlyphs.key_labels("power").has("X"))
	assert_true(InputGlyphs.pad_labels("power").has("B"))
	assert_true(InputGlyphs.key_labels("fire").has("Z"))
	assert_true(InputGlyphs.pad_labels("fire").has("A"))
	assert_eq(InputGlyphs.format("Press {parry}"), "Press Q  (pad R3)")
	InputGlyphs.device = InputGlyphs.DEVICE_PAD
	assert_eq(InputGlyphs.format("Hold {charge}"), "Hold LT  (key F)")


func test_weapon_mod_copy_comes_from_the_bar_data() -> void:
	var layout := load("res://data/power_bar/classic.tres") as PowerBarDef
	var slot := TutorialCatalog.first_mod_slot(layout)
	assert_not_null(slot)
	assert_eq(slot.id, &"missile")
	var hint := TutorialCatalog.mod_hint(slot)
	assert_string_contains(hint, "Missile")
	assert_string_contains(hint, "{power}")
	var shield := layout.get_slot(&"shield")
	assert_eq(TutorialCatalog.slot_title(shield), "SHIELD", "a placeholder label still names the shield")
	assert_eq(TutorialCatalog.slot_event(shield), "first_shield")
	assert_eq(TutorialCatalog.slot_event(slot), "first_mod")
	assert_false(TutorialCatalog.is_weapon_mod(shield))


func test_how_to_play_names_the_real_inputs() -> void:
	var layout := load("res://data/power_bar/classic.tres") as PowerBarDef
	var blob := ""
	for row: Dictionary in TutorialCatalog.how_to_sections(layout):
		blob += String(row["title"]) + "\n" + String(row["body"]) + "\n"
	assert_string_contains(blob, "Q")
	assert_string_contains(blob, "R3")
	assert_string_contains(blob, "Stage select")
	assert_string_contains(blob, "S opens stage select")
	assert_string_contains(blob, "Typing")
	assert_string_contains(blob, "Missile")


func test_banner_card_fits_720_and_larger() -> void:
	for view in [Vector2(1280, 720), Vector2(1600, 900), Vector2(1920, 1080)]:
		var card := TutorialBanner.card_rect(view)
		assert_true(card.position.x >= 0.0, "card stays on screen at %s" % view)
		assert_true(card.end.x <= view.x + 0.5)
		assert_true(card.end.y <= view.y + 0.5)
		assert_gt(card.size.x, 400.0)
		assert_gt(card.position.y, view.y * 0.45, "the card stays below the ship's lane")
		if view.y == 720.0:
			assert_lte(card.end.y, 650.0, "the card stays above the power bar")
