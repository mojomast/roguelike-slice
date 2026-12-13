extends GutTest


func _attack(id: String, t: float, kind: String = "beam") -> Dictionary:
	return {"id": id, "t": t, "kind": kind}


func _by_id(planned: Array) -> Dictionary:
	var by_id: Dictionary = {}
	for entry: Dictionary in planned:
		by_id[String(entry["attack_id"])] = entry
	return by_id


func _attack_by_id(attacks: Array, id: String) -> Dictionary:
	for attack: Dictionary in attacks:
		if String(attack["id"]) == id:
			return attack
	return {}


func test_every_attack_gets_a_warning() -> void:
	var attacks: Array = [
		_attack("open", 0.4, "burst"),
		_attack("sweep", 3.0, "sweep"),
		_attack("beam", 6.5, "beam"),
		_attack("mystery", 9.0, "unknown_kind"),
	]
	var planned: Array = TelegraphPlanner.plan(attacks, 0.25)
	assert_eq(planned.size(), attacks.size(), "one telegraph per attack")
	var seen: Dictionary = {}
	for entry: Dictionary in planned:
		var id: String = String(entry["attack_id"])
		assert_false(seen.has(id), "no duplicate telegraph for %s" % id)
		seen[id] = true
		assert_true(entry.has("warn_at"))
		assert_true(entry.has("warn_len"))
		assert_true(entry.has("style"))
		assert_gte(float(entry["warn_at"]), 0.0)
		assert_gte(float(entry["warn_len"]), 0.0)
		assert_false(String(entry["style"]).is_empty())
	for attack: Dictionary in attacks:
		assert_true(seen.has(String(attack["id"])), "%s is planned" % attack["id"])
	for entry: Dictionary in planned:
		var attack: Dictionary = _attack_by_id(attacks, String(entry["attack_id"]))
		assert_almost_eq(float(entry["warn_at"]) + float(entry["warn_len"]),
				float(attack["t"]), 0.0001, "the warning ends when its attack fires")


func test_warning_lead_scales_with_difficulty() -> void:
	var attacks: Array = [_attack("beam", 5.0, "beam")]
	var easy: Dictionary = TelegraphPlanner.plan(attacks, 0.0)[0]
	var hard: Dictionary = TelegraphPlanner.plan(attacks, 1.0)[0]
	var easy_lead: float = 5.0 - float(easy["warn_at"])
	var hard_lead: float = 5.0 - float(hard["warn_at"])
	assert_almost_eq(easy_lead, float(TelegraphPlanner.LEAD_BY_KIND["beam"]), 0.0001,
			"difficulty 0 uses the kind's base lead")
	assert_gt(easy_lead, hard_lead, "higher difficulty shortens the lead")
	assert_almost_eq(hard_lead, TelegraphPlanner.MIN_LEAD, 0.0001,
			"difficulty 1 reaches the minimum lead")
	var default_easy: Dictionary = TelegraphPlanner.plan(
			[_attack("mystery", 5.0, "unknown_kind")], 0.0)[0]
	assert_almost_eq(5.0 - float(default_easy["warn_at"]), TelegraphPlanner.DEFAULT_LEAD,
			0.0001, "unknown kinds fall back to the default lead")


func test_overlapping_telegraphs_are_staggered() -> void:
	var attacks: Array = [
		_attack("first", 4.0, "beam"),
		_attack("second", 4.1, "beam"),
	]
	var planned: Array = TelegraphPlanner.plan(attacks, 0.0)
	assert_eq(planned.size(), 2)
	var by_id: Dictionary = _by_id(planned)
	var first: Dictionary = by_id["first"]
	var second: Dictionary = by_id["second"]
	assert_gte(absf(float(second["warn_at"]) - float(first["warn_at"])),
			TelegraphPlanner.MIN_GAP - 0.0001,
			"close telegraph starts are separated")
	assert_ne(String(first["style"]), TelegraphPlanner.COMBINED_STYLE,
			"there is room to stagger this pair")
	assert_ne(String(second["style"]), TelegraphPlanner.COMBINED_STYLE)
	var crowded: Array = []
	for i: int in 8:
		crowded.append(_attack("crowd_%d" % i, 0.1, "beam"))
	var crowded_plan: Array = TelegraphPlanner.plan(crowded, 0.0)
	var combined_count: int = 0
	for entry: Dictionary in crowded_plan:
		if String(entry["style"]) == TelegraphPlanner.COMBINED_STYLE:
			combined_count += 1
	assert_gt(combined_count, 0, "unfixable overlaps are marked combined")


func test_never_before_zero() -> void:
	var attacks: Array = [
		_attack("early", 0.05, "beam"),
		_attack("also_early", 0.2, "sweep"),
		_attack("on_time", 0.0, "burst"),
	]
	var planned: Array = TelegraphPlanner.plan(attacks, 0.9)
	for entry: Dictionary in planned:
		var attack: Dictionary = _attack_by_id(attacks, String(entry["attack_id"]))
		assert_gte(float(entry["warn_at"]), 0.0, "telegraph starts at or after t=0")
		assert_lte(float(entry["warn_at"]), float(attack["t"]),
				"telegraph starts no later than its attack")
	var early: Dictionary = _by_id(planned)["early"]
	assert_almost_eq(float(early["warn_at"]), 0.0, 0.0001,
			"a lead longer than the attack time clamps to t=0")
