extends GutTest
## TUT-1: HintScheduler shows each contextual hint once per profile, spaces
## hints by a global cooldown, and round-trips its state.

const EVENT := "first_capsule"
const OTHER := "first_graze"


func test_hint_fires_once_per_profile() -> void:
	var hints := HintScheduler.new()
	var first := hints.notify(EVENT, 0.0)
	assert_false(first.is_empty(), "the first capsule hint fires")
	assert_eq(String(first["id"]), "capsule")
	assert_eq(String(first["trigger"]), EVENT)
	assert_true(hints.seen_ids().has("capsule"), "showing marks the hint seen")
	assert_true(hints.notify(EVENT, 1000.0).is_empty(), "seen hint never repeats")
	var reloaded := HintScheduler.from_dict(hints.to_dict())
	assert_true(reloaded.notify(EVENT, 2000.0).is_empty(),
		"the saved profile keeps the hint suppressed")
	var fresh := HintScheduler.new()
	assert_false(fresh.notify(EVENT, 0.0).is_empty(), "a new profile sees it again")


func test_cooldown_between_hints() -> void:
	var hints := HintScheduler.new()
	assert_false(hints.notify(EVENT, 0.0).is_empty(), "first hint shows")
	assert_true(hints.notify(OTHER, HintScheduler.COOLDOWN_S * 0.5).is_empty(),
		"a second hint is blocked inside the cooldown")
	assert_true(hints.notify(OTHER, HintScheduler.COOLDOWN_S - 0.001).is_empty(),
		"still blocked just under the cooldown")
	var second := hints.notify(OTHER, HintScheduler.COOLDOWN_S)
	assert_false(second.is_empty(), "the blocked hint fires once the cooldown ends")
	assert_eq(String(second["id"]), "graze")
	assert_true(hints.notify("first_fusion", HintScheduler.COOLDOWN_S).is_empty(),
		"showing resets the cooldown")


func test_state_round_trip() -> void:
	var hints := HintScheduler.new()
	assert_false(hints.notify(EVENT, 0.0).is_empty())
	hints.mark_seen("low_shield")
	hints.enabled = false
	var data := hints.to_dict()
	assert_true(is_finite(float(data["last_shown_s"])), "state stays JSON-safe")
	var restored := HintScheduler.from_dict(data)
	assert_eq(restored.seen_ids(), hints.seen_ids(), "seen ids survive")
	assert_false(restored.enabled, "the enabled flag survives")
	restored.enabled = true
	assert_true(restored.notify(EVENT, 1000.0).is_empty(), "seen hints stay seen")
	assert_true(restored.notify(OTHER, HintScheduler.COOLDOWN_S - 1.0).is_empty(),
		"the cooldown survives")
	assert_false(restored.notify(OTHER, HintScheduler.COOLDOWN_S).is_empty(),
		"restored hints fire after the saved cooldown")
	var empty := HintScheduler.from_dict({})
	assert_eq(empty.seen_ids().size(), 0, "an empty save starts clean")
	assert_true(empty.enabled)


func test_disabled_shows_nothing() -> void:
	var hints := HintScheduler.new()
	hints.enabled = false
	for hint: Dictionary in HintScheduler.HINTS:
		assert_true(hints.notify(String(hint["trigger"]), 0.0).is_empty(),
			"%s stays silent while disabled" % hint["trigger"])
	assert_eq(hints.seen_ids().size(), 0, "disabled hints are not marked seen")
	hints.enabled = true
	assert_false(hints.notify(EVENT, 0.0).is_empty(),
		"re-enabling lets a pending hint fire")
